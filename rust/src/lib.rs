//! Swarmbound's game simulation. No renderer, display or audio device required.
use glam::Vec2 as V;
use serde::Serialize;
mod navigation;
pub use navigation::Map;
mod behavior;
mod campaign;
mod foraging;
mod lanes;
mod march;
pub use campaign::Profile;
#[cfg(any(feature = "extension", target_arch = "wasm32"))]
mod bridge;

pub const HOMES: [V; 4] = [
    V::new(2.4, 4.6),
    V::new(2.4, 7.2),
    V::new(2.4, 13.1),
    V::new(2.4, 16.5),
];
pub const FOES: [V; 4] = [
    V::new(30., 5.),
    V::new(30., 8.1),
    V::new(30., 12.5),
    V::new(30., 15.5),
];
pub const LIMIT: usize = 20;
pub const SPEED: [f32; 8] = [1.08, 1.32, 0.92, 1.21, 1.44, 0.78, 1.08, 1.28];
pub const DAMAGE: [i32; 8] = [3, 3, 7, 6, 6, 11, 8, 7];
pub const HIVE: [i32; 8] = [0, 0, 10, 5, 10, 20, 0, 10];
pub const WINDUP: [f32; 8] = [0.1, 0.12, 0.22, 0.12, 0.32, 0.29, 0.2, 0.14];
pub const COST: [i32; 8] = [0, 2, 3, 3, 4, 5, 3, 3];
pub const HEALTH: [i32; 8] = [12, 15, 32, 26, 25, 68, 45, 34];
pub const HATCH: [i32; 8] = [10, 14, 13, 9, 12, 16, 10, 11];
// mode, region, objective, initial species count, nectar, enemy interval
pub const LEVELS: [(&str, &str, i32, usize, i32, f32); 13] = [
    ("gather", "dell", 60, 3, 0, 18.),
    ("rescue", "dell", 3, 3, 12, 0.),
    ("attack", "meadow", 30, 4, 6, 9.),
    ("survive", "dell", 300, 4, 9, 6.5),
    ("rescue", "sand", 4, 4, 15, 0.),
    ("attack", "grove", 100, 5, 12, 8.2),
    ("rescue", "grove", 5, 5, 18, 0.),
    ("gather", "meadow", 100, 6, 0, 13.5),
    ("survive", "pond", 360, 6, 12, 8.0),
    ("rescue", "pond", 6, 6, 18, 0.),
    ("attack", "dusk", 100, 7, 12, 6.),
    ("rescue", "sand", 7, 7, 20, 0.),
    ("boss", "sand", 100, 8, 18, 7.3),
];

#[derive(Default, Debug, Clone, Serialize)]
pub struct Unit {
    pub id: u32,
    pub k: usize,
    pub team: i32,
    pub p: V,
    pub hp: f32,
    pub max_hp: f32,
    pub queen: bool,
    pub sentry: bool,
    pub hero: bool,
    pub angle: f32,
    pub cargo: bool,
    pub dest: V,
    pub moving: bool,
    pub step: f32,
    pub flash: f32,
    pub bank: f32,
    pub wind: f32,
    pub strike: u32,
    pub aim: V,
    pub recoil: f32,
    pub charge: f32,
    pub braced: bool,
    pub swimming: bool,
    pub lane: i32,
    #[serde(skip)]
    pub(crate) cursor: Option<march::LaneCursor>,
    #[serde(skip)]
    pub anchor: V,
    #[serde(skip)]
    pub wait: f32,
    #[serde(skip)]
    pub path: Vec<V>,
    #[serde(skip)]
    pub velocity: f32,
    #[serde(skip)]
    pub raid: i32,
    #[serde(skip)]
    pub route_end: V,
}
#[derive(Debug, Clone, Copy, Serialize)]
pub struct Drop {
    pub p: V,
    pub owner: i32,
}
#[derive(Serialize)]
pub struct Game {
    pub units: Vec<Unit>,
    pub drops: Vec<Drop>,
    pub level: usize,
    pub mode: &'static str,
    pub region: &'static str,
    pub skirmish: bool,
    pub available: usize,
    pub rescued: i32,
    pub nectar: i32,
    pub dew: i32,
    pub hp: i32,
    pub enemy_hp: i32,
    pub cooldown: [f64; 8],
    pub elapsed: f64,
    pub result: i32,
    pub captive: V,
    pub order_time: f32,
    pub rally: V,
    pub rally_lanes: [usize; 3],
    pub rally_edges: Vec<usize>,
    #[serde(skip)]
    pub lanes: Vec<lanes::Edge>,
    #[serde(skip)]
    rally_until: f64,
    pub queen_alive: bool,
    pub defeated: i32,
    pub brought: i32,
    pub created: i32,
    pub spent: i32,
    pub lost: i32,
    pub pristine: bool,
    pub hero: bool,
    pub trial: bool,
    pub pressure: usize,
    pub breach_times: [Vec<f64>; 4],
    pub rescue_limit: i32,
    pub exit_index: i32,
    pub effects: Vec<(V, String, String)>,
    #[serde(skip)]
    pub map: Map,
    #[serde(skip)]
    pub rescue_started: bool,
    #[serde(skip)]
    pub wave: usize,
    #[serde(skip)]
    pub countdown: f32,
    #[serde(skip)]
    spawn_id: u32,
    #[serde(skip)]
    difficulty: f32,
    #[serde(skip)]
    next_drop: f32,
    #[serde(skip)]
    rng: u64,
    #[serde(skip)]
    chatter_at: f64,
}
fn nearest(p: V, pts: &[V]) -> V {
    *pts.iter()
        .min_by(|a, b| p.distance_squared(**a).total_cmp(&p.distance_squared(**b)))
        .unwrap()
}
impl Game {
    pub fn new(level: usize, skirmish: bool, strength: f32) -> Self {
        let (story_mode, biome, goal, count, stock, _) = LEVELS[level];
        let mode = if skirmish { "attack" } else { story_mode };
        let region = if skirmish && level == 3 {
            "sand"
        } else {
            biome
        };
        let map = Map::new(level, region, mode);
        let mut g = Game {
            lanes: lanes::build(&map, level, region, mode),
            rally_lanes: [0; 3],
            rally_edges: Vec::new(),
            rally_until: 0.,
            map,
            level,
            mode,
            region,
            skirmish,
            units: Vec::with_capacity(44),
            drops: vec![],
            effects: vec![],
            available: if skirmish { 8 } else { count },
            rescued: 255,
            nectar: if skirmish { 12 } else { stock },
            dew: 0,
            hp: 100,
            enemy_hp: if !skirmish && mode == "attack" {
                goal
            } else {
                100
            },
            cooldown: [0.; 8],
            elapsed: 0.,
            result: 0,
            captive: V::new(24., 10.),
            order_time: 0.,
            rally: V::ZERO,
            queen_alive: mode == "boss",
            defeated: 0,
            brought: 0,
            created: 0,
            spent: 0,
            lost: 0,
            pristine: true,
            hero: false,
            trial: false,
            pressure: 0,
            breach_times: Default::default(),
            rescue_limit: if level == 11 { 480 } else { 600 },
            exit_index: -1,
            rescue_started: false,
            wave: 0,
            countdown: if !skirmish && level == 0 { 32. } else { 8. },
            spawn_id: 0,
            difficulty: if skirmish {
                strength
            } else if mode == "rescue" {
                1.
            } else {
                1. + 0.012 * level as f32
            },
            next_drop: 3.,
            rng: 0,
            chatter_at: 0.,
        };
        g.random();
        g.rng = g.rng.wrapping_add(7300 + level as u64);
        g.random();
        for i in 0..g.map.plants.len() {
            g.add_drop(g.map.plants[i]);
        }
        g.spawn(0, 1, g.map.walkable(V::new(10.5, 10.)));
        if mode == "rescue" {
            for (x, y) in [(7., 17.), (10., 16.), (11., 3.)] {
                g.drops.push(Drop {
                    p: g.map.walkable(V::new(x, y)),
                    owner: -1,
                });
            }
            g.captive = match level {
                1 => V::new(23.2, 10.4),
                4 => V::new(25., 5.3),
                6 => V::new(26., 14.2),
                9 => V::new(25., 9.),
                11 => V::new(27.1, 13.4),
                _ => unreachable!(),
            };
            for i in 0..12 + level {
                let mut p = if i < 6 {
                    g.captive + V::from_angle(i as f32 * 2.39) * (1.4 + (i % 4) as f32 * 1.4)
                } else {
                    V::new(g.range(10., 27.), g.range(3., 17.))
                };
                if i == 6 {
                    p = V::new(13., 3.5);
                } else if p.x < 13. && p.y > 12. {
                    p.y = 10.;
                }
                g.spawn(if i % 3 == 0 { 2 } else { 0 }, -1, g.map.walkable(p));
            }
        } else if matches!(mode, "attack" | "boss" | "survive") {
            for i in 0..(if skirmish { 4 } else { 4 + level / 4 }) {
                let j = g.spawn(
                    if i % 3 == 0 { 2 } else { 3 },
                    -1,
                    g.map.walkable(V::new(27.5, 3.6 + i as f32 * 2.2)),
                );
                let u = &mut g.units[j];
                u.sentry = true;
                if !skirmish {
                    u.hp *= 1.3;
                    u.max_hp = u.hp;
                }
            }
            if mode == "boss" {
                let j = g.spawn(5, -1, V::new(26., 10.));
                let u = &mut g.units[j];
                u.queen = true;
                u.hp = 168.;
                u.max_hp = 168.;
            }
        }
        g
    }
    fn random(&mut self) -> u32 {
        // PCG-XSH-RR. Each battle owns its random stream.
        let old = self.rng;
        self.rng = old
            .wrapping_mul(6364136223846793005)
            .wrapping_add(1442695040888963407u64.wrapping_mul(2) | 1);
        (((old ^ (old >> 18)) >> 27) as u32).rotate_right((old >> 59) as u32)
    }
    fn range(&mut self, a: f32, b: f32) -> f32 {
        let n = self.random();
        if n == 0 {
            return a;
        }
        let fraction =
            (self.random() | 0x80000001) as f32 * 2f32.powi(-32 - n.leading_zeros() as i32);
        a + (b - a) * fraction
    }
    fn random_index(&mut self, size: usize) -> usize {
        if size == 1 {
            return 0;
        }
        let bound = size as u32;
        let threshold = bound.wrapping_neg() % bound;
        loop {
            let r = self.random();
            if r >= threshold {
                return (r % bound) as usize;
            }
        }
    }
    fn add_drop(&mut self, p: V) {
        if self.map.water(p) {
            return;
        }
        let offset = V::from_angle(self.range(0., std::f32::consts::TAU)) * self.range(1.25, 2.8);
        self.drops.push(Drop {
            p: self.map.walkable(p + offset),
            owner: -1,
        });
    }
    pub fn spawn(&mut self, k: usize, team: i32, p: V) -> usize {
        self.spawn_id += 1;
        let hp = HEALTH[k] as f32 * if team == 1 { 1. } else { self.difficulty };
        self.units.push(Unit {
            id: self.spawn_id,
            k,
            team,
            hp,
            max_hp: hp,
            p,
            anchor: p,
            dest: p,
            aim: p,
            lane: -1,
            raid: -1,
            angle: if team == 1 { 0. } else { std::f32::consts::PI },
            ..Unit::default()
        });
        let i = self.units.len() - 1;
        let doors = if team == 1 { HOMES } else { FOES };
        if (team < 0 && self.mode != "rescue") || (team > 0 && k >= 2) {
            if let Some(lane) = doors.iter().position(|&d| d == p) {
                self.start_lane(i, lane);
            }
        }
        i
    }
    pub fn population(&self, team: i32) -> usize {
        self.units
            .iter()
            .filter(|u| u.team == team && u.hp > 0.)
            .count()
    }
    fn emit(&mut self, p: V, kind: &str, words: &str) {
        self.effects.push((p, kind.to_owned(), words.to_owned()));
    }
    fn say(&mut self, p: V, line: &str) {
        if self.elapsed >= self.chatter_at {
            self.chatter_at = self.elapsed + 6.5;
            self.emit(p, "speech", line);
        }
    }
    pub fn nearest_drop(&self, p: V) -> Option<usize> {
        self.drops
            .iter()
            .enumerate()
            .filter(|(_, d)| d.owner < 0)
            .min_by(|(_, a), (_, b)| p.distance_squared(a.p).total_cmp(&p.distance_squared(b.p)))
            .map(|(i, _)| i)
    }
    pub fn unlocked(&self, k: usize) -> bool {
        k < self.available && k < 8 && (k < 3 || self.rescued & (1 << k) != 0)
    }
    pub fn hatch_error(&self, k: usize) -> String {
        if self.result != 0 || !self.unlocked(k) {
            return "Rescue this bug first".into();
        }
        if self.cooldown[k] > 0. {
            return format!("Hatching in {}s", self.cooldown[k].ceil() as i32);
        }
        if self.population(1) >= LIMIT {
            return "Hive full".into();
        }
        if self.nectar < COST[k] {
            return format!("Need {} more nectar", COST[k] - self.nectar);
        }
        if k == 1 && self.map.plants.is_empty() {
            return "No flowers here".into();
        }
        String::new()
    }
    pub fn hatch(&mut self, k: usize) -> Result<(), String> {
        let err = self.hatch_error(k);
        if !err.is_empty() {
            return Err(err);
        }
        self.nectar -= COST[k];
        self.spent += COST[k];
        self.created += 1;
        self.cooldown[k] = if !self.skirmish
            && self.level >= 5
            && self.mode != "rescue"
            && k == 2
            && self.nectar >= 6
        {
            4.
        } else {
            HATCH[k] as f64
        };
        let lane = if (0..4).contains(&self.exit_index) {
            self.exit_index as usize
        } else if k >= 2 && (matches!(self.mode, "survive" | "gather") || k == 6) {
            // Rank by standing defence then the incoming wave. Manual orders
            // always keep their chosen opening.
            let mut cover = [0i32; 4];
            for u in &self.units {
                if u.lane >= 0 && u.cursor.is_some() {
                    cover[u.lane as usize] += if u.team < 0 { -8 } else { u.hp.ceil() as i32 };
                }
            }
            (0..4).min_by_key(|&i| cover[i]).unwrap()
        } else {
            self.spawn_id as usize % 4
        };
        let p = HOMES[lane];
        let j = self.spawn(k, 1, p);
        self.units[j].lane = lane as i32;
        if self.mode == "rescue" && k == 0 && matches!(lane, 0 | 3) {
            if let Some(i) = self.nearest_drop(p) {
                self.drops[i].owner = self.units[j].id as i32;
            }
        }
        if self.hero && self.created == 1 {
            let u = &mut self.units[j];
            u.hero = true;
            u.max_hp *= 2.;
            u.hp = u.max_hp;
        }
        if k >= 2 {
            self.say(
                p,
                ["Forward!", "For the hive!", "Charge!"][self.created as usize % 3],
            );
        }
        self.emit(p, "born", "");
        Ok(())
    }
    pub fn pulse(&mut self) -> bool {
        if self.dew < 5 || self.result != 0 {
            return false;
        }
        self.dew -= 5;
        self.hp = (self.hp + 8).min(100);
        for u in &mut self.units {
            if u.team == 1 {
                u.hp = (u.hp + 20.).min(u.max_hp);
                self.effects.push((u.p, "dew".into(), String::new()));
            }
        }
        true
    }
    pub fn direct(&mut self, p: V) {
        self.order_time = 6.;
        self.select_lanes(p);
        self.rally_until = self.elapsed + 6.;
        self.emit(self.rally, "born", "Rally!");
    }
    pub fn medal_earned(&self) -> bool {
        match self.mode {
            "rescue" => self.brought > 0,
            "attack" | "boss" => self.pressure >= 3,
            _ => self.pristine,
        }
    }
    pub fn worker_route(&self, lane: usize) -> Vec<V> {
        let start = HOMES[lane];
        let dest = if lane == 0 || lane == 3 {
            self.nearest_drop(start)
                .map(|i| self.drops[i].p)
                .unwrap_or(self.captive)
        } else {
            self.captive
        };
        self.branch(start, dest, 0, lane as i32)
    }
    fn send_wave(&mut self) {
        let period = if self.skirmish {
            6.8
        } else {
            LEVELS[self.level].5 * if self.level >= 3 { 1.34 } else { 1. }
        };
        self.countdown = period / (self.difficulty * (1. + self.elapsed as f32 / 680.).min(1.21));
        self.wave += 1;
        let w = self.wave;
        let mut k = [0, 0, 2, 0, 3, 2, 0, 4, 2, 5][(w - 1) % 10];
        if self.level < 4 && !self.skirmish {
            k = if w.is_multiple_of(5) {
                2
            } else if self.level == 3 && w.is_multiple_of(2) {
                3
            } else {
                0
            };
        }
        let mut lane = (w * 3) % 4;
        let siege = matches!(self.mode, "survive" | "boss");
        if siege && w.is_multiple_of(5) {
            let mut coverage = [0; 4];
            for u in &self.units {
                if u.team == 1 && u.k >= 2 {
                    let home = nearest(u.p, &HOMES);
                    coverage[HOMES.iter().position(|p| *p == home).unwrap()] += 1;
                }
            }
            lane = (0..4).min_by_key(|&i| coverage[i]).unwrap();
        }
        let i = self.spawn(k, -1, FOES[lane]);
        self.units[i].raid = lane as i32;
        if (siege || self.skirmish || self.level >= 5)
            && w.is_multiple_of(5)
            && self.population(-1) < LIMIT
        {
            self.spawn(3, -1, FOES[w % 4]);
        }
    }
    pub fn tick(&mut self, dt: f32) {
        if self.result != 0 {
            return;
        }
        self.elapsed += dt as f64;
        if self.mode == "rescue" && (self.created > 0 || self.order_time > 0.) {
            self.rescue_started = true;
        }

        for c in &mut self.cooldown {
            *c = (*c - dt as f64).max(0.);
        }
        self.next_drop -= dt;
        if self.next_drop <= 0. && !self.map.plants.is_empty() {
            self.next_drop = if self.level == 0 && !self.skirmish {
                7.3
            } else {
                4.7
            };
            if self.drops.len() < self.map.plants.len() * 3 {
                let i = self.random_index(self.map.plants.len());
                self.add_drop(self.map.plants[i]);
            }
        }
        if self.mode != "rescue" {
            self.countdown -= dt;
            if self.countdown <= 0. && self.population(-1) < LIMIT {
                self.send_wave();
            }
        }
        for lane in &mut self.breach_times {
            lane.retain(|t| self.elapsed - *t <= 8.);
        }
        for i in 0..self.units.len() {
            if self.units[i].hp > 0. {
                self.brain(i, dt);
            }
        }
        self.units.retain(|u| u.hp > 0.);
        if self.order_time > 0. {
            self.order_time = (self.rally_until - self.elapsed).max(0.) as f32;
            if self.order_time <= 0.00001 {
                self.order_time = 0.;
                self.rally_edges.clear();
            }
        }
        let goal = LEVELS[self.level].2;
        if self.hp <= 0 || self.mode == "rescue" && self.elapsed >= self.rescue_limit as f64 {
            self.result = -1;
        } else if match self.mode {
            "gather" => self.nectar >= goal,
            "survive" => self.elapsed >= goal as f64,
            "rescue" => self
                .units
                .iter()
                .any(|u| u.team == 1 && u.p.distance(self.captive) < 0.96),
            _ => self.enemy_hp <= 0 && !self.queen_alive,
        } {
            self.result = 1;
        }
    }
}
