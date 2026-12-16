# Swarmbound 0.9.1 · Pond shortcuts

[Download the game](https://github.com/a45674567/Swarmbound/releases/tag/v0.9.1) · [Watch the crossing](rally.mp4)

## Try it in Lily Pond

Start a **Skirmish** in **Lily Pond**. Hatch a Water Beetle and a Little Beetle from the top entrance. Tap the upper pond. The Water Beetle walks to the bank, swims through the pool and climbs back onto the trail. The Little Beetle follows the bend around the water. Both trails meet on the far side.

![A Water Beetle swimming across the upper pond while the Little Beetle takes the dry route](pond.jpg)

Try the lowest entrance for two short swims separated by dry ground. You can steer at junctions by tapping a path or a pond. The flag counts down six game seconds from the tap. Fighters finish any turn already underway, then stay on the path they reached. Flyers use their own lanes. Workers keep gathering.

The three crossings are shorter by different amounts. These distances follow each curve between the shared junctions. Combat, turns and traffic can change the time saved.

| Pond | Dry trail | Water Beetle shortcut | Distance saved |
| --- | ---: | ---: | ---: |
| Upper | 13.23 | 12.07 | 8.7% |
| Lower left | 8.64 | 8.42 | 2.4% |
| Lower right | 6.91 | 6.40 | 7.4% |

Distances are in game units. One unit is the diameter of a hive entrance.

![A close view of the Water Beetle crossing the lily pond](swim.jpg)

## Read the ground

Look for smooth soil between raised banks. Short grass, moss and pebbles mark the edges. The four entrance buttons appear when you choose a bug. During rescues, gold means an ant will collect nectar first and blue means it heads for the captive.

![A rally in Wild Meadow](meadow.jpg)

![Choosing an entrance in a rescue mission](rescue.jpg)

## The Queen’s pond

In Story, rescue the Water Beetle in **Stranded**. In **Queen of Thorns**, send one through an upper entrance to cross the pond. Other ground troops follow the long bend around the rocks.

![The Water Beetle approaching the far shore in the valley](valley.jpg)

## Terrain and movement

The [reference playthrough around 38 minutes](https://www.youtube.com/watch?v=4kTFJ8B9IQ8&t=2300s) inspired the upper pool, two smaller lower pools and clusters of lily pads. Swarmbound uses original 3D terrain and a fixed movement graph. Rust supplies the pond dimensions to Godot so that the rendered banks, pointer selection and navigation use the same shoreline.

[Movement tests](../../rust/src/march.rs) cover mixed groups, six-second orders and entering and leaving the water. [Lane tests](../../rust/src/lanes.rs) compare each crossing with the walk around the bank. [Terrain tests](../../godot/tests/landscape.gd) measure the height difference between beds and banks and check picking on land and water.
