use super::*;
pub const PREVIOUS: [i32; 13] = [-1, 0, 0, 2, 3, 3, 5, 5, 7, 8, 8, 10, 10];
#[derive(Default, Serialize, serde::Deserialize)]
pub struct Profile {
    pub cleared: i32,
    pub medals: i32,
    pub essence: i32,
    pub trial_used: bool,
}
impl Profile {
    pub fn done(&self, i: usize) -> bool {
        self.cleared & (1 << i) != 0
    }
    pub fn open(&self, i: usize) -> bool {
        PREVIOUS[i] < 0 || self.done(PREVIOUS[i] as usize)
    }
    pub fn trial_ready(&self) -> bool {
        self.done(3) && !self.trial_used && self.essence < 1000
    }
    pub fn rescued_bugs(&self) -> i32 {
        LEVELS
            .iter()
            .enumerate()
            .filter(|(i, l)| self.done(*i) && l.0 == "rescue")
            .fold(7, |mask, (_, l)| mask | (1 << l.2))
    }
    pub fn setup(&self, game: &mut Game) {
        if !game.skirmish {
            game.rescued = self.rescued_bugs();
            game.available = 8;
            game.trial = self.trial_ready();
            game.hero = game.trial || self.essence >= 1000;
        }
    }
    pub fn record(&mut self, game: &Game) -> i32 {
        if game.skirmish || game.result != 1 {
            return 0;
        }
        let mut gain = game.defeated;
        self.cleared |= 1 << game.level;
        if game.trial && game.created > 0 {
            self.trial_used = true;
        }
        if game.medal_earned() {
            self.medals |= 1 << game.level;
            gain += 10;
        }
        self.essence += gain;
        gain
    }
}
