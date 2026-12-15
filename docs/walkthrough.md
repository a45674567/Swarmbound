# Swarmbound 0.3 and the BugBits walkthrough

My review of the supplied [walkthrough](https://www.youtube.com/watch?v=4kTFJ8B9IQ8) puts gameplay at **85/100** and graphics at **82/100**. These are subjective estimates of how closely this build matches the sampled play. They do not measure pixel similarity or the percentage of original levels included. The video does not reveal the underlying combat formulas.

I scored ten aspects of each category equally. A 10 means the sampled behaviour or appearance matches closely with no important visible differences. An 8 means the main features match with visible differences. A 5 means only the broad idea carries over. Timestamps use minutes and seconds from the uploaded video. All screenshots here show the Godot build.

![A fight breaks out while the colony gathers nectar](godot-battle.jpg)

## Gameplay

| Walkthrough | Points | Comparison |
| --- | ---: | --- |
| 00:54 | 9 | [Choose a portrait, then a hive arrow](godot-choose.jpg). The build also supports a second tap or number key for an automatic exit. |
| 00:54–03:09 | 10 | Start with one ant, gather three points per delivery and hold 60 to win. Spending reduces the reserve. The colony limit is 20. |
| 01:58–02:52 | 9 | Free ants, two-point bees, three-point beetles, individual reload timers, autonomous foraging and fighting. Cooldowns were tuned by playtesting. |
| 03:09–03:16 | 9 | A flawless victory pays ten extra essence. The [first branch](godot-branch.jpg) offers either a rescue or a new attack. Later branches differ. |
| 03:46–04:41 | 9 | A ten-minute rescue has limited starting nectar, no producing flowers, red guards and a marked captive. Guard routes differ. |
| 06:59–09:41 | 8 | Three beetle breaches remove the unfinished hive’s 30%. Right-drag gives a close inspection view. Added rallies affect routing. |
| 16:02 and 39:21 | 8 | Five- and six-minute defences run for the full timer. The wave schedules and defensive positioning are original. |
| 32:01–36:11 | 8 | A 100-nectar objective encourages saving and balancing the swarm. The build allows healing with blue drops. |
| 43:21 and 52:14 | 8 | Eight-minute Water Beetle rescue, eight recruit slots, mission accounting and a 1,000-essence hero milestone. The hero bonus and several unit roles are original. |
| 50:11–52:26 | 7 | Desert attack and victory loop with a different finale. The 13-mission route and Queen fight depart from the walkthrough. |

## Graphics

| Walkthrough | Points | Comparison |
| --- | ---: | --- |
| 00:16–00:25 | 8 | [Sunlit title](godot-title.jpg), turquoise mascot, yellow leaf lettering and [illustrated garden map](godot-branch.jpg). New illustrations and numbered stops replace the individual map emblems. |
| 00:37 | 9 | [Dawn close-up](godot-intro.jpg), pink haze, letterbox, sparkles, flower and blue ant. Shorter camera movement and different particle shape. |
| 01:58–03:06 | 9 | Four daisies, bare central earth, clover, grass and dark hive openings frame the [opening field](godot-battle.jpg). Shadows are sharper. |
| 02:25 | 8 | Top-left resources, portrait column, central goal, help and corner health. The controls have larger type and extra shortcuts. |
| 03:46 and 04:41 | 8 | [Violet rescue lighting](godot-rescue.jpg), blue segmented ring and red beetles. More saturated sky light and different guard density. |
| 06:59–07:39 | 9 | [Meadow](godot-meadow.jpg) with angled grass banks, seed heads, white daisies, small blue flowers and warm ridges. Paths and leaf silhouettes vary. |
| 23:37 | 8 | [Grove](godot-level5.jpg) with dark earth, paired oversized spotted mushrooms and two main daisies. The fallen leaves are simpler. |
| 39:21 | 8 | [Pond](godot-level8.jpg) with lily pads at both edges, white flowers, seed heads and a winding bank. The water is brighter and less misty. |
| 43:21 and 50:11 | 8 | [Moonlit dunes](godot-level11.jpg) and [sunlit desert](godot-level12.jpg) share the long central bone and cactus borders. The Queen and obstacle geometry differ. |
| 03:09 and 52:14 | 7 | Flawless banner and [results](godot-results.jpg) preserve the celebration and accounting. Different medal, panel proportions and typography. |

## Verification

Godot 4.7.2 ran all 13 missions at 30 simulation ticks per second with the same saved progression rules used in story mode. The policy in [campaign.gd](../godot/tests/campaign.gd) makes decisions once per simulated second. The opening cleared in 133 seconds, the two defences in 300 and 360 seconds, and the finale in 285 seconds. A player’s timing will vary. An exploratory run restricted to the three starter species lost several later battles. Rescuing allies makes a substantial difference.

[Rules](../godot/tests/rules.gd) cover spending, cooldowns, unattended losses and rescue expiry. [Profile checks](../godot/tests/profile.gd) cover legacy saves, optional rescues, the hero bonus, medals and water navigation. [Input checks](../godot/tests/controls.gd) exercise menus, hatch arrows, camera, pausing, restarting and six skirmish arenas. Chromium also ran the Web export at desktop size and with simulated landscape touch input. Software WebGL was slow here. Linux received a packaged startup check. The Windows archive passed integrity checks and still needs testing on a Windows machine.
