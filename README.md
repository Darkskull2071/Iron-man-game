# IRON MAN GAME — Version 0.1.11

A fan-made, original cave-escape adventure for Tucker, built in **Godot 4.x**
(**Forward+** renderer). Almost everything — meshes, materials, procedural
textures, lights, particles, sounds, UI — is generated in code
(`scripts/main.gd`), plus a handful of real **CC0 models by Kenney**
(www.kenney.nl) in `assets/kenney_b64/` (see Credits).

> Unofficial fan project. Not affiliated with Marvel or Disney. No Marvel
> assets, logos, or dialogue are used; it's an original homage to the
> "build a suit in a cave" idea.

## The story

You wake up captive in a cave workshop. Your captors want a weapon.
Build something else instead. Plain prompts guide you until Mark II
boots up a real HUD:

1. **Build the mini reactor** — collect 3 glowing power cells, assemble at
   the cave workbench. Reactor first, always.
2. **Build Mark I** — 4 scrap plates for the bulky grey plating and
   flamethrower gauntlets, then 2 fuel canisters for the boot rockets and
   helmet. The cave door stays locked until Mark I is built and equipped.
3. **Escape** — burn through the steel cave door, fight or dodge the tunnel
   turrets, and reach daylight.
4. **Build Mark II** — at the outside workshop: 3 tech cores + 3 scrap.
   Sleek silver, proper repulsors, sustained flight… with one flaw: it
   ices up above ~30 m (the HUD warns you). Mark II is the first suit
   with a HUD — objective, health/power, inventory, reticle.
5. **Build Mark III** — 4 tech cores + 4 scrap. Red and gold, fastest,
   longest flight, no icing, and a chargeable chest unibeam.
6. **Prove it** — fly through 3 rings and land at the beacon.

Built suits appear on display stands in the workshop, and you can cycle
between them any time with **Q**.

### The Marks at a glance

| Suit | Look | Speed | Flight | Weapon | Armor |
|------|------|-------|--------|--------|-------|
| Mark I | Bulky grey scrap plate | Slow, heavy | One short rocket burst | Flamethrowers (hold LMB) | 55% |
| Mark II | Sleek silver | Fast | Sustained (ices >30 m) | Repulsor blasts | 65% |
| Mark III | Red & gold | Fastest | Sustained, longest | Repulsors + unibeam (hold RMB) | 78% |

## How to play

1. Install **Godot 4.3 or newer** (free, from godotengine.org). The game
   uses the Forward+ renderer for SSAO, volumetric fog, and bloom.
2. Open Godot → **Import** → select this project's `project.godot` →
   **Import & Edit**.
3. Press **F5** (or the ▶ Play button). No setup needed.

### Controls

| Input | Action |
|---|---|
| WASD / Arrow keys | Move |
| Mouse | Look |
| Shift | Sprint |
| Space | Jump; **hold** to fly once suited |
| E | Interact / build at a workbench |
| Left mouse | Flamethrower (Mark I) / repulsor (Mark II & III) |
| Right mouse (hold, release) | Charge & fire unibeam (Mark III) |
| Q | Cycle built suits |
| L | Flashlight |
| P / Esc | Pause |
| F11 / Alt+Enter | Toggle fullscreen |
| F2 | Graphics quality: Low / Medium / High |

**Guidance:** no HUD at all while you have no suit or wear Mark I —
just a plain prompt near workbenches and brief fading hint text for
bench requirements and next steps (damage shows as a red flash). The
full HUD (objective, suit/health/power, inventory counts, reticle,
quality readout) boots up when Mark II is equipped and stays for
Mark III; cycle back to Mark I with Q and it hides again. There is no
running timer overlay; your time is shown on the win screen.

### Graphics quality (M2 MacBook Air notes)

Press **F2** in game to cycle quality; a brief hint confirms the level
(and it shows bottom-right once the Mark II HUD is on).

- **Medium (default, tuned for M2 Air 8 GB):** 0.9 render scale, 2x MSAA,
  SSAO, volumetric fog, bloom, soft shadows. Target: smooth 60 fps
  fullscreen (frame rate is capped at 60 with vsync so the fanless Air
  doesn't waste heat rendering frames the display can't show).
- **Low:** 0.75 render scale, no MSAA/SSAO/volumetric fog, smaller shadow
  maps, fewer particles — use this if the Air gets hot or frames dip.
- **High:** full render scale, 4x MSAA, plus SSIL (indirect light) and SSR
  (screen-space reflections) and denser volumetric fog. Prettier; a fanless
  Air may throttle after a while, so Medium is the everyday pick.

Honest note: this is Godot Forward+, not Unreal Engine 5 — no Nanite, no
Lumen, no ray tracing. The 0.1.3 pass closes as much of the gap as the M2
allows with procedural textures, real lighting/shadows, and post effects.

### Walkthrough (spoiler-light)

- **Cells:** by the forge, on top of the crate stack (jump/climb), on the
  southeast crates, and in the southwest corner. You need 3 of 4.
- **Scrap:** scattered around the cave walls and corners — 7 available,
  4 needed.
- **Fuel:** on top of the barrels (east wall, west wall, south wall).
  2 of 3 needed.
- **The door** takes sustained flame up close. The **turrets** in the
  tunnel can be burned down, or sprinted past — Mark I armor helps, and
  there's a medkit on a tunnel crate.
- **Outside:** tech cores glow orange (on crates and around the valley);
  scrap is plentiful. Build Mark II, then Mark III, at the workshop bench
  east of the tunnel mouth.
- **Rings** are the glowing blue hoops in the sky west/north of the
  workshop. Fly through all three, then touch the beacon pad.
- Death respawns you at your checkpoint (cave, then workshop) with all
  progress and parts kept. Health regenerates after a few quiet seconds.

## How updates work (v0.1.4+)

No more manual zip downloads. The game updates itself:

1. On launch, the title screen quietly checks for a newer version
   (status line under the buttons; **CHECK FOR UPDATES** re-checks
   manually). Offline or no update hosted = it just says so and never
   blocks playing.
2. If a newer version exists, click **UPDATE**. The game downloads it
   (with a progress %), validates it, backs up your current version,
   and installs it over the project folder. If anything fails, your
   current version is restored untouched.
3. Click the restart button when prompted. In the Godot editor that
   quits the game — press **F5** again and you're on the new version.
   In an exported build it restarts itself.

Hosting: GitHub — the repo is
[Darkskull2071/Iron-man-game](https://github.com/Darkskull2071/Iron-man-game).
The game reads `updates/latest.json` from the repo's `main` branch
(`UPDATE_MANIFEST_URL` in `scripts/main.gd`), and the manifest's `url`
points at the repo's branch archive zip, so pushing a new version to
`main` publishes the update. Only `https://` links are accepted, and
downloads are capped at 50 MB.

## Exporting a standalone game

In Godot: **Project → Export…**, add a preset for your platform
(Windows / Linux / macOS), install the export templates when prompted
(one-time download), then **Export Project**. The included
`export_presets.cfg` has starter Windows and Linux presets.

## Project layout

```
iron-man-game/
├── project.godot        # Godot 4 project (v0.1.11, Forward+), input actions here
├── icon.svg             # Project icon
├── scenes/main.tscn     # Single scene; everything is built by the script
├── scripts/main.gd      # The whole game: world, player, HUD, quests
├── assets/kenney_b64/       # Real CC0 models (Kenney) + license files
├── export_presets.cfg   # Starter export presets
├── updates/latest.json  # Update manifest template (hosted copy is what the game reads)
└── README.md
```

## Credits — real assets (CC0)

Downloaded models, all **Creative Commons Zero (CC0)** by
[Kenney](https://kenney.nl) — free for personal/commercial use, credit
not required but happily given. License files ship in `assets/kenney_b64/`.

- **Space Kit** (https://kenney.nl/assets/space-kit): `turret_single`
  (tunnel turrets), `barrel` (fuel drums + fuel pickups),
  `machine_generator`, `desk_computerScreen` (bench monitors),
  `rock_crystals` (cave crystal clusters).
- **Survival Kit** (https://kenney.nl/assets/survival-kit): `chest`,
  `bedroll`, `box` (crates), `tool-hammer` (bench), `metal-panel`
  (scrap pickups), plus the shared `Textures/colormap.png`.

Everything else is procedural/original. No Marvel/Disney assets.

## Inspiration / references

Design reference only — all code and assets here are original:

- Mark I cave-suit background: https://mcueastereggs.com/articles/iron-man-mark-i-cave-box-of-scraps ,
  https://arcastral.com/blogs/heroes-news/iron-man-mark-1 ,
  https://www.stanwinstonschool.com/blog/iron-man-the-making-of-the-mark-i-cave-escape-suit
- Armor progression (Mark II icing, Mark III alloy): https://www.cbr.com/iron-man-every-mcu-armor-ranked/ ,
  https://en.wikipedia.org/wiki/Iron_Man's_armor_(Marvel_Cinematic_Universe)
- Godot 4 FPS controller patterns (CharacterBody3D + head pivot):
  https://kamera25.github.io/godot_recipes/4.x/g101/3d/101_3d_07/index.html

## Version 0.1.11 — the big one: player model, real assets, sound

- **Player model:** look down and you have a body — torso, arms, legs,
  boots. Plain dark clothes before the suit (skin forearms/hands),
  bulky grey scrap armor in Mark I, sleek silver Mark II, red/gold
  Mark III with chest reactor. Legs swing when you walk, arms
  counter-swing (or reach to the gauntlets when suited), and in
  flight the body leans and legs trail. Body casts sun/forge shadows;
  the flashlight ignores it so it never blacks out your beam.
  Recolors instantly on build/Q-cycle, same as gauntlets/HUD.
- **Red balls removed:** fuel and medkit pickups no longer wear big
  red glow spheres — they read as a real fuel drum and a medkit box
  with a soft light. The door warning lamp is a proper fixture with a
  small lens. Power cells keep their blue glow; cores glow smaller.
- **Real CC0 assets (Kenney):** tunnel turrets are now real models
  with tracking heads and muzzle flashes; fuel drums, a second
  generator, bench monitors, glowing crystal clusters, supply chest,
  bedroll, crates, bench hammer, and riveted scrap panels. ~230 KB
  total, delivered by the updater like everything else.
- **Sound pass:** cave water drips, positional forge-fire loop +
  crackles, generator hum, metal clanks on builds, suit-up servo,
  heavy Mark I footsteps, repulsor zap, flamethrower roar, thruster
  whoosh on takeoff, turret shots, and a door alarm.
- **Mark I escape polish:** warning lamp pulses once Mark I is
  online; burning the door kicks up smoke, sparks, and camera shake;
  when it drops, tunnel lamps turn red and the alarm sounds until
  you're out — then daylight flashes in your eyes.
- No guards yet (next update, maybe). HUD still starts at Mark II,
  no timer, menus/updater/quality tiers unchanged.

## Version 0.1.10 — menu cleanup

- Title screen centered properly (menus rebuilt on containers, so
  they center at any window size instead of clipping at the left).
- Removed the "BUILD MARK I. ESCAPE THE CAVE." subtitle, the story
  sentences, and the fan-made footer from the title screen.
- **MAIN MENU** button added to the pause, death, and win screens;
  it returns to the title screen with a fresh run ready behind START.
- Pause/death/win headings centered too. Gameplay unchanged.

## Version 0.1.9 — brand new cave, real sun

- The cave is rebuilt from scratch: workbench in the NW corner with
  the suit frame beside it, forge (hood, chimney, anvil) on the east
  wall, generator west, supply shelves and cot south, free-standing
  rock pillars, a stalagmite divider, uneven slab/rubble floor.
  Same quest: 3 cells -> reactor -> Mark I -> burn the door.
- **Real sunlight through a crack in the roof:** sun shadows stay on
  in the cave, rim rocks dapple the patch edge, dust motes drift in
  the beam, and volumetric fog gives it a god-ray. The fake shaft
  slab is gone.
- Lighting rebuilt as a system so it is moody, not pitch black (the
  v0.1.8 attempt removed the unshadowed sun flood that secretly lit
  the old cave and went black): ambient fill up, three warm bounce
  lights high in the cave, five hanging lamps brighter, forge and
  tunnel lamps up, exposure/auto-exposure lifted. The sun patch sits
  on top of that fill as a bright pool.
- Updates now host on GitHub (permanent address); the in-game updater
  reads the manifest from the repo.
- HUD still starts at Mark II, no timer, F2 quality tiers and the
  60 fps performance pass retained. Gameplay unchanged.

## Version 0.1.7 — visual fix + Mark II HUD

- Cave visual fix from screenshot testing: rock/floor are dark matte
  stone again (no chrome eggs, no ice-rink floor). Sky reflections off,
  dielectric specular cut, roughness texture near 1.0, gentler normal
  maps, darker rock albedo.
- Rock formations are now noise-displaced, flat-shaded facets sunk into
  the walls/ceiling; stalactites are thicker and anchored to the roof;
  pebbles use the same displaced rock mesh.
- Lighting/exposure retuned for a dark, moody cave: ambient way down,
  lamp/forge/shaft lights weaker with faster falloff, bloom threshold
  raised, volumetric fog thinned, auto-exposure capped so it stops
  pumping the cave up to daylight. Outside daylight unchanged in
  character. Gameplay unchanged.
- **HUD starts at Mark II:** no HUD with no suit or in Mark I — only a
  plain workbench prompt and brief fading hints. Equipping Mark II
  boots the HUD up (objective, health/power, inventory, reticle,
  quality); it stays for Mark III and hides again if you cycle back
  to Mark I.
- Removed the top-right running timer from the HUD entirely; elapsed
  time still shows on the win screen.
- **Performance pass (60 fps, same visuals):** rock blobs, stalactites,
  stalagmites, trees and contact shadows are instanced MultiMeshes
  instead of hundreds of individual draws; decor no longer casts into
  shadow maps (walls/crates/trees/workshop still do); the sun shadow
  map only renders outside the cave and the forge shadow only near it;
  pickup lights, dust and sparks gate by distance/zone; volumetric fog
  volume back to Godot's 64x64 default and the positional shadow atlas
  to 2048 on Medium (only forge + flashlight use it); triplanar
  materials skip the invisible roughness-texture samples; HUD/prompt
  text only updates on change. Medium render scale, MSAA, SSAO,
  volumetric fog, bloom and shadow softness are unchanged.

## Version 0.1.6 — script-error fixes

- Fixed script errors from testing: `directional_shadow_atlas_set_size()`
  now gets its required second argument, and the
  `positional_shadow_atlas_set_size()` calls (not present in the tested
  Godot build) were removed; shadow quality is unaffected.
- Full audit of every Godot API call in `scripts/main.gd` against the
  Godot 4.3/4.4/4.5 class reference (rendering, environment, particles,
  noise/image, materials, HTTP/ZIP updater, file access, input, UI).
- Gameplay and graphics unchanged.

## Version 0.1.5

- Fixed script error: `directional_shadow_atlas_set_size()` missing
  second argument.

## Version 0.1.4 — auto-updater

- Built-in auto-updater: checks for a new version on launch, downloads
  and installs it from the title screen (**UPDATE** button), with
  backup + automatic rollback if anything fails. See "How updates
  work" above.
- Friday hosts each version's zip + `latest.json` manifest for now;
  GitHub repo hosting planned later (one URL change in code).
- Gameplay and graphics unchanged from 0.1.3.

## Version 0.1.3 — graphics overhaul

- Switched renderer: GL Compatibility → **Forward+** (SSAO, volumetric fog,
  ACES tonemapping, bloom, auto-exposure, soft shadows).
- **Procedural textures** generated at startup (no external assets): cracked
  cave rock, riveted metal panels, scratched suit metal, wood planks,
  concrete, grass/dirt — with normal maps and roughness variation, applied
  triplanar on scenery so boxes stop looking like flat plastic.
- Organic cave: rock blobs, stalactites/stalagmites, pillars, rubble,
  pebble scatter, dust motes, forge sparks, light shafts, contact shadows.
- Outside: distant snow-capped mountains, drifting clouds, layered pines,
  grass tufts (MultiMesh), detailed workshop with emissive trim.
- Detailed first-person gauntlets (segments, fingers, glowing palm
  repulsor), articulated suit displays with glowing visor slits and reactor.
- Effects: flamethrower particle cone, impact sparks, repulsor trails,
  thruster particles, glow sprites on lamps/pickups/rings/beacon.
- Sleeker HUD panels, reticle crosshair, vignette, reactor-ring title screen.
- **F2 quality toggle** (Low/Medium/High), default Medium for M2 Air.
- Gameplay unchanged from 0.1.2.

## Version 0.1.2

- Removed the AI companion; guidance is now the neutral objective/hint HUD.
- Fullscreen retained from 0.1.1: starts fullscreen; **F11** or
  **Alt+Enter** toggles windowed.

## Version 0.1.1

- Fullscreen mode: starts fullscreen; **F11** or **Alt+Enter** toggles windowed.

First playable build: full cave → Mark I → escape → Mark II → Mark III →
flight course arc, pause/death/win screens.
Ideas for 0.2: guard patrols, a proper HUD visor for Mark II+, sound
design pass, gamepad support, and more Marks.

