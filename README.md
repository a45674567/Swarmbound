# Swarmbound

![Swarmbound title screen](docs/title.jpg)

[Download the standalone game](https://github.com/a45674567/Swarmbound/raw/refs/heads/main/Swarmbound.html) and open the saved HTML in a modern browser. It includes the art, fonts, music engine and 3D renderer. Choose **Campaign** for eight missions through Honeywood or **Skirmish** to try any of the six arenas at three difficulty levels.

## First flight

Tap a path to send the selected insect from the golden hive. Your first order starts the clock. Send a Guard down the middle and follow it with a Dart. A bug that reaches the purple nest damages it. Watch the red arrow for the next attack.

Cross a daisy to capture it. Each friendly flower adds one nectar per second. Capture all three to trigger six seconds of **Honey Rush** for faster movement and attacks. Assign one Ant per path to bring back nectar. Ants carry twice as much from a friendly flower.

![Battle in Daisy Dell](docs/battle.jpg)

| Control | Action |
| --- | --- |
| Click or tap a unit, then a path | Deploy on that path |
| Drag a unit onto a path | Select and deploy in one motion |
| 1, 2, 3, 4, 5 | Choose Scout, Guard, Dart, Bloom or Ant |
| 6 | Select Sunburst to heal friends and hurt enemies on a path |
| Q, W, E | Deploy on top, middle or bottom path |
| C or camera button | Follow a bug in close view or return to the full field |
| Hold right mouse and drag | Inspect a point and orbit the camera |
| Scroll wheel | Zoom at the pointer |
| Space | Pause or resume |
| 1× or 2× button | Change simulation speed |

The mission goal appears above the battlefield. Only Ant deliveries count in Nectar Run. Reach each captive before time runs out in Free the Blooms. During Night Watch, hold out until dawn. The Thorn Queen can destroy the hive in a single visit, so intercept her early.

Progress, star ratings, audio levels and reduced motion preferences are stored in the current browser when local storage is available. Browsers may isolate saves for different file paths and origins. The 3D renderer requires WebGL 2. On unsupported devices a sprite renderer uses the same simulation without the 3D camera.

## Development

Serve the source directory locally and open [localhost:3000](http://localhost:3000).

```sh
python3 -m http.server 3000 --bind 127.0.0.1
```

Run the deterministic simulation checks and rebuild the standalone file after editing the source.

```sh
node --test test.cjs
python3 build.py
```

- `simulation.js` implements the 60 Hz simulation and mission rules.
- `world.js` builds the insect rigs, landscape, camera and instanced geometry.
- `app.js` handles touch and keyboard input, menus, audio, effects and the fallback renderer.
- `index.html` and `style.css` define the game interface.

The art direction and colony mechanics take inspiration from the BugBits playthrough. Swarmbound is an independent game with original illustrations, models, score and missions. The project used the [GameDev Agent Skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills) collection.

Three.js r160 is included under the [MIT license](vendor/THREE-LICENSE.txt). Lilita One and Nunito are distributed under the SIL Open Font License. See [Lilita One](assets/Lilita-OFL.txt) and [Nunito](assets/Nunito-OFL.txt).
