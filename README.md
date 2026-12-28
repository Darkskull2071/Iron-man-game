# IRONCLAD // MARK VII

A fan-made 3D armored flight-combat demo for **Godot 4.8 (Forward+)**.

Suit up on the Aegis Spire rooftop pad, launch over a dense procedural city at golden hour, thread six sky gates, destroy two wings of hunter drones, then take down a **Dreadnought-class gunship** above the plaza as night falls. The game is inspired by the *Iron Man Open World Game (Demo) | Unreal Engine 5* video by **TK REBIRTH** ([reference](https://www.youtube.com/watch?v=8z3CRXMfS34)): high-speed armored flight, rooftop takeoff, glowing contrails, a dark-and-gold night suit, and a huge city beneath you.

Everything here is original code and procedurally generated art and audio. It is not affiliated with or endorsed by Marvel, Disney, or the reference video's creator.

---

## Run it

1. Install **Godot 4.8** (standard build, Forward+ renderer).
2. Open `project.godot` in Godot, or run from a terminal:

   ```bash
   godot --path . --editor        # open in the editor
   godot --path .                 # play the demo
   ```

The main scene is `scenes/main.tscn`.

---

## Controls

| Input | Action |
| --- | --- |
| `W` `A` `S` `D` / arrows | Fly forward, back, left, right (relative to your aim) |
| Mouse | Aim the camera and weapons |
| `Space` | Hold on the rooftop pad to launch; ascend in flight |
| `C` / `Ctrl` | Descend in flight |
| `Shift` | Afterburner (burns Arc Core energy for speed) |
| Left mouse | Twin repulsor blasts (hold to fire) |
| Right mouse | Homing swarm missiles (fires two; locks with your reticle) |
| `Q` (hold, then release) | Charge and fire the chest unibeam |
| `Esc` / `P` | Pause |
| `R` | Restart from the pause or results screen |
| `C` | Open the Flight Manual from the title or pause screen |
| `F11` | Toggle fullscreen |

---

## The mission

1. **Phase 01 - Ignition** - Start on the Aegis Spire landing pad. Hold `Space` to ignite the thrusters and take off.
2. **Phase 02 - Skyline Run** - Fly through six glowing sky gates. Passing near the centre of the active ring clears it and advances the course. The sky shifts toward dusk as you go.
3. **Phase 03 - Hunter Wing** - Eight hunter drones attack in two waves of four. They flash their eye before firing; strafe, use repulsors, and fire swarm missiles into the group.
4. **Final Phase - Dreadnought** - A Dreadnought gunship rises from the bay at night. Its hull takes reduced damage from repulsors: **aim for the glowing orange ventral core** on its underside to deal bonus damage. It fires flak bursts and homing missiles. At 50% hull it enters **Core Overdrive**, speeds up, and launches escort drones.
5. **Debrief** - Survive to see your time, score, repulsor accuracy, damage taken, and clearance rank (`S` to `D`).

Hull integrity repairs itself after five seconds out of damage. Arc Core energy powers the afterburner, unibeam, and regenerates while you are not draining it. Swarm missiles have a 2.4 second reload.

### HUD

- **Top left:** hull integrity, Arc Core energy, current phase, objective, and progress.
- **Top right:** mission clock, score, projected rank.
- **Bottom left:** tactical radar showing the active gate, drones, the gunship, and incoming missiles.
- **Bottom right:** speed, altitude, Mach, afterburner state, and core bar.
- **Bottom centre:** ability cards for repulsor, swarm missiles, and unibeam; radio subtitles and gate/progress banners appear above them.
- **Reticle:** target brackets appear on drones and on the gunship's core; the ring around the reticle fills while charging the unibeam.

---

## What is in the demo

- **Procedural city** (`scripts/world.gd`): more than 550 blocks with glass, concrete, and brick towers; six named landmark skyscrapers; a central plaza with a reflecting pool, light column, holo pylons, trees, and lamps; rooftop launch pad with signage and lights; suspension bridges; bay with freighters; far skyline, mountains, and a custom sky shader. Day-to-night lighting is driven by a single `night_amount` value.
- **PBR textures** (`scripts/pbr_textures.gd`, `assets/textures/`, `tools/gen_textures.js`): seven seamless texture sets generated in code (asphalt, concrete, brick, metal panel, brushed metal, plaza tiles, rock). Each set has an albedo map, a normal map, and a packed occlusion/roughness/metallic map. The building and ground shaders and the materials of the launch pad, plaza, bridges, mountains, suit, drones, and gunship all use them.
- **Armored flight suit** (`scripts/suit.gd`): built from primitives with animated flight pose, repulsor poses, unibeam charge/fire pose, palm/chest/back markers, thruster flames, arc reactor glow, and a red/gold daytime palette that blends into dark/gold stealth armor for the night fight.
- **Flight controller** (`scripts/player.gd`): third-person chase camera with collision avoidance, speed-based FOV, banking, crash handling, afterburner, hover, and twin contrail ribbons.
- **Weapons and combat** (`scripts/game.gd`): aim-assisted repulsor bolts, lock-on swarm missiles with AoE, hold-to-charge unibeam, hunter drones (`scripts/drone.gd`), and the Dreadnought boss (`scripts/gunship.gd`) with flak, homing missiles, escorts, and a death sequence.
- **Effects** (`scripts/fx.gd`, `shaders/`): additive glow sprites, shockwaves, tracers, sparks, smoke, debris, missiles, trails, and a multi-layer unibeam cylinder.
- **HUD and menus** (`scripts/hud.gd`, `scripts/hud_canvas.gd`): custom-drawn HUD and title art, mouse-driven buttons, pause screen, Flight Manual, victory and game over panels.
- **Audio** (`scripts/audio.gd`, `assets/audio/`): 22 WAV files generated by `tools/gen_audio.js` (repulsors, explosions, lock tones, alarms, thruster and beam loops, a 35-second music loop, UI sounds, and victory/game over stingers). No third-party recordings.

All meshes are Godot primitives or generated geometry, and all textures are generated by `tools/gen_textures.js`.

---

## Fonts and licenses

Fonts are bundled under the SIL Open Font License (license files are next to the fonts in `assets/fonts/`):

- **Orbitron** - headings, logo, ship labels
- **Rajdhani** - body copy, menu buttons, and numeric HUD readouts
- **Share Tech Mono** - technical labels

Audio was generated for this project with `tools/gen_audio.js` (run with Bun).
Textures were generated for this project with `tools/gen_textures.js` (run with Bun).

---

## Project layout

```
project.godot            Godot 4.8 project config
scenes/main.tscn         entry scene (single Node3D with scripts/game.gd)
scripts/
  game.gd                mission flow, weapons, projectiles, score, HUD queries
  player.gd              flight controller, chase camera, input, vitals
  suit.gd                procedural armor model, poses, materials
  pbr_textures.gd        cached PBR texture loader and material helpers
  world.gd               procedural city, launch pad, plaza, bridges, gates, sky/lighting
  drone.gd               hunter drone
  gunship.gd             Dreadnought gunship boss
  fx.gd                  effects: tracers, explosions, sparks, smoke, beam, trails
  trail.gd               ribbon trail mesh
  audio.gd               sound pools, loops, and music mixer
  hud.gd                 menus, overlays, radio queue, keyboard shortcuts
  hud_canvas.gd          custom-drawn HUD, reticle, radar, title art
shaders/                 sky, building, ground, water, glow, trail, beam shaders
assets/fonts/            OFL fonts + license files
assets/audio/            generated WAV sound effects and music loop
assets/textures/         generated PBR texture sets (albedo, normal, ORM) + import files
tools/gen_audio.js       reproducible audio generator
tools/gen_textures.js    reproducible PBR texture generator
tests/
  harness.tscn           automated play-through + screenshot scene
  harness.gd             flow checks and windowed capture script
updates/latest.json      version manifest (version, notes, source archive URL)
```

---

## Automated checks

The harness plays the mission from title to game over and checks state, gates, weapons, boss phases, restart, pause, and death:

```bash
# Logic-only run (fast, no window)
godot --headless --path . res://tests/harness.tscn -- --mode=flow

# Windowed run: same checks plus 17 screenshots
godot --path . res://tests/harness.tscn -- --mode=shots --out=/tmp/ironclad_shots
```

The harness locks keyboard input to itself while it runs. Use the normal game launch for hands-on play.

---

## Version

**0.2.1** - adds generated PBR textures (albedo, normal, and packed occlusion/roughness/metallic maps) to the city, streets, launch pad, plaza, bridges, mountains, suit, drones, and gunship. Built on 0.2.0, which replaced the earlier Mark I cave-escape demo with the IRONCLAD // MARK VII city flight-combat demo. See `updates/latest.json`.

## Disclaimer

This is a non-commercial fan project. It is not affiliated with Marvel, Disney, or TK REBIRTH. All code, models, effects, and audio in this repository were created for this project.
