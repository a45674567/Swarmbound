//! Directed lane network, oriented from the jade hive to the red hive.
use super::*;

pub const STAGES: usize = 8;
#[derive(Serialize, Debug, Clone)]
pub struct Edge {
    pub points: Vec<V>,
    pub width: f32,
    pub kind: usize,
    pub lane: usize,
    pub to: usize,
    pub stage: usize,
}

// Each row lists the seven interior junction heights of one main route.
// X positions follow a common rhythm except around the valley and pond.
type Profile = [[f32; STAGES - 1]; 4];
const DELL: Profile = [
    [4., 4., 5., 4.5, 5.5, 4., 4.],
    [8., 8.5, 8., 7.5, 8.5, 9., 8.],
    [12., 12., 11., 10., 12., 12.5, 12.],
    [16., 15., 16., 15., 16., 16., 16.5],
];
const MEADOW: Profile = [
    [4., 5., 3.5, 3.5, 4., 3., 4.],
    [7., 7., 8., 7.5, 7., 6., 7.5],
    [12., 12., 11.5, 10., 10.5, 12., 13.],
    [16., 15.5, 17.5, 17.5, 16., 17., 17.5],
];
const SAND: Profile = [
    [4., 4.5, 4., 3., 4., 4.5, 4.],
    [7.5, 7.5, 9., 8., 7.5, 6.5, 7.],
    [12.5, 12.5, 11., 11.5, 12.5, 12., 11.],
    [16., 16.5, 16., 16.5, 15.5, 16., 16.],
];
const GROVE: Profile = [
    [4., 4.5, 3., 3., 3., 4., 4.5],
    [8., 8., 7.5, 8., 8.5, 8., 7.],
    [11., 11.5, 12., 11., 10., 11.5, 12.],
    [16., 16.5, 15., 13.5, 16., 17.5, 16.5],
];
const BANK: Profile = [
    [4.6, 4., 6.45, 6.45, 4.5, 4.1, 4.6],
    [8.5, 8., 8., 9., 10., 8.5, 9.5],
    [11.75, 12., 12.25, 11., 12., 11.5, 12.],
    [14.8, 13.10, 14.4, 13., 14.45, 13.5, 15.45],
];
// Only the vertices inside each pond differ. Beetles walk along
// the same dry approaches and rejoin at the first node past the pool.
const WATER: Profile = [
    [4.6, 4., 3.78, 3.82, 4.5, 4.1, 4.6],
    BANK[1],
    BANK[2],
    [14.8, 15.82, 14.4, 13., 14.45, 15.9, 15.45],
];
// Both dry valley maps funnel ground traffic around the south end of
// the central ridge. Leave two approaches to the Queen at (26, 10).
const VALLEY: Profile = [
    [6., 7.5, 14.1, 14.3, 10.25, 4.5, 5.],
    [9., 10., 15.2, 15.5, 11.5, 7.5, 7.5],
    [12.5, 15., 16.9, 16.75, 13., 10., 10.],
    [16., 17., 18., 18., 16.5, 12., 12.],
];
const CHANNEL: Profile = [
    [6., 6., 4., 5., 4.5, 5., 4.],
    // Cross above the rock teeth and rejoin the Queen's approach.
    [9., 10., 8., 8., 9., 9.5, 10.],
    [12.5, 13.5, 15.5, 14., 12., 11., 12.],
    [16., 17., 17., 17., 16., 12.5, 12.],
];
const AIR: Profile = [
    [3.5, 3., 4., 5., 3., 4., 3.5],
    [8., 6., 7., 9., 8., 6., 7.],
    [11.5, 10., 12., 12., 11., 12., 13.],
    [17., 15., 16., 17.5, 16., 16., 17.],
];

#[derive(Clone, Copy, PartialEq)]
enum Layout {
    Dell,
    Meadow,
    Sand,
    Grove,
    Bank,
    Water,
    Valley,
    Channel,
    Air,
}
use Layout::*;

fn route(layout: Layout, lane: usize) -> [V; STAGES + 1] {
    let profile = match layout {
        Dell => &DELL,
        Meadow => &MEADOW,
        Sand => &SAND,
        Grove => &GROVE,
        Bank => &BANK,
        Water => &WATER,
        Valley => &VALLEY,
        Channel => &CHANNEL,
        Air => &AIR,
    };
    let mut path = [V::ZERO; STAGES + 1];
    path[0] = HOMES[lane];
    path[STAGES] = FOES[lane];
    let mut xs = [5., 8., 12., 16., 20., 23., 26.];
    if matches!(layout, Bank | Water) && lane == 3 {
        xs[0] = 4.;
    }
    if layout == Valley {
        xs[1] = [10., 8., 8., 8.][lane];
        xs[2] = [11., 10.75, 12., 12.][lane];
        xs[4] = [21.5, 21.75, 21.75, 21.5][lane];
        xs[5] = [23., 24., 24.5, 24.25][lane];
    }
    for (i, x) in xs.into_iter().enumerate() {
        path[i + 1] = V::new(x, profile[lane][i]);
    }
    path
}

// Catmull–Rom interpolates the junctions exactly. Record the authored endpoints
// instead of evaluating the polynomial there to avoid drift at lane changes.
fn curve(a: V, b: V, c: V, d: V) -> Vec<V> {
    let n = (b.distance(c) * 4.).ceil() as usize;
    let mut pts = Vec::with_capacity(n + 1);
    pts.push(b);
    for i in 1..n {
        let t = i as f32 / n as f32;
        pts.push(
            b + (c - b) * (t * t * (3. - 2. * t))
                + ((c - a) * (1. - t) - (d - b) * t) * (0.5 * t * (1. - t)),
        );
    }
    pts.push(c);
    pts
}

// Indices of stages carrying a two-way choice between adjacent lanes.
// Every layout provides at least one path from each outer gate to the other.
// Branches occupy an entire segment, including the turn into the next lane.
fn junctions(layout: Layout) -> [[usize; 2]; 3] {
    match layout {
        Grove => [[1, 6], [3, 5], [2, 4]],
        Bank | Water => [[1, 6], [4, 5], [2, 5]],
        Valley => [[2, 5], [3, 6], [1, 5]],
        Channel => [[1, 5], [2, 6], [1, 5]],
        Dell => [[1, 5], [2, 4], [1, 5]],
        Air => [[1, 5], [3, 6], [1, 5]],
        Meadow | Sand => [[1, 5], [3, 4], [1, 5]],
    }
}

pub fn build(map: &Map, level: usize, region: &str, mode: &str) -> Vec<Edge> {
    let ground = if level >= 11 {
        Valley
    } else {
        match region {
            "meadow" | "dusk" => Meadow,
            "grove" => Grove,
            "sand" => Sand,
            "pond" => Bank,
            _ => Dell,
        }
    };
    let water = if mode == "boss" {
        Channel
    } else if region == "pond" {
        Water
    } else {
        ground
    };
    let mut edges = Vec::new();
    for (kind, layout) in [ground, Air, water].into_iter().enumerate() {
        let paths: [_; 4] = std::array::from_fn(|lane| route(layout, lane));
        let links = junctions(layout);
        for stage in 0..STAGES {
            for (lane, from) in paths.iter().enumerate() {
                for (to, dest) in paths.iter().enumerate() {
                    // Extra launches into open water between the bank junctions.
                    let launch =
                        layout == Water && matches!((stage, lane.min(to)), (3, 0) | (1, 2));
                    if lane != to
                        && (lane.abs_diff(to) != 1
                            || !(launch || links[lane.min(to)].contains(&stage)))
                    {
                        continue;
                    }
                    let a = from[stage.saturating_sub(1)];
                    let b = from[stage];
                    let c = dest[stage + 1];
                    let d = dest[(stage + 2).min(STAGES)];
                    // Extra bends skirt the tall entrance boulders and the last pond inlet.
                    let bend = if layout == Bank && lane == 3 && stage == 6 {
                        Some(V::new(24.92, 14.48))
                    } else if matches!(layout, Bank | Water) && lane == 3 && stage == 7 {
                        Some(V::new(28.5, 14.))
                    } else if stage == 1 && lane + to == 1 && layout == Dell {
                        Some(V::new(5.25, 6.0))
                    } else if stage == 1 && lane + to == 1 && layout == Grove {
                        Some(V::new(7.25, 6.))
                    } else {
                        None
                    };
                    let points = if let Some(mid) = bend {
                        let mut pts = curve(a, b, mid, c);
                        pts.pop();
                        pts.extend(curve(b, mid, c, d));
                        pts
                    } else {
                        curve(a, b, c, d)
                    };
                    // Single file for the short pond crossings.
                    let width = if lane != to
                        || layout == Valley && (2..=5).contains(&stage)
                        || layout == Water
                            && matches!((lane, stage), (0, 2..=4) | (3, 1..=2 | 5..=6))
                    {
                        1.2
                    } else if kind == 1 {
                        2.4
                    } else if points.iter().any(|p| {
                        [V::X, -V::X, V::Y, -V::Y]
                            .iter()
                            .any(|&side| map.blocked(*p + side * 0.4, kind == 2))
                    }) {
                        1.3
                    } else if stage == 3 || stage == 5 {
                        2.8
                    } else {
                        2.1
                    };
                    edges.push(Edge {
                        points,
                        width,
                        kind,
                        lane,
                        to,
                        stage,
                    });
                }
            }
        }
    }
    edges
}

#[cfg(test)]
mod tests {
    use super::*;

    fn network(level: usize) -> (Map, Vec<Edge>) {
        let (mode, region, ..) = LEVELS[level];
        let map = Map::new(level, region, mode);
        let edges = build(&map, level, region, mode);
        (map, edges)
    }

    #[test]
    fn authored_lanes_clear_every_obstacle_layout() {
        for level in [0, 2, 4, 5, 8, 11, 12] {
            let (map, edges) = network(level);
            for e in edges {
                assert!(e.points.len() > 1);
                for pair in e.points.windows(2) {
                    let (a, b) = (pair[0], pair[1]);
                    assert!(a.distance(b) > 0.0001);
                    if e.kind == 1 {
                        continue;
                    }
                    // Check the cells crossed between samples, including thin corner clips.
                    // Sample the centre of every interval between grid boundary crossings.
                    let mut cuts = vec![0., 1.];
                    for (lo, hi) in [(a.x, b.x), (a.y, b.y)] {
                        for cell in
                            (2. * lo.min(hi)).round() as i32..(2. * lo.max(hi)).round() as i32
                        {
                            cuts.push(((cell as f32 + 0.5) * 0.5 - lo) / (hi - lo));
                        }
                    }
                    cuts.sort_by(f32::total_cmp);
                    for p in [a, b]
                        .into_iter()
                        .chain(cuts.windows(2).map(|w| a.lerp(b, (w[0] + w[1]) * 0.5)))
                    {
                        assert!(
                            !map.blocked(p, e.kind == 2),
                            "level {level}, edge {e:?}, blocked at {p}"
                        );
                    }
                }
            }
        }
    }

    #[test]
    fn all_junctions_match_and_every_gate_is_reachable() {
        for level in [0, 2, 4, 5, 8, 11, 12] {
            let (_, edges) = network(level);
            for kind in 0..3 {
                let mut nodes = HOMES;
                let mut reached = [1, 2, 4, 8];
                for stage in 0..STAGES {
                    let mut next = [V::ZERO; 4];
                    let mut origins = [0; 4];
                    let mut main = [false; 4];
                    for e in edges.iter().filter(|e| e.kind == kind && e.stage == stage) {
                        assert_eq!(e.points[0], nodes[e.lane]);
                        assert!(e.lane.abs_diff(e.to) <= 1);
                        if e.lane == e.to {
                            assert!(!main[e.lane]);
                            main[e.lane] = true;
                        }
                        let end = *e.points.last().unwrap();
                        if next[e.to] != V::ZERO {
                            assert_eq!(end, next[e.to]);
                        }
                        next[e.to] = end;
                        origins[e.to] |= reached[e.lane];
                    }
                    assert_eq!(main, [true; 4]);
                    nodes = next;
                    reached = origins;
                }
                assert_eq!(nodes, FOES);
                assert_eq!(reached, [0b1111; 4]);
            }
        }
    }

    #[test]
    fn side_ponds_are_shortcuts_between_shared_land_nodes() {
        let (map, edges) = network(8);
        for (lane, start, end) in [(0, 2, 4), (3, 1, 2), (3, 5, 6)] {
            let path = |kind| {
                edges
                    .iter()
                    .filter(|e| {
                        e.kind == kind
                            && e.lane == lane
                            && e.to == lane
                            && (start..=end).contains(&e.stage)
                    })
                    .flat_map(|e| e.points.iter().copied())
                    .collect::<Vec<_>>()
            };
            let land = path(0);
            let swim = path(2);
            assert_eq!(land.first(), swim.first());
            assert_eq!(land.last(), swim.last());
            assert!(land.iter().all(|&p| !map.water(p)));
            let length = |points: &[V]| points.windows(2).map(|w| w[0].distance(w[1])).sum::<f32>();
            assert!(length(&swim) < length(&land));
            let submerged: Vec<_> = swim.iter().filter(|&&p| map.water(p)).collect();
            let width = submerged.last().unwrap().x - submerged.first().unwrap().x;
            assert!((3.0..8.0).contains(&width));
        }
    }

    #[test]
    fn two_approaches_to_the_queen_and_a_water_shortcut() {
        let (map, edges) = network(12);
        let main = |kind, lane| {
            edges
                .iter()
                .filter(move |e| e.kind == kind && e.lane == lane && e.to == lane)
                .flat_map(|e| e.points.iter().copied())
        };
        let queen = V::new(26., 10.);
        assert!(main(0, 2).any(|p| p.distance(queen) < 0.6));
        assert!(main(0, 3).any(|p| p.distance(queen) < 2.5));
        assert!(main(2, 0).any(|p| map.water(p)));
        assert!(!main(0, 0).any(|p| map.water(p)));
    }
}
