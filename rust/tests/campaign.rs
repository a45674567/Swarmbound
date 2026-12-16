//! Replay both Godot campaign strategies through the public simulation API.
use swarmbound::{Game, Profile, LEVELS};

fn orders(g: &mut Game, rescues: bool) {
    let gather = g.mode == "gather";
    g.pulse();
    if !rescues {
        if g.population(1) < if gather { 13 } else { 8 } {
            let _ = g.hatch(0);
        }
        if g.units.iter().filter(|u| u.k == 1).count() < 5 {
            let _ = g.hatch(1);
        }
        if !gather
            || (g.population(-1) > 0
                && g.units.iter().filter(|u| u.team == 1 && u.k == 2).count() < 6)
        {
            g.exit_index = if matches!(g.mode, "survive" | "gather") {
                -1
            } else {
                3
            };
            let _ = g.hatch(2);
        }
        return;
    }
    if g.population(1) < 6 || g.mode == "rescue" || (gather && g.population(1) < 13) {
        let _ = g.hatch(0);
    }
    if gather {
        if g.elapsed < if g.level == 0 { 43. } else { 100. } {
            let _ = g.hatch(1);
        }
        if g.level > 0 && g.population(-1) >= 2 {
            let _ = g.hatch(5);
        }
        if g.population(-1) > 0 {
            let _ = g.hatch(2);
        }
    } else {
        if g.elapsed < 100. || (g.elapsed > 125. && g.population(1) < 13) {
            let _ = g.hatch(1);
        }
        for k in [5, 2, 4, 3] {
            let _ = g.hatch(k);
        }
    }
}

fn replay(route: impl Iterator<Item = usize>, rescues: bool) {
    let mut profile = Profile::default();
    let mut unlocked = 7;
    assert!(profile.open(0));
    assert!((1..LEVELS.len()).all(|i| !profile.open(i)));
    for i in route {
        assert!(profile.open(i) && !profile.done(i), "mission {}", i + 1);
        let mut g = Game::new(i, false, 1.);
        profile.setup(&mut g);
        assert_eq!(g.rescued, unlocked);
        assert_eq!(
            g.trial,
            profile.done(3) && !profile.trial_used && profile.essence < 1000
        );
        for frame in 0..30 * 540 {
            if frame % 30 == 0 {
                orders(&mut g, rescues);
            }
            g.tick(1. / 30.);
            g.effects.clear();
            if g.result != 0 {
                break;
            }
        }
        println!(
            "{} {} at {:.0}s, hive {}, enemy {}, nectar {}, kills {}",
            i + 1,
            g.mode,
            g.elapsed,
            g.hp,
            g.enemy_hp,
            g.nectar,
            g.defeated
        );
        assert_eq!(g.result, 1, "mission {}", i + 1);
        let before = profile.essence;
        let gain = profile.record(&g);
        assert_eq!(gain, g.defeated + if g.medal_earned() { 10 } else { 0 });
        assert_eq!(profile.essence, before + gain);
        assert!(profile.done(i));
        assert_eq!(profile.medals & (1 << i) != 0, g.medal_earned());
        if g.mode == "rescue" {
            unlocked |= 1 << LEVELS[i].2;
        }
        assert_eq!(profile.rescued_bugs(), unlocked);
    }
    assert!(profile.done(12) && profile.trial_used);
    assert_eq!(profile.rescued_bugs(), if rescues { 255 } else { 7 });
    assert_eq!(profile.cleared.count_ones(), if rescues { 13 } else { 8 });
}

#[test]
fn all_missions() {
    replay(0..LEVELS.len(), true);
}

#[test]
fn main_path_without_rescues() {
    replay([0, 2, 3, 5, 7, 8, 10, 12].into_iter(), false);
}
