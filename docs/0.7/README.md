# Swarmbound 0.7.1 · Sculpted armor

![The eight species rendered together using the Godot Field Guide models](roster.jpg)

Open **Field Guide** on the title screen or tap **Help** during a battle. Choose a portrait, or press 1–8. Choose **Enlarge** for a closer look. Drag the model or press the left and right arrows to turn it. The game pauses while you inspect the insects. Back returns to the same battle. The guide lists each species’ base stats, before mission bonuses.

![Worker ant stats and model](guide.jpg)

![Layered abdominal plates, pointed mandibles and articulated legs in the enlarged viewer](worker.jpg)

### What to look for

- **Ant and Militant** share overlapping abdominal plates and a narrow waist. Look for the Militant’s longer ivory jaws.
- **Bee and Wild Bee** have two pairs of moving wings. The Bee carries a gold collar. The Wild Bee has a tapered abdomen.
- **Little Beetle and Rhino** have ridged wing covers. Turn the Rhino sideways to see the space between its upper and lower horns.
- **Ladybird and Water Beetle** have different shell profiles. The Ladybird has a domed green shell with black spots. The Water Beetle has a low, striped shell and broader hind legs.

![Rhino in the guide](rhino.jpg)

### On the battlefield

![Mission briefing](brief.jpg)

Use **View** or **C** to follow a bug. Right-drag to inspect a patch of ground. The camera switches between two sets of meshes with matching joint positions. An overhead view uses fewer triangles per insect. Close views show the finer mouthparts and grooves.

![Close view of a forager under a daisy](macro.jpg)

The painted portraits match the species colors. A green ring marks the selected portrait. The gather objective tracks nectar in reserve, so spending nectar changes the counter. The soil uses mipmaps and a second rotated sample to reduce repetition. Petals have folded surfaces and veins, and the grass parts as insects pass.

![A busy meadow](meadow.jpg)

![The red hive in Mushroom Grove](grove.jpg)

![The Queen in the final valley](valley.jpg)

### Model sources

[The Blender generator](../../tools/insects.py) builds two GLB files containing the body meshes, antennae, limb sections and Queen’s crown. Run the following from the repository root with Blender 4.3 to regenerate them. Both files ship with the project, so players and Godot developers can skip this step.

~~~sh
blender -b --factory-startup --python-exit-code 1 --python tools/insects.py
~~~

[Swarm](../../godot/swarm.gd) animates the joints and wing pairs in Godot. [The shell shader](../../godot/art/chitin.gdshader) adds highlights, surface grain, eye facets and red colony colors. The roster above is a staged Godot render of the same models. The title illustration, portraits, soil and frame are original AI-generated artwork. The playthrough served as visual reference. No video frames ship in the game.

### Checks for 0.7.1

- Godot 4.7.2 passed the guide, controls, rules, profile, tactics, full campaign and main route tests. Both campaign runs reached the ending.
- The large viewer kept the models in frame at 16 viewing angles and three wing positions for each species. The simulated Android input check opened the viewer, switched species and confirmed Back kept the selection.
- The Linux export launched under software rendering. The WebGL 2 export displayed the guide and enlarged models in Chromium with simulated touch input.
- Android signature and alignment checks passed. The signing certificate matched 0.6. The universal Mac app passed the code signature integrity checks for Intel and Apple silicon. It is ad hoc signed and lacks notarization. Native Windows, Mac and Android playtests and hardware performance measurements are pending.
