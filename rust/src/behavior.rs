//! Per-tick insect decisions. The tick loop keeps the unit vector in place
//! while these run, then removes casualties after every survivor has acted.
use super::*;

impl Game {
    // A drop's owner is the sole reservation record. Its vector index may
    // change whenever a different worker picks up a drop.
    fn reserved_drop(&self, id: u32) -> Option<usize> {
        self.drops.iter().position(|d| d.owner == id as i32)
    }

    pub fn release(&mut self, id: u32) {
        if let Some(index) = self.reserved_drop(id) {
            self.drops[index].owner = -1;
        }
    }

    pub fn forage(&mut self, i: usize) {
        let u = &self.units[i];
        let (p, k, id) = (u.p, u.k, u.id);
        if u.cargo {
            let home = if HOMES.contains(&u.dest) {
                u.dest
            } else {
                nearest(p, &HOMES)
            };
            self.units[i].dest = home;
            if p.distance(home) < 0.48 {
                self.units[i].cargo = false;
                self.nectar += 3;
                self.brought += 3;
                self.emit(p, "food", "+3");
            }
            return;
        }

        let flowers = self.map.plants.len();
        if k == 1 {
            if flowers == 0 {
                return;
            }
            if !self.map.plants.contains(&u.dest) {
                let flower = self.random_index(flowers);
                self.units[i].dest = self.map.plants[flower];
            }
            if p.distance(self.units[i].dest) >= 0.46 {
                return;
            }
        } else if let Some(index) = self.reserved_drop(id).or_else(|| self.nearest_drop(p)) {
            // A fight can temporarily change dest. Only the reserved drop
            // counts as a pickup, even if the worker is standing on another.
            let drop = &mut self.drops[index];
            drop.owner = id as i32;
            self.units[i].dest = drop.p;
            if p.distance(drop.p) >= 0.46 {
                return;
            }
            self.drops.remove(index);
        } else {
            if flowers > 0 && (u.dest.x < 4.0 || p.distance(u.dest) < 0.6) {
                let flower = self.random_index(flowers);
                self.units[i].dest = self.map.walkable(self.map.plants[flower]);
            }
            return;
        }

        self.units[i].cargo = true;
        self.units[i].dest = nearest(p, &HOMES);
        self.emit(p, "pickup", "");
        self.say(p, if k == 1 { "Smells good!" } else { "Yummy!" });
    }

    fn impact(&mut self, i: usize, reach: f32) {
        let u = &mut self.units[i];
        let target = std::mem::take(&mut u.strike);
        u.recoil = 0.17;
        let (p, ally, k) = (u.p, u.team == 1, u.k);
        let charging = k == 5 && u.charge > 0.0;
        let damage = DAMAGE[k] * if u.hero { 2 } else { 1 };

        // A hit is bound to the original target's ID, never its old slot.
        let Some(rival) = self.units.iter_mut().find(|b| b.id == target) else {
            return;
        };
        if rival.hp <= 0.0 || p.distance(rival.p) > reach + 0.42 {
            return;
        }
        let hit = if rival.braced {
            (damage - 2).max(1)
        } else {
            damage
        };
        rival.hp -= hit as f32;
        rival.flash = 0.14;
        if charging && !rival.queen && !rival.braced && !matches!(rival.k, 1 | 4) {
            let pushed = rival.p + (rival.p - p).normalize_or_zero() * 0.45;
            if rival.cursor.is_some() {
                Self::push_on_lane(&self.lanes, rival, pushed - rival.p);
            } else if !self.map.blocked(pushed, false) {
                rival.p = pushed;
            }
        }
        let (at, killed, queen) = (rival.p, rival.hp <= 0.0, rival.queen);
        self.units[i].charge = 0.0;
        self.emit(at, "hit", "");
        if killed {
            self.release(target);
            if ally {
                self.dew += 1;
                self.defeated += 1;
                self.say(p, "One down!");
                if queen {
                    self.queen_alive = false;
                }
                self.emit(at, "dew", "+1");
            } else {
                self.lost += 1;
                self.emit(at, "lost", "");
            }
        }
    }

    fn enemy_in_range(&self, i: usize, mut radius: f32) -> Option<(usize, f32)> {
        let u = &self.units[i];
        if u.k == 1 || u.cargo {
            return None;
        }
        let mut target = None;
        for (j, b) in self.units.iter().enumerate() {
            if b.team == u.team || b.hp <= 0.0 || (b.k == 1 && u.k != 4) {
                continue;
            }
            let distance = u.p.distance(b.p);
            if distance < radius && (matches!(u.k, 4 | 7) || !self.map.water(b.p)) {
                target = Some((j, distance));
                radius = distance;
            }
        }
        target
    }

    pub(crate) fn raid_hive(&mut self, i: usize) {
        let u = &mut self.units[i];
        let ally = u.team == 1;
        if u.raid < 0 {
            u.raid = if ally && u.lane >= 0 {
                u.lane
            } else {
                ((u.id as usize * 3 + self.wave) % 4) as i32
            };
        }
        let lane = u.raid as usize;
        u.dest = if ally { FOES[lane] } else { HOMES[lane] };
        if u.dest.distance(u.p) >= 0.55 {
            return;
        }

        if ally {
            self.enemy_hp = (self.enemy_hp - HIVE[u.k]).max(0);
            let times = &mut self.breach_times[lane];
            times.push(self.elapsed);
            times.retain(|&t| self.elapsed - t <= 8.0);
            self.pressure = self.pressure.max(times.len());
        } else {
            self.pristine = false;
            self.hp = (self.hp - HIVE[u.k].max(8)).max(0);
        }
        u.hp = 0.0;
        let p = u.p;
        self.emit(p, "breach", "");
    }

    pub fn brain(&mut self, i: usize, dt: f32) {
        let u = &mut self.units[i];
        u.moving = false;
        u.flash = (u.flash - dt).max(0.0);
        u.wait -= dt;
        u.recoil = (u.recoil - dt).max(0.0);
        u.charge = (u.charge - dt).max(0.0);
        let reach = if u.k == 4 {
            3.0
        } else if u.queen {
            0.98
        } else if u.cursor.is_some() {
            // Two columns can meet on opposite shoulders of a wide curve.
            1.02
        } else {
            0.72
        };
        if u.strike != 0 {
            u.wind -= dt;
            if u.wind <= 0.0 {
                self.impact(i, reach);
            }
            return;
        }
        if self.mode == "rescue" && !self.rescue_started {
            return;
        }

        u.braced = false;
        let (p, ally, k, id) = (u.p, u.team == 1, u.k, u.id);
        let guard = !ally && (self.mode == "rescue" || u.queen || u.sentry);
        let u = &self.units[i];
        let worker = ally
            && k < 2
            && (!self.map.plants.is_empty() || u.cargo || self.reserved_drop(id).is_some());
        let on_lane = u.cursor.is_some();
        // Guards may intercept locally. Marchers never replace the route with
        // a target position, even if a rival steps away during a windup.
        let leash = if u.queen { 5. } else { 3.2 };
        let radius = if guard {
            4.15
        } else if k == 5 {
            2.55
        } else {
            reach + 0.001
        };
        if let Some((j, distance)) = self.enemy_in_range(i, radius) {
            let (at, target) = (self.units[j].p, self.units[j].id);
            let u = &mut self.units[i];
            if k == 5
                && u.charge <= 0.0
                && distance > 1.25
                && distance < 2.55
                && u.wait <= 0.0
                && (!on_lane || (at - p).dot(V::from_angle(u.angle)) > 0.)
            {
                u.charge = 1.25;
            }
            if distance <= reach {
                u.angle = (at - p).to_angle();
                u.velocity = 0.0;
                u.braced = k == 6;
                if u.wait <= 0.0 {
                    u.wait = 0.94;
                    u.wind = WINDUP[k];
                    u.strike = target;
                    u.aim = at;
                }
                return;
            }
            if guard && at.distance(u.anchor) < leash {
                u.dest = at;
                self.walk(i, dt);
                return;
            }
        }
        if on_lane {
            self.march(i, dt);
            return;
        }
        if worker {
            self.forage(i);
            self.walk_branch(i, dt);
            return;
        }
        if guard {
            self.units[i].dest = self.units[i].anchor;
        } else if ally && self.mode == "rescue" {
            self.units[i].dest = self.captive;
            self.walk_branch(i, dt);
            return;
        } else {
            self.raid_hive(i);
            if self.units[i].hp <= 0.0 {
                return;
            }
        }
        self.walk(i, dt);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const DT: f32 = 1.0 / 30.0;

    fn arena() -> Game {
        let mut game = Game::new(1, false, 1.0);
        game.units.clear();
        game.rescue_started = true;
        game
    }

    #[test]
    fn interrupted_worker_collects_only_the_reserved_drop() {
        let mut game = Game::new(0, false, 1.0);
        game.forage(0);
        let index = game.reserved_drop(game.units[0].id).unwrap();
        let drop = game.drops[index].p;
        let rival = game.spawn(0, -1, game.units[0].p + V::new(0.3, 0.0));
        game.units[rival].hp = 1.0;
        game.tick(DT);
        assert_eq!(game.units[rival].hp, 1.0);
        assert_eq!(game.units[0].strike, game.units[rival].id);
        for _ in 0..330 {
            game.tick(DT);
            if game.units[0].cargo {
                break;
            }
        }
        assert!(game.units[0].cargo);
        assert!(game.units[0].p.distance(drop) < 0.51);
        assert_eq!((game.dew, game.defeated, game.brought), (1, 1, 0));
        for _ in 0..570 {
            game.tick(DT);
            if game.brought > 0 {
                break;
            }
        }
        assert_eq!((game.brought, game.nectar), (3, 3));
    }

    #[test]
    fn death_releases_only_the_fallen_workers_drop() {
        let mut game = arena();
        let a = game.spawn(0, 1, HOMES[3]);
        let b = game.spawn(0, 1, HOMES[3]);
        game.forage(a);
        game.forage(b);
        let aid = game.units[a].id;
        let bid = game.units[b].id;
        let first = game.reserved_drop(aid).unwrap();
        let second = game.reserved_drop(bid).unwrap();
        assert_ne!(first, second);
        let attacker = game.spawn(2, -1, HOMES[3]);
        game.units[a].hp = 1.0;
        game.units[attacker].strike = aid;
        game.impact(attacker, 0.72);
        assert_eq!(game.lost, 1);
        assert_eq!(game.drops[first].owner, -1);
        assert_eq!(game.reserved_drop(bid), Some(second));
    }

    #[test]
    fn braced_ladybird_and_beetle_exchange_one_hit_each() {
        let mut game = arena();
        let guard = game.spawn(6, 1, V::new(11.0, 10.0));
        let foe = game.spawn(2, -1, V::new(11.55, 10.0));
        for _ in 0..15 {
            game.tick(DT);
        }
        let g = &game.units[guard];
        let f = &game.units[foe];
        assert!(g.braced);
        assert_eq!(g.hp, g.max_hp - 5.0);
        assert_eq!(f.hp, f.max_hp - 8.0);
    }

    #[test]
    fn ranged_hit_cannot_transfer_to_a_replacement() {
        let mut game = arena();
        let wasp = game.spawn(4, 1, V::new(5.0, 10.0));
        let at = V::new(7.0, 10.0);
        let old = game.spawn(0, -1, at);
        game.tick(DT);
        assert_eq!(game.units[wasp].strike, game.units[old].id);
        assert_eq!(game.units[old].hp, game.units[old].max_hp);
        game.units.remove(old);
        let new = game.spawn(0, -1, at);
        for _ in 0..15 {
            game.tick(DT);
        }
        assert_eq!(game.units[new].hp, game.units[new].max_hp);
        assert_eq!(game.units[wasp].strike, 0);
    }

    #[test]
    fn charged_hero_rhino_pushes_ground_targets() {
        let mut game = arena();
        let at = V::new(5.0, 10.0);
        let rhino = game.spawn(5, 1, at);
        let foe = game.spawn(2, -1, at + V::X * 1.6);
        game.units[rhino].hero = true;
        game.brain(rhino, DT);
        assert!(game.units[rhino].charge > 0.0);
        let adjacent = game.units[rhino].p + V::X * 0.6;
        game.units[foe].p = adjacent;
        for _ in 0..11 {
            game.brain(rhino, DT);
        }
        let target = &game.units[foe];
        assert!((target.p.x - adjacent.x - 0.45).abs() < 1e-4);
        assert_eq!(target.hp, target.max_hp - 22.0);
        assert_eq!(game.units[rhino].charge, 0.0);
    }

    #[test]
    fn guard_holds_its_anchor_until_rescue_starts() {
        let mut game = arena();
        game.rescue_started = false;
        let anchor = V::new(5.0, 10.0);
        let guard = game.spawn(2, -1, anchor);
        let scout = game.spawn(0, 1, anchor + V::X);
        game.brain(guard, DT);
        assert_eq!(game.units[guard].p, anchor);
        assert_eq!(game.units[guard].dest, anchor);
        game.rescue_started = true;
        game.brain(guard, DT);
        assert_eq!(game.units[guard].dest, game.units[scout].p);
        game.units[scout].p = anchor + V::X * 8.0;
        game.brain(guard, DT);
        assert_eq!(game.units[guard].dest, anchor);
    }

    #[test]
    fn breaches_count_per_lane_and_keep_medal_after_expiry() {
        let mut game = Game::new(5, false, 1.0);
        game.units.clear();
        game.countdown = 60.0;
        for lane in [0, 0, 1, 0] {
            let attacker = game.spawn(2, 1, FOES[lane]);
            game.units[attacker].lane = lane as i32;
            game.tick(DT);
            assert_eq!(game.pressure >= 3, game.enemy_hp == 60);
        }
        for _ in 0..245 {
            game.tick(DT);
        }
        assert!(game.breach_times[0].is_empty());
        assert_eq!(game.pressure, 3);
    }

    #[test]
    fn only_swimmers_and_wasps_target_units_over_water() {
        let mut game = Game::new(8, false, 1.0);
        game.units.clear();
        let lake = V::new(16.0, 2.5);
        assert!(game.map.water(lake));
        let foe = game.spawn(7, -1, lake);
        for k in 0..8 {
            let index = game.spawn(k, 1, lake + V::X * 0.6);
            let target = game.enemy_in_range(index, 1.0).map(|(j, _)| j);
            assert_eq!(target, matches!(k, 4 | 7).then_some(foe));
            game.units[foe].k = 1;
            let bee = game.enemy_in_range(index, 1.0).map(|(j, _)| j);
            assert_eq!(bee, (k == 4).then_some(foe));
            game.units[foe].k = 7;
        }
    }

    #[test]
    fn carrying_bee_ignores_rally_and_deposits_once() {
        let mut game = Game::new(0, false, 1.0);
        let at = game.map.plants[0];
        let bee = game.spawn(1, 1, at);
        let stock = game.drops.len();
        game.direct(V::new(16.0, 10.0));
        game.brain(bee, DT);
        assert!(game.units[bee].cargo);
        assert_eq!(game.drops.len(), stock);
        assert_eq!(game.units[bee].dest, nearest(at, &HOMES));
        game.units[bee].p = game.units[bee].dest;
        game.brain(bee, DT);
        game.brain(bee, DT);
        assert!(!game.units[bee].cargo);
        assert_eq!((game.brought, game.nectar), (3, 3));
        assert!(game.map.plants.contains(&game.units[bee].dest));
    }

    #[test]
    fn inner_and_outer_rescue_routes_work_on_both_maps() {
        for level in [1, 11] {
            for detour in [false, true] {
                let mut game = Game::new(level, false, 1.0);
                for _ in 0..180 {
                    game.tick(DT);
                }
                assert_eq!(game.units[0].hp, game.units[0].max_hp);
                game.exit_index = if detour { 3 } else { 2 };
                game.hatch(0).unwrap();
                let worker = game.units.last().unwrap();
                assert_eq!(game.reserved_drop(worker.id).is_some(), detour);
                game.exit_index = 2;
                for frame in 0..30 * 240 {
                    if frame % 30 == 0 {
                        for k in [0, 5, 2, 3, 4] {
                            let _ = game.hatch(k);
                        }
                        game.pulse();
                    }
                    game.tick(DT);
                    if game.result != 0 {
                        break;
                    }
                }
                assert_eq!(game.result, 1, "level={level} detour={detour}");
                assert_eq!(game.brought, if detour { 3 } else { 0 });
                assert_eq!(game.medal_earned(), detour);
            }
        }
    }

    #[test]
    fn full_armies_make_contact() {
        let mut game = Game::new(2, true, 1.0);
        game.units.clear();
        for (team, starts) in [(-1, FOES), (1, HOMES)] {
            for lane in 0..LIMIT {
                game.spawn(2, team, starts[lane % 4]);
            }
        }
        for _ in 0..30 * 40 {
            game.tick(DT);
        }
        assert!(game.lost + game.defeated > 0);
    }
}
