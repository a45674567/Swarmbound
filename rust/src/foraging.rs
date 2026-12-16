//! Worker trails use the same junctions as the army. Only the last spur to a
//! flower, loose drop or captive may leave the network. A delivery runs this
//! search from the receiving gate, then follows the resulting trail in reverse.
use super::*;
use march::kind as route_kind;
use navigation::{RADII, TURN};

impl Game {
    // Grid routing is confined to the short links between the lanes and
    // resources. Include the exact endpoints where the objective is walkable.
    fn spur(&self, p: V, dest: V, kind: usize) -> Vec<V> {
        if kind == 1 || p == dest {
            return vec![p, dest];
        }
        let mut trail = self.map.path(p, dest, kind == 2);
        if trail.first() != Some(&p) {
            trail.insert(0, p);
        }
        if trail.last() != Some(&dest) && !self.map.blocked(dest, kind == 2) {
            trail.push(dest);
        }
        trail
    }

    pub(crate) fn branch(&self, p: V, dest: V, k: usize, lane: i32) -> Vec<V> {
        if let Some(gate) = HOMES.iter().position(|&h| h == dest) {
            if p.distance(dest) < 0.5 {
                return vec![p, dest];
            }
            let mut trail = self.branch_out(dest, p, route_kind(k), gate as i32);
            trail.reverse();
            return trail;
        }
        self.branch_out(p, dest, route_kind(k), lane)
    }

    fn branch_out(&self, p: V, dest: V, kind: usize, lane: i32) -> Vec<V> {
        // An ant already near a newly fallen drop can just collect it. After
        // banking food, the next trip starts from the gate it actually used.
        if p.distance(dest) < 2.0 {
            return self.spur(p, dest, kind);
        }
        let gate = HOMES.iter().position(|&h| h.distance(p) < 0.52);
        let selected = gate.or_else(|| {
            usize::try_from(lane)
                .ok()
                .filter(|&l| l < 4 && dest == self.captive)
        });
        let edges = self.lanes.iter().filter(|edge| edge.kind == kind);
        let Some((entry, start)) = edges
            .clone()
            .filter(|e| e.lane == e.to && selected.is_none_or(|l| l == e.lane))
            .flat_map(|e| e.points.iter().map(move |&point| (e, point)))
            .min_by(|a, b| p.distance_squared(a.1).total_cmp(&p.distance_squared(b.1)))
        else {
            return self.spur(p, dest, kind);
        };
        // Lanes are a directed acyclic graph ordered by stage. Relax each
        // junction once, charging more for leaving the path than following it.
        // A plant on the far side of a bend need not send a worker backwards.
        let mut cost = [[f32::INFINITY; 4]; lanes::STAGES + 1];
        let mut prev = [[None; 4]; lanes::STAGES + 1];
        cost[entry.stage][entry.lane] = 0.;
        let mut best = f32::INFINITY;
        let mut end = None;
        for e in edges.filter(|e| e.stage >= entry.stage) {
            let mut length = cost[e.stage][e.lane];
            if !length.is_finite() {
                continue;
            }
            let from = if e.stage == entry.stage {
                // Do not enter a crossing halfway along its length.
                let Some(index) = e.points.iter().position(|&pt| pt == start) else {
                    continue;
                };
                if e.lane != e.to && index != 0 {
                    continue;
                }
                index
            } else {
                0
            };
            let mut last = e.points[from];
            for (i, &point) in e.points.iter().enumerate().skip(from) {
                length += last.distance(point);
                last = point;
                if e.lane == e.to || i + 1 == e.points.len() {
                    let score = length + point.distance(dest) * 3.;
                    if score < best {
                        best = score;
                        end = Some((e, from, i));
                    }
                }
            }
            if length < cost[e.stage + 1][e.to] {
                cost[e.stage + 1][e.to] = length;
                prev[e.stage + 1][e.to] = Some((e, from, e.points.len() - 1));
            }
        }
        let Some((edge, _, index)) = end else {
            return self.spur(p, dest, kind);
        };
        // Assemble backwards, sharing endpoints between successive edges.
        let mut trail = self.spur(edge.points[index], dest, kind);
        trail.reverse();
        while let Some((e, from, to)) = end {
            trail.extend(e.points[from..to].iter().rev());
            end = prev[e.stage][e.lane];
        }
        if p != start {
            trail.extend(self.spur(p, start, kind).into_iter().rev().skip(1));
        }
        trail.reverse();
        trail.dedup();
        trail
    }

    pub(crate) fn walk_branch(&mut self, i: usize, dt: f32) {
        let u = &self.units[i];
        let (p, dest, k) = (u.p, u.dest, u.k);
        if p.distance(dest) < 0.04 {
            return;
        }
        let kind = route_kind(k);
        // Rebuild only on a task change or displacement by a charge.
        if u.route_end != dest
            || u.path.is_empty()
            || u.path.last().is_some_and(|q| p.distance(*q) > 1.05) && kind != 1
        {
            let mut path = self.branch(p, dest, k, u.lane);
            path.reverse();
            self.units[i].path = path;
            self.units[i].route_end = dest;
        }
        let u = &mut self.units[i];
        while u.path.last().is_some_and(|&q| q.distance(p) < 0.001) {
            u.path.pop();
        }
        let Some(&aim) = u.path.last() else {
            return;
        };
        let direct = (aim - p).normalize();
        let u = &self.units[i];
        // Queue behind another worker moving the same way, with the first
        // hatch leading at ties. Returning workers never block outgoing ones.
        let mut gap = f32::INFINITY;
        for other in &self.units {
            if other.team != 1
                || other.id == u.id
                || other.hp <= 0.
                || other.cargo != u.cargo
                || route_kind(other.k) != kind
                || other.dest != dest
            {
                continue;
            }
            let delta = other.p - p;
            let ahead = delta.dot(direct);
            let space = RADII[k] + RADII[other.k] + 0.08;
            if (ahead > 0.001 || (ahead.abs() <= 0.001 && other.id < u.id))
                && delta.length_squared() < space * space * 1.5
                && delta.perp_dot(direct).abs() < space * 0.65
            {
                gap = gap.min((ahead - space).max(0.));
            }
        }
        let u = &mut self.units[i];
        let turn = V::from_angle(u.angle).angle_to(direct);
        let limit = dt * TURN[k];
        u.angle += turn.clamp(-limit, limit);
        u.bank += (turn.clamp(-0.7, 0.7) - u.bank) * dt * 8.;
        let speed = SPEED[k] * if self.mode == "gather" { 0.84 } else { 1. };
        let target = speed * V::from_angle(turn).x.max(0.);
        let acceleration = dt * if k == 5 { 3. } else { 8. };
        u.velocity += (target - u.velocity).clamp(-acceleration, acceleration);
        let mut remaining = (u.velocity * dt).min(gap);
        while let Some(&next) = u.path.last() {
            if remaining <= 0. {
                break;
            }
            let distance = u.p.distance(next);
            let q = if distance <= remaining {
                u.path.pop();
                next
            } else {
                u.p.move_towards(next, remaining)
            };
            if kind != 1 && self.map.blocked(q, kind == 2) {
                u.path = self.map.path(u.p, dest, kind == 2);
                u.path.reverse();
                break;
            }
            u.p = q;
            remaining -= distance;
        }
        u.step += p.distance(u.p) * 11.;
        u.moving = p.distance_squared(u.p) > 0.000001;
        if k == 7 && self.map.water(u.p) != u.swimming {
            u.swimming = !u.swimming;
            let pos = u.p;
            self.emit(pos, "ripple", "");
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn worker_previews_reach_resources_and_captives() {
        for (level, &(mode, ..)) in LEVELS.iter().enumerate() {
            if mode != "rescue" {
                continue;
            }
            let g = Game::new(level, false, 1.);
            for (lane, &start) in HOMES.iter().enumerate() {
                let target = if matches!(lane, 0 | 3) {
                    g.drops[g.nearest_drop(start).unwrap()].p
                } else {
                    g.captive
                };
                let path = g.branch(start, target, 0, lane as i32);
                assert_eq!(path, g.worker_route(lane));
                assert_eq!(path[0], start);
                assert!(path.last().unwrap().distance(target) < 0.5);
                assert!(path.iter().all(|&p| !g.map.blocked(p, false)));
            }
        }
    }

    #[test]
    fn foragers_use_their_own_gate_and_travel_back_along_lanes() {
        let mut g = Game::new(2, false, 1.);
        g.units.clear();
        let dest = g.map.plants[4];
        for k in [0, 1] {
            let start = HOMES[0];
            let outbound = g.branch(start, dest, k, 0);
            let mut inbound = g.branch(dest, start, k, 3);
            inbound.reverse();
            assert_eq!(outbound, inbound);
            let first = g
                .lanes
                .iter()
                .find(|e| e.kind == k && e.lane == 0 && e.stage == 0 && e.to == 0)
                .unwrap();
            assert!(outbound.starts_with(&first.points));
            let i = g.spawn(k, 1, start);
            g.units[i].lane = 0;
            for target in [dest, start] {
                g.units[i].dest = target;
                for _ in 0..30 * 60 {
                    g.walk_branch(i, 1. / 30.);
                    let p = g.units[i].p;
                    assert!(k == 1 || !g.map.blocked(p, false));
                    if p.distance(target) < 0.08 {
                        break;
                    }
                }
                assert!(g.units[i].p.distance(target) < 0.08);
            }
        }
    }

    #[test]
    fn every_exit_can_supply_the_colony() {
        for level in 0..LEVELS.len() {
            let mut g = Game::new(level, false, 1.);
            let goals: Vec<_> = g
                .drops
                .iter()
                .map(|d| (0, d.p))
                .chain(g.map.plants.iter().map(|&p| (1, p)))
                .collect();
            for (lane, &start) in HOMES.iter().enumerate() {
                for &(k, goal) in &goals {
                    g.units.clear();
                    let i = g.spawn(k, 1, start);
                    g.units[i].lane = lane as i32;
                    for target in [goal, nearest(goal, &HOMES)] {
                        g.units[i].dest = target;
                        for _ in 0..30 * 70 {
                            g.walk_branch(i, 1. / 30.);
                            let p = g.units[i].p;
                            assert!(k == 1 || !g.map.blocked(p, false));
                            if p.distance(target) < 0.46 {
                                break;
                            }
                        }
                        assert!(
                            g.units[i].p.distance(target) < 0.46,
                            "level {level} lane {lane} species {k} at {:?} goal {target:?}",
                            g.units[i].p
                        );
                    }
                }
            }
        }
    }
}
