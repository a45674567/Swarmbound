# Swarmbound · Rust and Godot 4

Lead a colony of armored jade ants through a garden of giant daisies. Collect nectar, rescue new species and hold off the red hive across 13 missions. Skirmish opens all eight species, six environments and three difficulty settings from the start.

![Swarmbound title screen](docs/0.9.1/title.jpg)

## Play

**[Download the 0.9.1 prerelease](https://github.com/a45674567/Swarmbound/releases/tag/v0.9.1)** · [Watch a pond crossing](docs/0.9.1/rally.mp4) · [Pond shortcuts and screenshots](docs/0.9.1/README.md) · [Campaign and test record](docs/roadmap.md)

The 3D game runs the battle simulation in Rust and uses Godot 4 for rendering, sound and controls. The browser version loads the same Rust code as WebAssembly.

[Windows x64](https://raw.githubusercontent.com/a45674567/Swarmbound/ace3c6a8a530ee3abc865d154f6c69d59f7cfbc4/Swarmbound-Windows.zip) · [Linux x64](https://raw.githubusercontent.com/a45674567/Swarmbound/ace3c6a8a530ee3abc865d154f6c69d59f7cfbc4/Swarmbound-Linux.zip) · [Web ZIP](https://raw.githubusercontent.com/a45674567/Swarmbound/ace3c6a8a530ee3abc865d154f6c69d59f7cfbc4/Swarmbound-Web.zip) · [Godot project with compiled libraries](https://raw.githubusercontent.com/a45674567/Swarmbound/ace3c6a8a530ee3abc865d154f6c69d59f7cfbc4/Swarmbound-Godot.zip) · [SHA-256](https://raw.githubusercontent.com/a45674567/Swarmbound/ace3c6a8a530ee3abc865d154f6c69d59f7cfbc4/SHA256SUMS)

- [Download the signed Android APK](https://raw.githubusercontent.com/a45674567/Swarmbound/ace3c6a8a530ee3abc865d154f6c69d59f7cfbc4/Swarmbound-Android.apk) for ARM phones and tablets running Android 7.0 or later with OpenGL ES 3.0. Open the file, tap **Install** and play in landscape. The APK is distributed directly through GitHub.
- [Mac universal ZIP](https://raw.githubusercontent.com/a45674567/Swarmbound/ace3c6a8a530ee3abc865d154f6c69d59f7cfbc4/Swarmbound-macOS.zip) supports Apple silicon and Intel running macOS 11 or newer. The app is ad hoc signed and lacks Apple notarization, so macOS may block the first launch.
- On Windows or Linux, extract the entire archive. Keep the executable, its matching `.pck` and the Rust library together. The Linux build requires glibc 2.34 or newer. Linux users may need to run `chmod +x Swarmbound-Linux`.
- For the Web build, extract the archive and run `python3 -m http.server 3000 --bind 127.0.0.1` in its directory. Open [localhost:3000](http://localhost:3000) in a WebGL 2 browser. Landscape orientation works best on phones. A hardware-accelerated graphics driver is recommended.
- The [standalone Rust terminal edition](https://raw.githubusercontent.com/a45674567/Swarmbound/ace3c6a8a530ee3abc865d154f6c69d59f7cfbc4/Swarmbound-Terminal.zip) contains Windows, Linux and Mac binaries. It advances only when you give a time command. [Terminal instructions](rust/README.md#terminal-campaign)

Choose **Play Story** and select the first green marker. Read the briefing and tap **Begin mission**. Tap the field to skip the opening shot. Choose the ant portrait and click one of the four arrows by the left hive. Each free worker uses the entrance you picked. Ants bring loose nectar to the closest hive opening. Bees cost two nectar and use flight lanes to reach flowers. Each delivery adds three points. The first mission ends when you have 60 nectar in reserve.

Open **Field Guide** and choose **Enlarge** to inspect a model. Drag it to rotate or use the arrow keys. Select any of the eight portraits to compare species. During a mission, **Help** opens the same guide and pauses the battle.

**Rally at a junction.** Tap a worn path to steer fighters for six game seconds. Follow the smooth earth between raised banks. Fighters turn at the next available junction and finish a turn already underway when the timer ends. Tap again to give a fresh order. Hold a portrait on a touchscreen to see its description.

![Rally in Wild Meadow](docs/0.9.1/meadow.jpg)

**Take a shortcut.** Try Lily Pond in Skirmish. Choose a Water Beetle and a Little Beetle from the same top entrance, then tap the pond. The Water Beetle walks to the bank and swims across. The Little Beetle walks around. They rejoin the same path on the far side. Flyers follow their own lanes.

## Colony controls

| Input | Action |
| --- | --- |
| Portrait, then entrance arrow | Hatch at that opening. Each species has a separate cooldown. |
| Double tap a portrait or press 1–8 | Hatch at an automatic exit. |
| Click or tap the ground | Rally fighters for six seconds. Workers keep gathering. |
| Right mouse drag | Inspect and orbit a point. Release to return. |
| Wheel | Zoom at the pointer. |
| Camera or C | Follow a bug or return to the overhead camera. |
| Heal or H | Spend five blue drops to restore swarm and hive health. |
| 1x / 2x or F | Change speed. |
| Menu, Space or Esc | Pause or resume. |
| Android Back | Cancel an entrance selection, pause or resume a battle, or return to the previous screen. |
| M | Toggle audio. |

The colony can support 20 bugs. Defeated enemies give blue drops. On rescue missions, reach the blue ring before the timer expires. Gold entrance buttons send ants for nectar first. Blue buttons send them straight to the captive. Beetles and other fighters can damage the red hive by entering one of its openings. In survival missions, protect your hive until time runs out. Bees also gather from water lilies, and the Water Beetle can swim over the pond. In the finale you must also defeat the Queen.

After the first victory, the map offers both a rescue and an attack. A rescue adds a species to your colony, including on previous maps. The late battles are much easier if you bring the rescued fighters. Each win adds one essence per defeated enemy and ten more for the mission medal. Keep the hive undamaged on defense and harvests, return with nectar on rescues, or breach one opening three times in eight seconds on attacks. After Sunset Patrol, try a hero until your next victory with a new hatch. At 1,000 essence the first bug you hatch in each story mission has double health and attack. **Status** shows your progress.

![The choice after the first mission](docs/godot-branch.jpg)

Progress and preferences are saved locally in `user://garden.cfg`. Web and native installations have separate saves. Options can disable the intro and switch between Full and Light graphics. Mobile and Web default to Light.

![Lily Pond](docs/0.9.1/pond.jpg)

## Development

For an editor-ready copy, extract the [Godot project ZIP](https://raw.githubusercontent.com/a45674567/Swarmbound/ace3c6a8a530ee3abc865d154f6c69d59f7cfbc4/Swarmbound-Godot.zip), open project.godot in **Godot 4.7.2** and press **F5**.

For a source checkout, [build the Rust libraries](rust/README.md) for the editor and each export target. The commands below assume a Linux x64 host with WebAssembly support. Use the Compatibility renderer and standard Godot export templates.

```sh
cargo test --manifest-path rust/Cargo.toml --release --locked
python3 tools/build_core.py linux web
cd godot
godot --headless --import
godot --headless --script tests/rules.gd
godot --headless --script tests/profile.gd
godot --headless --script tests/tactics.gd
godot --headless --script tests/main_path.gd
godot --headless --script tests/campaign.gd
godot --headless --script tests/controls.gd
godot --headless --script tests/guide.gd
godot --headless --script tests/hud.gd
godot --headless --script tests/landscape.gd
godot --headless --script tests/vegetation.gd
mkdir -p ../play ../../builds
godot --headless --export-release Web
godot --headless --export-release Linux
# After staging the corresponding libraries, export Windows or macOS in the editor.
```

For Android, run `python3 tools/build_core.py android` from the repository root as described in the Rust instructions, install the standard Godot Android release template and configure the Android SDK and Java paths in the editor. Run `godot --script tests/android.gd` with a 1280×720 graphical display for the simulated touch and Back checks. Use Android SDK Build Tools 35 or later for alignment and signing. The preset exports an unsigned intermediate. Keep the keystore outside the repository and use the same signing certificate when updating an existing installation.

```sh
godot --headless --export-release Android
cd ../../builds
zipalign -f -P 16 4 Swarmbound-Android-unsigned.apk aligned.apk
apksigner sign --ks "$ANDROID_KEYSTORE" --ks-key-alias swarmbound --out Swarmbound-Android.apk aligned.apk
apksigner verify --verbose --print-certs Swarmbound-Android.apk
zipalign -c -P 16 4 Swarmbound-Android.apk
```

- [The Rust crate](rust/) runs pathfinding, combat, nectar, population and objectives at 30 ticks per simulated second. [colony.gd](godot/colony.gd) passes commands to the simulation and reads the results for the renderer.
- [garden.gd](godot/garden.gd) builds terrain, plants and the camera.
- [swarm.gd](godot/swarm.gd) draws animated insect parts from [Blender](tools/insects.py). [specimen.gd](godot/specimen.gd) uses the same meshes for the Field Guide.
- [profile.gd](godot/profile.gd) tracks branches, rescues, essence and medals, and imports saves from 0.2.
- [story.gd](godot/story.gd) supplies chapter text, branching dialogue and mission briefings.
- [main.gd](godot/main.gd) handles menus, input, saving, sound and mission feedback.
- The original [JavaScript prototype](docs/legacy.md) remains available separately in the repository root. Its controls, levels and saves are different.

Swarmbound is an independent adaptation inspired by the supplied BugBits playthrough. The illustrations, models and sounds were made for this project. See the [walkthrough comparison](docs/walkthrough.md) for the reference timestamps, test results and differences in missions, art and controls. The reference footage is excluded. Development used the [GameDev Agent Skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills) collection.

See [Rust dependency notices](godot/art/Rust-notices.txt) for licenses and source links. Godot is available under the [MIT license](https://godotengine.org/license/). Lilita One and Nunito are distributed under the SIL Open Font License. See [Lilita One](godot/art/Lilita-OFL.txt) and [Nunito](godot/art/Nunito-OFL.txt).
