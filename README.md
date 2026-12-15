# Swarmbound · Godot 4

Lead a colony of tiny blue ants through a garden of giant daisies. Collect nectar, rescue new species and hold off the red hive across 12 missions. Skirmish opens all seven species, six environments and three difficulty settings from the start.

![Swarmbound title screen](docs/godot-title.jpg)

## Play

Open [the Godot project](godot/project.godot) in **Godot 4.7.2** and press **F5**. For a packaged copy, check [GitHub Releases](https://github.com/a45674567/Swarmbound/releases).

- On Windows or Linux, extract the entire archive. Keep the executable and its matching `.pck` together. Linux users may need to run `chmod +x Swarmbound-Linux`.
- For the Web build, extract the archive and run `python3 -m http.server 3000 --bind 127.0.0.1` in its directory. Open [localhost:3000](http://localhost:3000) in a WebGL 2 browser. Landscape orientation works best on phones. A hardware-accelerated graphics driver is recommended.

Choose **Play Story** and select the first green marker. Click the ant portrait whenever its timer clears to hatch another free worker. Ants bring loose nectar to the closest hive opening. Bees cost three nectar and fly directly to flowers. Each delivery adds three points. The first mission ends when you have 60 nectar in reserve.

![Opening camera move](docs/godot-intro.jpg)

## Colony controls

| Input | Action |
| --- | --- |
| Portrait or 1–7 | Hatch an insect. Each species has a separate cooldown. |
| Click or tap the ground | Rally fighters for six seconds. Workers keep gathering. |
| Right mouse drag | Inspect and orbit a point. Release to return. |
| Wheel | Zoom at the pointer. |
| View or C | Follow a bug or return to the overhead camera. |
| Heal or H | Spend five blue drops to restore swarm and hive health. |
| 1x / 2x or F | Change speed. |
| Space / Esc | Pause or resume. |
| M | Toggle audio. |

The colony can support 20 bugs. Defeated enemies give blue drops. On rescue missions, reach the blue ring before the timer expires. There are no flowers and the red bugs guard their territory. Beetles and other fighters can damage the red hive by entering one of its openings. In survival missions, you can win early by destroying that hive. In the finale you must also defeat the Queen.

Progress and preferences are saved locally in `user://garden.cfg`. Web and native installations have separate saves. The opening camera moves can be disabled in Options.

![Wild Meadow skirmish](docs/godot-meadow.jpg)

## Development

The Godot project is self-contained under [godot/](godot/). It uses the Compatibility renderer and the standard Godot export templates. Run the following from the repository root.

```sh
cd godot
godot --headless --import
godot --headless --script tests/rules.gd
godot --headless --script tests/campaign.gd
godot --headless --script tests/controls.gd
mkdir -p ../play ../../builds
godot --headless --export-release Web
godot --headless --export-release Linux
godot --headless --export-release Windows
```

- [colony.gd](godot/colony.gd) handles pathfinding, combat, nectar, population and objectives at 30 ticks per second.
- [garden.gd](godot/garden.gd) builds terrain, plants, animated insects and the camera.
- [main.gd](godot/main.gd) handles menus, input, saving, sound and mission feedback.
- The original [JavaScript prototype](docs/legacy.md) remains available separately in the repository root. Its controls, levels and saves are different.

Swarmbound is an independent adaptation inspired by the supplied BugBits playthrough. The illustrations, models and sounds were made for this project. The campaign, balance, rally and healing mechanics are Swarmbound's own. The reference footage is excluded. Development used the [GameDev Agent Skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills) collection.

Godot is available under the [MIT license](https://godotengine.org/license/). Lilita One and Nunito are distributed under the SIL Open Font License. See [Lilita One](godot/art/Lilita-OFL.txt) and [Nunito](godot/art/Nunito-OFL.txt).
