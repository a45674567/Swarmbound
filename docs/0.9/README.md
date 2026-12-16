# Garden paths · Swarmbound 0.9.0

[Watch the six-second rally](rally.mp4) · [Get the builds](https://github.com/a45674567/Swarmbound/releases/tag/v0.9.0)

## Try a lane change

Open Skirmish and choose Wild Meadow. Send a Militant through the uppermost entrance, then tap the path just below it. Look for the dot marking the turn. The solid line shows the ground route. A Wild Bee follows a separate dashed flight path. Once the circle around the flag runs out, fighters finish any crossing they started and keep their new lane. Combat, congestion and speed determine how far each insect gets. A second tap starts a fresh six seconds. Pausing freezes the order.

![Junction choice on Wild Meadow](meadow.jpg)

Both armies travel fixed routes. The four entrances have different approaches to the opposite hive. A fighter stops to engage an enemy in reach and resumes its route after contact. To see every connection, press F3. Workers use separate branches for nectar and the captive. During defense, automatic deployment considers incoming enemies and the health already guarding each lane. Choose an entrance manually to override it.

The campaign still uses the existing save format. More time between waves in Full to Bursting and Across the Water accounts for the longer supply routes. The automatic defense replay now spreads beetles across entrances and limits spending while saving nectar.

## The new garden

Each map has 44 segments per movement network. The same curves used for movement shape the worn earth and thin out the grass. The Blender library contains ten plant families with three variants and two detail levels each. The ground uses 2048-pixel colour and material maps in Full and 1024-pixel maps in Light. Use the camera button or right-drag to inspect individual bugs.

| Earlier build | Garden paths |
| --- | --- |
| ![Previous meadow](../0.7/meadow.jpg) | ![Meadow with connected paths](meadow.jpg) |
| ![Previous close-up](../0.7/macro.jpg) | ![New close-up](macro.jpg) |

![Lily Pond](pond.jpg)
![Mushroom Grove](grove.jpg)
![Queen's Valley](valley.jpg)
![Story map](map.jpg)

## Rebuilding the assets

Run from the project root with Blender, Python, NumPy, Pillow and SciPy. The generated meshes and textures are already included.

```sh
blender -b --factory-startup --python tools/botany.py
python3 tools/tissue.py
python3 tools/soil.py
```

## Test record

All 29 Rust tests passed, including the two campaign replays, a twelve-insect merge, opposing armies of twenty, mid-crossing expiry, gate credit and worker round trips. Godot also completed the full thirteen missions and the eight missions without rescues. Its tests cover profile migration, tactics, round-trip terrain picking, plant detail switching, menu input, touch emulation, held portraits, HUD scaling and the guide.

Captures use the Godot Compatibility renderer and the in-game theme. The clip advances the simulation at a fixed rate to demonstrate a turn. Hardware frame rates still need measurement.

## Compatibility

The exported Linux game launched and Chromium ran the WebAssembly game with touch emulation. The universal Mac app and Rust library passed both CPU signature checks. The APK passed signature and alignment checks using the previous signing certificate. Physical Windows, Mac and Android playtests remain outstanding. A forced Linux shutdown using Godot's dummy audio driver reported a retained music stream.

![First mission in Chromium](first-hive.jpg)
