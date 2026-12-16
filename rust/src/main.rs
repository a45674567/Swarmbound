//! Turn-based controls over the same 30 Hz simulation as the graphical game.
use glam::Vec2;
use std::io::{self, Write};
use swarmbound::{Game, Profile, COST, FOES, HOMES, LEVELS, LIMIT};

const BUGS: [&str; 8] = [
    "Ant",
    "Bee",
    "Little Beetle",
    "Militant",
    "Wild Bee",
    "Rhino",
    "Ladybird",
    "Water Beetle",
];
const HELP: &str = "\
SWARMBOUND   |   Terminal campaign
Time pauses until you press Enter (5s) or type wait SECONDS (1-600).
1-8 [EXIT]   Hatch a bug. Try 1 2 for an ant at exit 2. Exits run 1-4 north to south.
rally X Y    Aim at a lane for 6s. Fighters turn at the next junction.
heal         Spend 5 dew to heal your hive and swarm.
missions     List campaign progress for this session.
story N      Start an open mission. Rescue missions unlock new bugs.
skirmish N   Fight on map N with all bugs. No campaign rewards.
restart      Retry the current battle.
map          Show the field. H home, E enemy hive, # rock, ~ water, * flower,
             - ground lane, : crossing, o junction,
             + nectar, ? captive, ! rally, 1-8 your bugs, x enemy, Q Queen.
help         Show commands. Type quit to leave.";

fn start(p: &Profile, i: usize, free: bool) -> Game {
    let mut g = Game::new(i, free, 1.);
    p.setup(&mut g);
    let goal = LEVELS[i].2;
    print!("Map {} | {} | ", i + 1, g.region);
    match g.mode {
        "gather" => println!("Store {goal} nectar. Ants collect drops, bees visit flowers."),
        "survive" => println!("Protect the hive for {goal} seconds."),
        "rescue" => println!(
            "Reach the {} within {}s. Send ants from exits 2 or 3.",
            BUGS[goal as usize], g.rescue_limit
        ),
        "boss" => println!("Defeat the Queen and destroy the enemy hive."),
        _ => println!("Send raiders through the enemy hive openings."),
    }
    g
}

fn field(g: &Game) {
    let mut grid = [[' '; 33]; 21];
    for (y, row) in grid.iter_mut().enumerate() {
        for (x, cell) in row.iter_mut().enumerate() {
            let p = Vec2::new(x as f32, y as f32);
            *cell = if g.map.water(p) {
                '~'
            } else if g.map.blocked(p, false) {
                '#'
            } else {
                '.'
            };
        }
    }
    let mut mark =
        |p: Vec2, c| grid[(p.y.round() as usize).min(20)][(p.x.round() as usize).min(32)] = c;
    for edge in g.lanes.iter().filter(|e| e.kind == 0) {
        for &p in &edge.points {
            mark(p, if edge.to == edge.lane { '-' } else { ':' });
        }
    }
    for edge in g.lanes.iter().filter(|e| e.kind == 0 && e.lane != e.to) {
        mark(edge.points[0], 'o');
    }
    for &p in &g.map.plants {
        mark(p, '*');
    }
    for d in &g.drops {
        mark(d.p, '+');
    }
    for p in HOMES {
        mark(p, 'H');
    }
    if g.mode == "rescue" {
        mark(g.captive, '?');
    } else {
        for p in FOES {
            mark(p, 'E');
        }
    }
    for u in &g.units {
        mark(
            u.p,
            if u.queen {
                'Q'
            } else if u.team < 0 {
                'x'
            } else {
                (b'1' + u.k as u8) as char
            },
        );
    }
    if g.order_time > 0. {
        mark(g.rally, '!');
    }
    println!("   0    5    10   15   20   25   30");
    for (y, row) in grid.iter().enumerate() {
        println!("{y:2} {}", row.iter().collect::<String>());
    }
}

fn status(g: &Game) {
    println!(
        "{:>3.0}s | nectar {} | dew {} | hive {}% | enemies {} | enemy hive {}% | swarm {}/{}",
        g.elapsed,
        g.nectar,
        g.dew,
        g.hp,
        g.population(-1),
        g.enemy_hp,
        g.population(1),
        LIMIT
    );
    if g.order_time > 0. {
        println!(
            "Rally {:.1}s | ground {} | air {} | swimmers {}",
            g.order_time,
            g.rally_lanes[0] + 1,
            g.rally_lanes[1] + 1,
            g.rally_lanes[2] + 1
        );
    }
    if g.result == 0 {
        for (i, bug) in BUGS.iter().enumerate().filter(|(i, _)| g.unlocked(*i)) {
            print!("  {} {bug} ({})", i + 1, COST[i]);
            if g.cooldown[i] > 0. {
                print!(" {:.0}s", g.cooldown[i].ceil());
            }
        }
        println!();
    }
}

fn number(s: &str, max: usize) -> Result<usize, String> {
    s.parse()
        .ok()
        .filter(|x| (1..=max).contains(x))
        .ok_or_else(|| format!("Expected 1-{max}. Type help for commands."))
}

fn command(args: &[&str], g: &mut Game, p: &mut Profile) -> Result<(), String> {
    match args {
        ["help"] => println!("{HELP}"),
        ["map"] => field(g),
        ["missions"] => {
            println!("{} medals, {} essence", p.medals.count_ones(), p.essence);
            for (i, (mode, region, ..)) in LEVELS.iter().enumerate() {
                let state = if p.done(i) {
                    "won"
                } else if p.open(i) {
                    "open"
                } else {
                    "locked"
                };
                println!("{:2} {mode:8} {region:7} {state}", i + 1);
            }
        }
        [mode @ ("story" | "skirmish"), n] => {
            let i = number(n, LEVELS.len())? - 1;
            if *mode == "story" && !p.open(i) {
                return Err("Mission locked. Type missions.".into());
            }
            *g = start(p, i, *mode == "skirmish");
        }
        ["restart"] => *g = start(p, g.level, g.skirmish),
        _ if g.result != 0 => return Err("Battle over. Type missions, restart or quit.".into()),
        [] | ["wait", _] => {
            let seconds = number(args.get(1).unwrap_or(&"5"), 600)?;
            for _ in 0..30 * seconds {
                g.tick(1. / 30.);
                g.effects.clear();
                if g.result != 0 {
                    break;
                }
            }
            if g.result == 1 {
                let gain = p.record(g);
                println!("Victory! +{gain} essence. Type missions to choose your next battle.");
            } else if g.result < 0 {
                println!("Defeat. Type restart to try again.");
            }
        }
        ["heal"] => {
            if !g.pulse() {
                return Err("Need 5 dew.".into());
            }
        }
        ["rally", x, y] => {
            let coord = |s: &str, max| {
                s.parse::<f32>()
                    .ok()
                    .filter(|v| (0.0..=max).contains(v))
                    .ok_or_else(|| format!("Coordinate must be 0-{max}."))
            };
            g.direct(Vec2::new(coord(x, 32.)?, coord(y, 20.)?));
        }
        [k] | [k, _] => {
            let bug = number(k, 8)? - 1;
            g.exit_index = if args.len() == 2 {
                number(args[1], 4)? as i32 - 1
            } else {
                -1
            };
            g.hatch(bug)?;
        }
        _ => return Err("Unknown order. Type help.".into()),
    }
    Ok(())
}

fn main() -> io::Result<()> {
    println!("{HELP}");
    if std::env::args().any(|s| s == "--help" || s == "-h") {
        return Ok(());
    }
    let mut profile = Profile::default();
    let mut game = start(&profile, 0, false);
    loop {
        status(&game);
        print!("> ");
        io::stdout().flush()?;
        let mut line = String::new();
        if io::stdin().read_line(&mut line)? == 0 || line.trim() == "quit" {
            break;
        }
        if let Err(message) = command(
            &line.split_whitespace().collect::<Vec<_>>(),
            &mut game,
            &mut profile,
        ) {
            println!("{message}");
        }
    }
    Ok(())
}
