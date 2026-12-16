# Swarmbound in Rust

Run these commands from the repository root with stable Rust and Python 3. The release was built with Rust 1.100.1 and Godot 4.7.2.

## Terminal campaign

```sh
cargo run --release --locked --manifest-path rust/Cargo.toml
```

Type `1 2` to send a worker out of the second entrance. Use `wait 10` to play ten seconds, then `map` to check the field. Time stops while you type. Press Enter to advance five seconds. Type `help` for the other commands. Progress lasts for this session. This version is independent of Godot and its save files.

## 3D builds

The [Godot project ZIP](https://github.com/a45674567/Swarmbound/releases/tag/v0.9.1) includes ready-to-use backends for every supported platform. For a source checkout, first build the backend for the machine running the editor. Add any export targets you plan to ship. Close Godot before replacing its loaded libraries. For example, on Linux x86-64, to run locally and export for the browser, use

```sh
rustup target add wasm32-unknown-unknown
python3 tools/build_core.py linux web
cd godot
godot --headless --import
godot
```

The helper places the backends in `godot/native/`, which Git ignores. Rerun it after editing Rust. Each native target needs a working linker and SDK for that target in addition to the Rust standard library. Use the matching desktop OS for the simplest setup.

| Helper argument | Requirements |
| --- | --- |
| `linux` | x86_64-unknown-linux-gnu and a C toolchain |
| `windows` | x86_64-pc-windows-msvc with Visual Studio C++ tools. To use MinGW, set `SWARM_WINDOWS_TARGET=x86_64-pc-windows-gnu` and configure Cargo's linker. |
| `macos` | Xcode command line tools, `rustup target add x86_64-apple-darwin aarch64-apple-darwin`. The helper runs lipo to combine both libraries. |
| `web` | `rustup target add wasm32-unknown-unknown`. Godot uses its standard single-threaded Web template. Serve over HTTP and allow JavaScriptBridge evaluation and WebAssembly compilation. |
| `android` | On Linux install NDK r27d, set `ANDROID_NDK_HOME`, then run `rustup target add aarch64-linux-android armv7-linux-androideabi`. The Android preset needs both libraries. |

For Android 32-bit, [the ARMv7 helper](../tools/build-armv7.sh) applies an 8-byte alignment wrapper to the opaque Variant in a temporary copy of godot-ffi 0.5.6. It verifies the crate checksum first and preserves the original ABI assertions. The Cargo registry stays untouched. See [source and license notices](../godot/art/Rust-notices.txt).

## Gameplay and checks

[Game](src/lib.rs) owns each battle, including waves, objectives, cooldowns and nectar. [Behavior](src/behavior.rs) handles targeting, attacks, foraging and rescues. [Lanes](src/lanes.rs) builds the map curves. [March](src/march.rs) advances formations, resolves merges and changes lanes at junctions. [Foraging](src/foraging.rs) joins the graph to supplies and captives using the [navigation grid](src/navigation.rs). [Profile](src/campaign.rs) handles unlocks, hero eligibility and the terminal campaign. Godot keeps the existing ConfigFile save format, menus, models, lighting, audio and inputs.

[The bridge](src/bridge.rs) exposes the same commands through a native GDExtension or a WebAssembly instance. A battle advances at 30 ticks per simulated second. The [Godot adapter](../godot/colony.gd) reads a snapshot of the field and consumes each effect once. Start sends the static lanes and pond dimensions once for terrain generation. Snapshots carry the rally flag position and time left. The simulation keeps track of ground, flight and swimming targets internally. The terminal map also leaves routes hidden.

```sh
cd rust
cargo fmt --check
cargo clippy --locked --release --all-targets --features extension
cargo test --locked --release
```

The tests replay all 13 missions, a separate eight-mission campaign without rescues, combat and pickup scenarios, and 224 navigation samples captured from the Godot implementation. The [Godot checks](../godot/tests/) exercise the engine boundary, save migration, controls and both campaign routes.
