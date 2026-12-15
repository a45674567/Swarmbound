# Swarmbound 0.6 playtest notes

[Get the milestone build](https://github.com/a45674567/Swarmbound/releases/tag/v0.6.0) · [Godot sources](../godot/) · [Earlier walkthrough comparison](walkthrough.md)

Pip starts the morning under a daisy. When red scouts raid the pantry, a torn leaf leads her through the mushroom grove and across the lake. The story follows the same thirteen mission IDs so existing colonies keep their progress.

![The opening drop passes the daisy](0.6/newintro.jpg)

## What changed in play

The [04:05 rescue](https://www.youtube.com/watch?v=4kTFJ8B9IQ8&t=245s) and [43:19 canyon](https://www.youtube.com/watch?v=4kTFJ8B9IQ8&t=2599s) show how scarce food gives workers a purpose even without flowers. Choose an ant to see the available routes. Outside exits reserve one of three finite drops. The gold dots lead to the next free drop. Each delivery pays for one Little Beetle. Middle exits take the blue trails straight to the captive. The red guards stay put until the first order. Time still runs while choosing.

![Rescue briefing with mission resources and rewards](0.6/rescuebrief.jpg)
![Gold nectar routes and blue rescue routes](0.6/trails.jpg)

The ant pickup at [09:40](https://www.youtube.com/watch?v=4kTFJ8B9IQ8&t=580s) guided the new movement tests. An interruption used to let a worker collect a reserved drop from 4.46 units away. Now an ant returns to the actual drop, picks up within 0.46 units and earns nectar only on arrival at home. Bees bank above ground traffic, defenders brace and Rhinos accelerate into a short charge. Wild Bee shots have travel time. Watch for an enemy push at a lightly guarded entrance during defense.

The [23:35 medal](https://www.youtube.com/watch?v=4kTFJ8B9IQ8&t=1415s) inspired Breakthrough. Direct three attackers through one entrance in eight seconds. Gold dots by the red entrances show the count. On rescues, earn Provisioner by delivering nectar before the rescue. On gathering and defense missions, protect every entrance to earn Flawless.

## Choose who comes home

![The five chapters retain the original Swarmbound map connections](0.6/map.jpg)

After Sunset Patrol, the first hatch in a mission has double attack and health until a victory with that hatch consumes the trial. Reaching 1,000 essence makes the effect permanent. From Toadstool Trail onward in non-rescue story missions, hatch a Little Beetle with at least nine nectar in the pantry for a four-second cooldown.

![A swimmer cuts across the Queen’s stream](0.6/valley.jpg)

Use the top exit for a Water Beetle after Stranded. The dry route around the rocks works with just the three starter species. Defeat the Queen and destroy her hive to return home. The Queen, stream and homecoming are original additions to Swarmbound.

## Test record

The two deterministic campaign scripts exercise different strategies. They demonstrate that both paths are completable. They cannot predict how hard a new player will find them.

| Check | Result |
| --- | --- |
| All missions, mixed colony | 13 wins. The finale took 230 seconds of simulated time. |
| Main route, no rescues | 8 wins using ants, bees and Little Beetles. Last Light ended at 2% hive health. The finale took 438 seconds. |
| Two rescue routes | Both won in A Friend in Need and Stranded. Each detour brought back three nectar. Each direct run brought back zero. |
| Simulation and saves | Passed pickup interruption, double reservations, timed hits, bracing, missed shots, breach timing, 20 vs 20, swarm routes, hero trial and legacy save checks. |
| Controls | Passed scripted desktop and simulated touch, Back, background pause and resume. |
| Web | Loaded the exported archive in Chromium with WebGL 2. Touch navigation reached a briefing, the cinematic, worker selection and a successful hatch. |
| Linux | Launched the exported executable on a software renderer. Forced shutdown with the dummy audio driver reported Ogg playback resources still in use. |
| Android | Signed APK, version code 600, Android 7+, ARMv7 and ARM64. Verified alignment, APK signatures and certificate continuity with 0.3. |
| Mac | Verified bundle resources, executable permissions and ad hoc signature page hashes on both Apple silicon and Intel. No Apple notarization. |
| Downloads | All six archives or packages per milestone were downloaded again and matched the local SHA-256 manifests. |

In a headless 40-beetle test, the median simulation tick on the build machine took 1.28 ms compared with 0.86 ms on 0.3. The 95th percentile was 2.44 ms compared with 1.39 ms. Each run measured 900 ticks after warm-up. This excludes drawing, audio and input. The simulation runs at 30 ticks per second, including when the UI doubles playback speed by advancing two steps at once.

### Checks before stable release

- On Mac, check Gatekeeper behavior, clean launch, live audio, trackpad controls and save continuity. Check Windows startup and exit on Windows.
- On an Android device, update an installed 0.3 APK, confirm saves and medals, test Back and suspension, and check both graphics modes in crowded battles.
- Measure sustained frame rates on hardware. Targets are 60 FPS on desktop and 30 FPS on mobile. Check whether new players find the supply detour and identify the bee-only lilies on a phone.
- Recheck Linux audio teardown on a normal interactive exit. The forced-exit warning appeared with the dummy driver.

![Selecting a worker in the Web build](0.6/meadow.jpg)
