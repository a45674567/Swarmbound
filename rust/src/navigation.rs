//! Half-unit navigation grid shared by ground movement and foraging.
use super::*;

pub(crate) const RADII: [f32; 8] = [0.27, 0.32, 0.39, 0.32, 0.35, 0.49, 0.39, 0.37];
pub(crate) const TURN: [f32; 8] = [13., 6., 7., 11., 7., 4., 7., 9.];

// Keep a solid border around the playable grid. This lets the inner A* loop
// inspect all eight neighbours without special cases at a hive or bank.
const STRIDE: usize = 64;
const CELLS: usize = STRIDE * 38;
const LAND: u8 = 1;
const SWIM: u8 = 2;

#[derive(Clone, Debug)]
pub struct Map {
    pub plants: Vec<V>,
    pub stones: Vec<[f32; 3]>,
    // Centre and radii, shared with the terrain renderer.
    pub ponds: Vec<[f32; 4]>,
    blocked_cells: Vec<u8>,
}

fn position(id: usize) -> V {
    V::new((id % STRIDE) as f32, (id / STRIDE) as f32) * 0.5
}

fn id(x: i32, y: i32) -> usize {
    (y as usize) * STRIDE + x as usize
}

impl Map {
    pub fn new(level: usize, region: &str, mode: &str) -> Self {
        let (mut plants, mut stones) = match if level >= 11 { "valley" } else { region } {
            "grove" => (
                vec![V::new(11.2, 15.7), V::new(25.8, 5.3)],
                vec![
                    [5.0, 6.0, 0.93],
                    [11.0, 5.0, 1.15],
                    [15.8, 5.6, 1.28],
                    [19.6, 6.1, 1.64],
                    [26.7, 9.0, 0.96],
                    [23.3, 15.4, 1.28],
                    [15.7, 16.4, 1.8],
                    [6.4, 13.3, 1.1],
                    [20.3, 11.6, 0.67],
                ],
            ),
            "meadow" | "dusk" => (
                vec![
                    V::new(8.2, 14.0),
                    V::new(11.0, 18.0),
                    V::new(15.7, 7.4),
                    V::new(19.3, 13.0),
                    V::new(23.0, 4.0),
                ],
                vec![
                    [6.0, 9.0, 0.7],
                    [9.0, 9.4, 0.94],
                    [12.0, 6.0, 0.83],
                    [14.0, 5.0, 0.65],
                    [17.0, 11.9, 1.0],
                    [14.3, 15.7, 0.93],
                    [21.4, 9.2, 0.88],
                    [23.0, 7.7, 0.68],
                    [25.0, 15.9, 1.0],
                    [25.0, 11.2, 0.9],
                ],
            ),
            "sand" => (
                vec![
                    V::new(8.0, 5.3),
                    V::new(16.0, 9.7),
                    V::new(10.0, 16.8),
                    V::new(21.4, 15.8),
                    V::new(22.0, 4.6),
                ],
                vec![
                    [7.7, 10.0, 1.1],
                    [11.7, 6.5, 1.2],
                    [15.0, 4.6, 0.68],
                    [12.0, 13.0, 1.26],
                    [14.9, 14.2, 1.1],
                    [22.0, 9.6, 1.25],
                    [24.0, 8.2, 0.75],
                    [25.3, 13.4, 1.17],
                ],
            ),
            "pond" => (
                vec![
                    V::new(5.1, 6.3),
                    V::new(5.2, 11.4),
                    V::new(17.4, 12.4),
                    V::new(21.8, 11.5),
                    V::new(14.1, 2.1),
                    V::new(9.2, 17.9),
                ],
                vec![
                    [7.0, 10.0, 1.0],
                    [10.0, 10.0, 0.9],
                    [13.0, 10.5, 0.85],
                    [20.0, 8.2, 0.86],
                    [22.0, 7.0, 0.77],
                    [24.0, 10.0, 0.7],
                    [26.0, 13.7, 0.86],
                    [23.0, 18.96, 0.72],
                    [15.0, 14.8, 0.9],
                ],
            ),
            "valley" => (
                vec![V::new(6.0, 17.6), V::new(26.8, 7.1)],
                vec![
                    [6.0, 4.0, 1.1],
                    [8.0, 8.0, 0.77],
                    [21.0, 3.0, 0.85],
                    [25.0, 14.0, 1.18],
                    [13.0, 13.0, 1.3],
                    [15.0, 12.0, 1.3],
                    [17.0, 11.0, 1.4],
                    [17.2, 9.0, 0.77],
                    [17.6, 7.0, 0.77],
                    [18.0, 5.0, 0.77],
                    [18.2, 3.0, 0.92],
                ],
            ),
            _ => (
                vec![
                    V::new(9.0, 12.8),
                    V::new(13.0, 2.7),
                    V::new(22.0, 8.4),
                    V::new(24.0, 16.9),
                ],
                vec![
                    [7.4, 6.3, 1.0],
                    [10.0, 6.9, 0.65],
                    [14.0, 12.7, 0.9],
                    [16.0, 11.9, 0.63],
                    [19.0, 3.0, 1.1],
                    [26.6, 6.2, 0.84],
                    [26.5, 14.0, 0.86],
                    [11.7, 18.4, 0.83],
                ],
            ),
        };
        if mode == "boss" {
            stones.truncate(7);
            plants.push(V::new(8.5, 11.5));
        }
        if mode == "rescue" {
            plants.clear();
        }
        let mut map = Self {
            plants,
            stones,
            ponds: if mode == "boss" {
                vec![[17.35, 5.9, 2.85, 3.85]]
            } else if region == "pond" {
                vec![
                    [14., 3.25, 3.64, 2.06],
                    [8.35, 16.65, 3.3, 2.12],
                    [22.85, 16.48, 2.35, 2.02],
                ]
            } else {
                Vec::new()
            },
            blocked_cells: vec![LAND | SWIM; CELLS],
        };
        for y in 4..=36 {
            for x in 4..=61 {
                let index = id(x, y);
                let p = position(index);
                if !map
                    .stones
                    .iter()
                    .any(|&[x, y, r]| p.distance(V::new(x, y)) < r + 0.22)
                {
                    map.blocked_cells[index] = if map.shore(p) < 0.45 { LAND } else { 0 };
                }
            }
        }
        map
    }

    pub fn shore(&self, p: V) -> f32 {
        let mut distance: f32 = 100.;
        for &[x, y, rx, ry] in &self.ponds {
            let delta = p - V::new(x, y);
            let d = (delta / V::new(rx, ry)).length() - 1.;
            distance = distance.min(d * rx.min(ry) + 0.13 * (delta.x * 1.44 + delta.y * 0.8).sin());
        }
        distance
    }

    pub fn water(&self, p: V) -> bool {
        self.shore(p) < 0.
    }

    pub fn blocked(&self, p: V, swimmer: bool) -> bool {
        let c = (p * 2.).round().as_ivec2();
        !(4..=61).contains(&c.x)
            || !(4..=36).contains(&c.y)
            || self.blocked_cells[id(c.x, c.y)] & if swimmer { SWIM } else { LAND } != 0
    }

    // Closest point in the first open square ring, resolving ties by x then y.
    fn cell(&self, p: V, mask: u8) -> usize {
        let c = (p * 2.).round().as_ivec2();
        let x = c.x.clamp(4, 61);
        let y = c.y.clamp(4, 36);
        for r in 0..=13 {
            let mut best = None;
            let mut distance = i32::MAX;
            for a in (x - r).max(4)..=(x + r).min(61) {
                for b in (y - r).max(4)..=(y + r).min(36) {
                    let d = (a - x).pow(2) + (b - y).pow(2);
                    let i = id(a, b);
                    if d < distance && self.blocked_cells[i] & mask == 0 {
                        best = Some(i);
                        distance = d;
                    }
                }
            }
            if let Some(i) = best {
                return i;
            }
        }
        id(5, 9)
    }

    pub fn walkable(&self, p: V) -> V {
        position(self.cell(p, LAND))
    }

    pub fn path(&self, from: V, to: V, swimmer: bool) -> Vec<V> {
        let mask = if swimmer { SWIM } else { LAND };
        let start = self.cell(from, mask);
        let end = self.cell(to, mask);
        if start == end {
            return vec![position(start)];
        }
        let goal = position(end);
        let mut nodes = vec![Node::default(); CELLS];
        let mut open = Vec::with_capacity(96);
        nodes[start].cost = 0.;
        open.push(start);
        while let Some(&here) = open.first() {
            if here == end {
                let mut path = vec![goal];
                let mut prev = end;
                while prev != start {
                    prev = nodes[prev].prev;
                    path.push(position(prev));
                }
                path.reverse();
                return path;
            }
            pop(&mut open, &mut nodes);
            nodes[here].closed = true;
            let up = here - STRIDE;
            let down = here + STRIDE;
            let sides = [up, here + 1, down, here - 1];
            let diagonal = [up - 1, up + 1, down + 1, down - 1];
            let clear = sides.map(|n| self.blocked_cells[n] & mask == 0);
            // Clockwise from north, then northwest. A diagonal requires both
            // adjacent cardinal cells, including each swimmer's rock margin.
            for (order, n) in sides.into_iter().chain(diagonal).enumerate() {
                if nodes[n].closed || self.blocked_cells[n] & mask != 0 {
                    continue;
                }
                let step = if order < 4 {
                    1.
                } else {
                    if !clear[order - 4] || !clear[(order - 1) % 4] {
                        continue;
                    }
                    std::f32::consts::SQRT_2
                };
                let cost = nodes[here].cost + step;
                if cost >= nodes[n].cost {
                    continue;
                }
                if nodes[n].cost.is_infinite() {
                    nodes[n].slot = open.len();
                    open.push(n);
                }
                nodes[n].prev = here;
                nodes[n].cost = cost;
                nodes[n].estimate = cost + position(n).distance(goal) * 2.;
                promote(&mut open, &mut nodes, n);
            }
        }
        Vec::new()
    }
}

// The same grid point can improve many times. Keep a single indexed heap
// entry per point so stale entries cannot change equally good route choices.
#[derive(Clone, Copy)]
struct Node {
    prev: usize,
    slot: usize,
    cost: f32,
    estimate: f32,
    closed: bool,
}
impl Default for Node {
    fn default() -> Self {
        Self {
            prev: 0,
            slot: 0,
            cost: f32::INFINITY,
            estimate: f32::INFINITY,
            closed: false,
        }
    }
}

impl Node {
    fn before(self, other: Self) -> bool {
        self.estimate < other.estimate
            || (self.estimate == other.estimate && self.cost > other.cost)
    }
}
fn promote(open: &mut [usize], nodes: &mut [Node], n: usize) {
    let mut slot = nodes[n].slot;
    while slot > 0 {
        let parent = (slot - 1) / 2;
        let p = open[parent];
        if !nodes[n].before(nodes[p]) {
            break;
        }
        nodes[p].slot = slot;
        open[slot] = p;
        slot = parent;
    }
    open[slot] = n;
    nodes[n].slot = slot;
}

fn pop(open: &mut Vec<usize>, nodes: &mut [Node]) {
    let tail = open.pop().unwrap();
    if open.is_empty() {
        return;
    }
    let mut slot = 0;
    while 2 * slot + 1 < open.len() {
        let mut child = 2 * slot + 1;
        if child + 1 < open.len() && !nodes[open[child]].before(nodes[open[child + 1]]) {
            child += 1;
        }
        open[slot] = open[child];
        nodes[open[slot]].slot = slot;
        slot = child;
    }
    nodes[tail].slot = slot;
    promote(open, nodes, tail);
}

impl Game {
    pub fn walk(&mut self, i: usize, dt: f32) {
        let u = &mut self.units[i];
        let p = u.p;
        let mut aim = u.dest;
        let flying = matches!(u.k, 1 | 4);
        let swimmer = u.k == 7;
        if !flying {
            if u.route_end.distance(aim) > 0.56 || (u.path.is_empty() && p.distance(aim) > 1.) {
                u.route_end = aim;
                u.path = self.map.path(p, aim, swimmer);
                if u.path.len() > 1 {
                    u.path.remove(0);
                }
            }
            while u.path.first().is_some_and(|&pt| p.distance(pt) < 0.34) {
                u.path.remove(0);
            }
            if let Some(&next) = u.path.first() {
                if p.distance(aim) > 0.78 {
                    aim = next;
                }
            }
        }
        if p.distance(aim) < 0.08 {
            return;
        }
        let direct = (aim - p).normalize();
        let u = &self.units[i];
        let mut steer = V::ZERO;
        for other in &self.units {
            if other.id == u.id || other.team != u.team || flying != matches!(other.k, 1 | 4) {
                continue;
            }
            let separation = p - other.p;
            let dist = separation.length_squared();
            let gap = RADII[u.k] + RADII[other.k];
            if dist < gap * gap {
                if dist < 0.00001 {
                    steer.y += if u.id > other.id { 0.55 } else { -0.55 };
                } else {
                    steer += separation.normalize() * (gap - dist.sqrt());
                }
            }
        }
        let u = &mut self.units[i];
        let delta = (direct + steer.clamp_length_max(0.74)).normalize();
        // Fold the difference, including the sign of exact half-turns.
        let d = (delta.to_angle() - u.angle) % std::f32::consts::TAU;
        let turn = 2. * d % std::f32::consts::TAU - d;
        let limit = dt * TURN[u.k];
        u.angle += turn.clamp(-limit, limit);
        u.bank += (turn.clamp(-0.7, 0.7) - u.bank) * dt * 8.;
        let mut speed = SPEED[u.k] * if self.mode == "gather" { 0.84 } else { 1. };
        if u.k == 5 && u.charge > 0. {
            speed *= 2.8;
        }
        let acceleration = dt * if u.k == 5 { 3. } else { 8. };
        let target = speed * V::from_angle(turn).x.max(0.);
        u.velocity += (target - u.velocity).clamp(-acceleration, acceleration);
        let mut step = V::from_angle(u.angle) * p.distance(aim).min(u.velocity * dt);
        if !flying && self.map.blocked(p + step, swimmer) {
            step = direct * step.length();
            if self.map.blocked(p + step, swimmer) {
                u.route_end = V::ZERO;
                u.path.clear();
                return;
            }
        }
        u.p += step;
        u.step += step.length() * 11.;
        u.moving = step.length_squared() > 0.000001;
        if swimmer && self.map.water(u.p) != u.swimming {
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
    fn godot_route_parity() {
        // Godot 4.7 AStarGrid2D checksums for every distinct obstacle mask.
        // Hash the half-cell IDs in allied lane, rival lane, then grid order.
        // Length alone cannot catch changes to a detour around a sentry.
        for (level, region, mode, expected) in [
            (0, "dell", "gather", 245002209),
            (2, "meadow", "attack", 430434338),
            (4, "sand", "rescue", 1243991695),
            (5, "grove", "attack", 1660862351),
            (8, "pond", "survive", 1202085925),
            (11, "sand", "rescue", 1593574224),
            (12, "sand", "boss", 954158247),
        ] {
            let map = Map::new(level, region, mode);
            let mut hash = 1_u64;
            for a in HOMES {
                for b in FOES {
                    for swimmer in [false, true] {
                        let route = map.path(a, b, swimmer);
                        assert!(!route.is_empty());
                        for p in route {
                            assert!(!map.blocked(p, swimmer));
                            hash = (hash * 31 + (2. * p.x) as u64 + 64 * (2. * p.y) as u64)
                                % 2147483647;
                        }
                    }
                }
            }
            assert_eq!(hash, expected, "level {level}");
        }
    }

    #[test]
    fn river_and_rock_clearance() {
        let map = Map::new(12, "sand", "boss");
        let dry = map.path(HOMES[0], FOES[0], false);
        let swim = map.path(HOMES[0], FOES[0], true);
        assert!(swim.len() < dry.len());
        assert!(swim.iter().any(|&p| map.water(p)));
        assert!(dry.iter().all(|&p| map.shore(p) >= 0.45));
        for pair in dry.windows(2) {
            let [a, b] = [pair[0], pair[1]];
            assert!(!map.blocked(V::new(a.x, b.y), false));
            assert!(!map.blocked(V::new(b.x, a.y), false));
        }
        let rock = V::new(6., 4.);
        assert!(map.blocked(rock, true));
        assert!(!map.blocked(map.walkable(rock), false));
        assert_eq!(map.walkable(V::new(-1., 54.)), V::new(2., 18.));
        assert!(Map::new(11, "sand", "rescue").plants.is_empty());
    }

    #[test]
    fn motion_and_swimming_at_thirty_ticks_per_second() {
        // Positions, gait phase and bank crossing after six seconds in the
        // Godot finale with no neighbours. Ground units turn to go around.
        for (k, target, stride) in [
            (0, V::new(11.0, 11.38608), 70.27773),
            (1, V::new(18.83289, 5.0), 86.16178),
            (5, V::new(11.00003, 9.51252), 49.97301),
            (7, V::new(18.59824, 5.0), 83.58044),
        ] {
            let mut game = Game::new(12, false, 1.);
            game.units.clear();
            let i = game.spawn(k, 1, V::new(11., 5.));
            game.units[i].dest = V::new(24., 5.);
            for _ in 0..180 {
                game.walk(i, 1. / 30.);
            }
            let u = &game.units[i];
            assert!(
                u.p.distance(target) < 0.001,
                "species {k} reached {:?}",
                u.p
            );
            assert!((u.step - stride).abs() < 0.001);
            assert_eq!(u.swimming, k == 7);
            for _ in 0..180 {
                game.walk(i, 1. / 30.);
            }
            assert!(!game.units[i].swimming);
            let ripples = game.effects.iter().filter(|e| e.1 == "ripple").count();
            assert_eq!(ripples, if k == 7 { 2 } else { 0 });
        }
    }

    #[test]
    fn coincident_friendly_units_separate_without_mixing_flight_layers() {
        let mut game = Game::new(0, false, 1.);
        game.units.clear();
        let start = V::new(5., 10.);
        for k in [0, 0, 1] {
            let i = game.spawn(k, 1, start);
            game.units[i].dest = start + V::X * 5.;
        }
        for _ in 0..15 {
            for i in 0..3 {
                game.walk(i, 1. / 30.);
            }
        }
        assert!(game.units[0].p.y < start.y);
        assert!(game.units[1].p.y > start.y);
        assert_eq!(game.units[2].p.y, start.y);
    }
}
