//! Both armies walk the same polylines in opposite directions. The only time a
//! new edge can be chosen is on arrival at a node. In particular, neither an
//! attack nor issuing/cancelling an order changes the current edge.
use super::*;
use lanes::{Edge, STAGES};
use navigation::{RADII, TURN};

#[derive(Clone, Copy, Debug)]
pub(crate) struct LaneCursor {
    pub edge: usize,
    // Distance travelled from the unit's end of this edge.
    pub distance: f32,
    slot: f32,
    offset: f32,
}

pub(crate) fn kind(k: usize) -> usize {
    match k {
        1 | 4 => 1,
        7 => 2,
        _ => 0,
    }
}

impl Edge {
    fn length(&self) -> f32 {
        self.points.windows(2).map(|w| w[0].distance(w[1])).sum()
    }

    fn sample(&self, distance: f32, sign: i32) -> (V, V) {
        let mut s = if sign > 0 {
            distance
        } else {
            self.length() - distance
        };
        for ab in self.points.windows(2) {
            let delta = ab[1] - ab[0];
            let len = delta.length();
            if len > 0. && s <= len {
                let tangent = delta / len;
                return (ab[0] + tangent * s.max(0.), tangent * sign as f32);
            }
            s -= len;
        }
        let n = self.points.len();
        (
            self.points[n - 1],
            (self.points[n - 1] - self.points[n - 2]).normalize_or_zero() * sign as f32,
        )
    }

    fn nearest(&self, p: V) -> V {
        self.points
            .windows(2)
            .map(|ab| {
                let d = ab[1] - ab[0];
                ab[0] + d * ((p - ab[0]).dot(d) / d.length_squared().max(1e-8)).clamp(0., 1.)
            })
            .min_by(|a, b| a.distance_squared(p).total_cmp(&b.distance_squared(p)))
            .unwrap_or(self.points[0])
    }
}
impl Game {
    fn edge_at(&self, network: usize, stage: usize, lane: usize, target: usize) -> usize {
        self.lanes
            .iter()
            .enumerate()
            .filter(|(_, e)| e.kind == network && e.stage == stage && e.lane == lane)
            .min_by_key(|(_, e)| (e.to.abs_diff(target), e.to != lane))
            .expect("missing main lane")
            .0
    }

    pub(crate) fn start_lane(&mut self, i: usize, lane: usize) {
        let u = &self.units[i];
        let network = kind(u.k);
        let first = if u.team > 0 { 0 } else { STAGES - 1 };
        let edge = self.edge_at(network, first, lane, lane);
        let slot = self
            .units
            .iter()
            .rev()
            .filter(|b| b.team == u.team && b.lane == lane as i32 && kind(b.k) == network)
            .find_map(|b| b.cursor.map(|c| -c.slot))
            .unwrap_or(1.);
        let u = &mut self.units[i];
        u.lane = lane as i32;
        u.raid = u.lane;
        u.cursor = Some(LaneCursor {
            edge,
            distance: 0.,
            slot,
            offset: 0.,
        });
    }

    pub(crate) fn select_lanes(&mut self, p: V) {
        let water_order = self.map.water(p) && self.units.iter().any(|u| u.team > 0 && u.k == 7);
        for network in 0..3 {
            let main = self
                .lanes
                .iter()
                .filter(|e| e.kind == network && e.to == e.lane);
            let nearest = |a: &(usize, V), b: &(usize, V)| {
                a.1.distance_squared(p).total_cmp(&b.1.distance_squared(p))
            };
            // Project onto submerged samples only, even if the tap is right
            // beside a dry approach. Keep the regular projection as fallback.
            let wet = if network == 2 && water_order {
                main.clone()
                    .flat_map(|e| e.points.iter().map(move |&at| (e.lane, at)))
                    .filter(|(_, at)| self.map.water(*at))
                    .min_by(nearest)
            } else {
                None
            };
            let (lane, pos) = wet.unwrap_or_else(|| {
                main.map(|e| (e.lane, e.nearest(p)))
                    .min_by(nearest)
                    .unwrap()
            });
            self.rally_lanes[network] = lane;
            // A channel tap should not put the only flag on a distant bank.
            // Ground fighters still receive their own nearest dry lane.
            if network == 0 || wet.is_some() {
                self.rally = pos;
            }
        }
    }

    // Displace on the occupied corridor, never across a junction or wall.
    pub(crate) fn push_on_lane(lanes: &[Edge], u: &mut Unit, away: V) {
        let c = u.cursor.as_mut().unwrap();
        let e = &lanes[c.edge];
        let tangent = e.sample(c.distance, u.team).1;
        c.distance = (c.distance + away.dot(tangent)).clamp(0., e.length());
        c.offset = 0.;
        u.p = e.sample(c.distance, u.team).0;
        u.velocity = 0.;
    }

    pub(crate) fn march(&mut self, i: usize, dt: f32) {
        let u = &self.units[i];
        let mut c = u.cursor.unwrap();
        let edge = &self.lanes[c.edge];
        let length = edge.length();
        let ally = u.team > 0;
        let defending = ally && (u.k == 6 || matches!(self.mode, "gather" | "survive"));
        // Finish a committed turn even if the order has just expired.
        if defending
            && self.order_time <= 0.
            && edge.to == edge.lane
            && edge.stage >= (if self.mode == "gather" { 4 } else { 2 })
        {
            self.units[i].velocity = 0.;
            return;
        }
        let (center, tangent) = edge.sample(c.distance, u.team);
        let ahead = edge.sample((c.distance + 0.34).min(length), u.team).0;
        let dir = if center.distance_squared(ahead) > 1e-6 {
            (ahead - center).normalize()
        } else {
            tangent
        };
        let turn = (dir.to_angle() - u.angle)
            .sin()
            .atan2((dir.to_angle() - u.angle).cos());
        let limit = dt * TURN[u.k];
        let mut speed = SPEED[u.k] * if self.mode == "gather" { 0.84 } else { 1. };
        if u.k == 5 && u.charge > 0. {
            speed *= 2.8;
        }
        if length - c.distance < 0.5 {
            speed *= 0.8;
        }
        speed *= turn.cos().max(0.);
        let acc = dt * if u.k == 5 { 3. } else { 8. };
        let mut velocity = u.velocity + (speed - u.velocity).clamp(-acc, acc);
        let half = (edge.width * 0.5 - RADII[u.k]).max(0.);
        // Ease into single file ahead of a turn. Limit offsets by the
        // available clearance ahead, avoiding a late snap at a rock face.
        let mut desired = c.slot * if half >= 0.43 { 0.43 } else { 0. };
        let room = (length - c.distance).min(c.distance);
        desired *= (room / 0.68).clamp(0., 1.);
        // Keep the formation close to the centre in rock cuts and at gates.
        if edge.kind != 1
            && [0., 0.18, 0.36, 0.54].into_iter().any(|s| {
                let (at, axis) = edge.sample((c.distance + s).min(length), u.team);
                self.map.blocked(at + axis.perp() * desired, edge.kind == 2)
            })
        {
            desired = 0.;
        }
        let last = if ally {
            edge.stage == STAGES - 1
        } else {
            edge.stage == 0
        };
        let slide = dt * 1.05;
        let offset = c.offset + (desired - c.offset).clamp(-slide, slide);
        let mut step = (velocity * dt).min(length - c.distance);
        let mut lateral = offset;
        let mut pos;
        if c.distance >= length - 0.0001 {
            // A knockback may have moved this bug exactly to an endpoint.
            c.distance = (length - 0.0002).max(0.);
            step = length - c.distance;
        }
        {
            let (next, _) = edge.sample(c.distance + step, u.team);
            pos = next + dir.perp() * lateral;
            if edge.kind != 1 && self.map.blocked(pos, edge.kind == 2) {
                lateral = 0.;
                pos = next;
            }
            let mut blocked = false;
            for other in &self.units {
                if other.team != u.team
                    || other.hp <= 0.
                    || other.id == u.id
                    || other.cursor.is_none()
                    || (kind(other.k) == 1) != (edge.kind == 1)
                {
                    continue;
                }
                let d = other.p - u.p;
                let gap = RADII[u.k] + RADII[other.k] + 0.08;
                if pos.distance_squared(other.p) >= gap * gap {
                    continue;
                }
                // Total order on the common junction sequence. Two insects
                // arriving from different directions must agree who yields.
                // Angle-based priority can make both see the other "ahead".
                let next = other.cursor.unwrap();
                let route = &self.lanes[next.edge];
                let precedence = if edge.stage != route.stage {
                    if ally {
                        route.stage > edge.stage
                    } else {
                        route.stage < edge.stage
                    }
                } else {
                    let a = (c.distance / length * 1024.).round() as i32;
                    let b = (next.distance / route.length() * 1024.).round() as i32;
                    b > a || (b == a && other.id < u.id)
                };
                if precedence
                    && (d.length_squared() < 0.0001
                        || pos.distance_squared(other.p) < d.length_squared())
                {
                    blocked = true;
                    break;
                }
            }
            if blocked {
                step = 0.;
                velocity = 0.;
            }
        }
        let u = &mut self.units[i];
        u.angle += turn.clamp(-limit, limit);
        u.bank += (turn.clamp(-0.7, 0.7) - u.bank) * dt * 8.;
        u.velocity = velocity;
        u.moving = step > 1e-5;
        if !u.moving {
            return;
        }
        u.step += pos.distance(u.p) * 11.;
        u.p = pos;
        u.dest = ahead;
        c.distance += step;
        c.offset = lateral;
        u.cursor = Some(c);
        if edge.kind == 2 && self.map.water(pos) != u.swimming {
            u.swimming = !u.swimming;
            self.effects.push((pos, "ripple".into(), String::new()));
        }
        if c.distance < length - 0.0001 {
            return;
        }
        let lane = if ally { edge.to } else { edge.lane };
        u.lane = lane as i32;
        u.raid = u.lane;
        // The final approach to a prisoner is a fixed spur from this lane.
        if ally && self.mode == "rescue" && (pos.x >= self.captive.x - 5. || last) {
            u.cursor = None;
            u.dest = self.captive;
            return;
        }
        if last {
            if !defending {
                self.raid_hive(i);
            }
            return;
        }
        let stage = if ally { edge.stage + 1 } else { edge.stage - 1 };
        let target = if ally && self.order_time > 0. {
            self.rally_lanes[edge.kind]
        } else {
            lane
        };
        c.edge = self.edge_at(edge.kind, stage, lane, target);
        c.distance = 0.;
        self.units[i].cursor = Some(c);
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    const DT: f32 = 1. / 30.;
    fn meadow() -> Game {
        let mut g = Game::new(2, true, 1.);
        g.units.clear();
        g.countdown = 1000.;
        g.enemy_hp = 1000;
        g
    }
    fn advance(g: &mut Game, n: usize) {
        for _ in 0..n {
            g.tick(DT);
        }
    }
    fn current(g: &Game) -> &Edge {
        &g.lanes[g.units[0].cursor.unwrap().edge]
    }

    #[test]
    fn committed_turn_survives_expiry_then_breaches_new_gate() {
        let mut g = meadow();
        g.spawn(5, 1, HOMES[0]);
        g.direct(FOES[1]);
        assert_eq!(g.rally_lanes, [1, 1, 1]);
        advance(&mut g, 179);
        assert!(g.order_time > 0.);
        assert_eq!((current(&g).lane, current(&g).to), (0, 1));
        advance(&mut g, 1);
        assert_eq!(g.order_time, 0.);
        advance(&mut g, 180);
        assert_eq!(g.units[0].lane, 1);
        for _ in 0..1500 {
            g.tick(DT);
            if g.units.is_empty() {
                break;
            }
        }
        assert!(g.units.is_empty());
        assert_eq!(g.breach_times[1].len(), 1);
        assert_eq!(g.enemy_hp, 980);
    }
    #[test]
    fn expired_order_does_not_reserve_a_future_turn() {
        let mut g = meadow();
        g.spawn(5, 1, HOMES[1]);
        g.direct(FOES[2]);
        advance(&mut g, 630);
        assert_eq!(g.units[0].lane, 1);
        assert_eq!(current(&g).to, 1);
    }
    #[test]
    fn replacement_order_and_repeated_junctions() {
        let mut g = meadow();
        g.spawn(3, 1, HOMES[0]);
        g.direct(FOES[0]);
        advance(&mut g, 35);
        g.direct(FOES[3]);
        assert_eq!(g.order_time, 6.);
        for _ in 0..6 {
            let old = g.units[0].lane;
            g.direct(FOES[3]);
            advance(&mut g, 120);
            assert!((old..=old + 1).contains(&g.units[0].lane));
        }
        assert_eq!(g.units[0].lane, 3);
    }
    #[test]
    fn no_chase_and_resume_after_contact() {
        let mut g = meadow();
        g.spawn(2, 1, HOMES[0]);
        let across = g.spawn(0, -1, HOMES[0] + V::Y * 2.);
        g.direct(FOES[0]);
        for _ in 0..60 {
            g.brain(0, DT);
        }
        assert!(g.units[0].p.x > 3.7);
        assert_eq!(g.units[across].hp, 12.);
        g.units[across].p = g.units[0].p + V::X * 0.7;
        g.units[across].hp = 1.;
        let p = g.units[0].p;
        g.brain(0, DT);
        assert_eq!(g.units[0].p, p);
        for _ in 0..60 {
            g.brain(0, DT);
        }
        assert!(g.units[0].p.x > p.x + 0.75);
        assert_eq!(g.units[0].lane, 0);
    }
    #[test]
    fn channels_are_exclusive_and_lead_to_the_far_bank() {
        for (level, lane, tap) in [
            (8, 0, V::new(12., 3.)),
            (8, 3, V::new(8., 16.)),
            (12, 0, V::new(17., 5.)),
            (12, 1, V::new(17., 8.)),
        ] {
            let mut g = Game::new(level, level == 8, 1.);
            g.units.clear();
            g.countdown = 1000.;
            g.enemy_hp = 1000;
            g.spawn(7, 1, HOMES[lane]);
            g.spawn(2, 1, HOMES[lane]);
            g.direct(tap);
            assert_eq!(g.rally_lanes[2], lane);
            assert!(g.map.water(g.rally), "level {level} lane {lane}");
            assert!(g.map.blocked(g.rally, false) && !g.map.blocked(g.rally, true));
            let mut entries = 0;
            let mut wet = false;
            let mut emerged = false;
            for _ in 0..1800 {
                g.tick(DT);
                for u in &g.units {
                    let water = g.map.water(u.p);
                    if u.k == 7 {
                        assert_eq!(u.swimming, water);
                        entries += usize::from(!wet && water);
                        emerged |= wet && !water;
                        wet = water;
                    } else {
                        assert!(!water && !u.swimming);
                    }
                }
                if g.units.is_empty() {
                    break;
                }
            }
            assert_eq!(
                entries,
                if level == 8 && lane == 3 { 2 } else { 1 },
                "level {level} lane {lane}"
            );
            assert!(emerged && g.units.is_empty());
        }
    }

    #[test]
    fn water_rally_joins_at_a_launch_and_stays_after_expiry() {
        let mut g = Game::new(8, true, 1.);
        g.units.clear();
        g.countdown = 1000.;
        g.spawn(7, 1, HOMES[1]);
        g.spawn(3, 1, HOMES[1]);
        g.direct(V::new(13., 3.));
        advance(&mut g, 180);
        assert_eq!(g.order_time, 0.);
        advance(&mut g, 170);
        assert!(g.units[0].swimming && g.units[0].lane == 0);
        assert!(!g.map.water(g.units[1].p));
    }

    #[test]
    fn congested_column_clears_the_merge() {
        let mut g = meadow();
        for i in 0..12 {
            g.spawn(2, 1, HOMES[i % 2]);
        }
        g.direct(FOES[1]);
        for _ in 0..2700 {
            g.tick(DT);
            for u in &g.units {
                let c = u.cursor.unwrap();
                let edge = &g.lanes[c.edge];
                assert!(u.p.distance(edge.nearest(u.p)) <= edge.width / 2. + 0.001);
                assert!(!g.map.blocked(u.p, false));
            }
        }
        assert!(
            g.units.is_empty(),
            "blocked: {:?}",
            g.units.iter().map(|u| u.p).collect::<Vec<_>>()
        );
        assert_eq!(g.enemy_hp, 880);
    }
    #[test]
    fn all_species_stay_on_their_network_across_every_map() {
        for level in [0, 2, 3, 5, 8, 11, 12] {
            for k in [2, 3, 4, 5, 7] {
                let mut g = Game::new(level, false, 1.);
                g.mode = "attack";
                g.countdown = 1000.;
                g.enemy_hp = 1000;
                g.units.clear();
                for door in HOMES {
                    g.spawn(k, 1, door);
                }
                for t in 0..3000 {
                    if t % 85 == 0 {
                        g.direct(FOES[(level + t / 85) % 4]);
                    }
                    g.tick(DT);
                    for u in &g.units {
                        let c = u.cursor.unwrap();
                        let edge = &g.lanes[c.edge];
                        assert_eq!(edge.kind, kind(k));
                        assert!(u.p.distance(edge.nearest(u.p)) <= edge.width / 2. + 0.001);
                        assert!(
                            k == 4 || !g.map.blocked(u.p, k == 7),
                            "map={level} k={k} pos={:?}",
                            u.p
                        );
                    }
                    if g.units.is_empty() {
                        break;
                    }
                }
                assert!(
                    g.units.is_empty(),
                    "map={level} k={k} blocked {:?}",
                    g.units.iter().map(|u| u.p).collect::<Vec<_>>()
                );
            }
        }
    }
}
