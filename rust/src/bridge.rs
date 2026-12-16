//! One simulation per Godot RefCounted or per WebAssembly instance. Both
//! adapters expose the same small command set (see godot/colony.gd).
use super::*;
use serde_json::json;

#[derive(Default)]
struct Session(Option<Game>);

impl Session {
    fn dispatch(&mut self, op: i32, a: f64, b: f64, c: f64) -> String {
        if op == 0 {
            let g = self.0.insert(Game::new(a as usize, b != 0., c as f32));
            return json!({"game":g,"lanes":g.lanes,"plants":g.map.plants,"stones":g.map.stones,"ponds":g.map.ponds})
                .to_string();
        }
        let g = self
            .0
            .as_mut()
            .expect("start a battle before issuing commands");
        match op {
            1 => g.tick(a as f32),
            2 => {
                g.exit_index = b as i32;
                if let Err(msg) = g.hatch(a as usize) { return msg; }
            }
            3 => g.direct(V::new(a as f32,b as f32)),
            4 => if !g.pulse() {return String::new()},
            5 => return serde_json::to_string(&g.worker_route(a as usize)).unwrap(),
            6 => return g.hatch_error(a as usize),
            7 => Profile {cleared:a as i32, essence:b as i32, trial_used:c != 0., ..Default::default()}.setup(g),
            8 => {
                g.units[0].cargo = true;
                for k in 1..8 {
                    if (a as i32) & (1 << k) != 0 {
                        g.spawn(k,1,V::new(10.8+(k%3) as f32*0.91,9.5+(k/3) as f32*0.84));
                    }
                }
            }
            9 => return g.map.blocked(V::new(a as f32,b as f32),c != 0.).to_string(),
            10 => return json!({"levels":LEVELS,"homes":HOMES,"foes":FOES,"limit":LIMIT,"cost":COST,"hatch":HATCH,"health":HEALTH,"speed":SPEED,"damage":DAMAGE,"hive":HIVE,"windup":WINDUP,"previous":campaign::PREVIOUS}).to_string(),
            _ => return String::new(),
        }
        let view = serde_json::to_string(g).unwrap();
        g.effects.clear();
        view
    }
}

#[cfg(all(feature = "extension", not(target_arch = "wasm32")))]
mod native {
    use super::Session;
    use godot::prelude::*;

    struct EngineExt;
    #[gdextension]
    unsafe impl ExtensionLibrary for EngineExt {}

    #[derive(GodotClass)]
    #[class(base=RefCounted, init)]
    struct SwarmCore {
        #[base]
        base: Base<RefCounted>,
        session: Session,
    }

    #[godot_api]
    impl SwarmCore {
        #[func]
        fn dispatch(&mut self, op: i32, a: f64, b: f64, c: f64) -> GString {
            GString::from(self.session.dispatch(op, a, b, c).as_str())
        }
    }
}

#[cfg(target_arch = "wasm32")]
mod web {
    use super::Session;
    use std::cell::RefCell;

    thread_local! {
        static RUNTIME: RefCell<(Session,String)> = RefCell::new(Default::default());
    }

    // The host copies the UTF-8 result before making the next call.
    #[no_mangle]
    pub extern "C" fn dispatch(op: i32, a: f64, b: f64, c: f64) -> *const u8 {
        RUNTIME.with_borrow_mut(|(game, result)| {
            *result = game.dispatch(op, a, b, c);
            result.as_ptr()
        })
    }

    #[no_mangle]
    pub extern "C" fn output_len() -> usize {
        RUNTIME.with_borrow(|(_, result)| result.len())
    }
}
