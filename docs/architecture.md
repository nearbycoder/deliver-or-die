# How it works

The game is a simulation that knows nothing about browsers, and a page that knows nothing about the rules.

```
content/*.txt ──tools/content.mjs──▶ core/kit/tables.blood ─┐
bloodshot/*.blood ─tools/kit.sh─▶ GLB ─tools/pack.mjs─▶ kit │
                                                            ▼
keyboard, pad, touch ─▶ Input (32 bytes) ─▶ core/ in Blood ─▶ core.wasm (0.5 MB, no imports)
                                                │
      instances, 80 bytes each ─────────────────┼─▶ web/src/gpu.ts, shaders/   WebGPU
      heads-up numbers, notes ──────────────────┼─▶ web/src/hud.ts, menu.ts
      sounds ───────────────────────────────────┴─▶ web/src/audio.ts
```

## The core

`core/` is one Blood package that compiles to a WebAssembly module with no imports. The page allocates one block of memory, hands it to `dd_init`, and calls:

| Call | What it does |
|---|---|
| `dd_step(world)` | advances exactly 1/60 s using the input block |
| `dd_draw(world, alpha, dt)` | poses everything between the last two steps and writes the instance list |
| `dd_tell(world, table)` | copies a table of numbers for menus: offers, progress, staff, vehicles |
| `dd_deed(world, act, a, b)` | a player's decision: buy, hire, accept, start a mode. Returns 0 if the rules say no |
| `dd_save`, `dd_load`, `dd_away` | progress out and in, and time spent away |
| `dd_custom`, `dd_event`, `dd_tune` | editor contracts, events, and difficulty and comfort settings |

The step is fixed and uses no clock, no outside randomness and no host maths, so the same inputs always make the same city. `tests/saves.test.mjs` holds it to that.

| File | Owns |
|---|---|
| `engine/math`, `engine/physics` | vectors, quaternions, noise; rigid boxes, contacts, joints, rays, a spatial grid |
| `world/terrain`, `world/city` | height field, water, district plan, streets, buildings, props, the static instance list |
| `world/traffic`, `world/sky` | cars, buses, pedestrians, animals; time of day, weather, events |
| `game/hero`, `game/pose` | movement states; the skeleton, two-bone limbs, hands on cargo, feet on slopes |
| `game/cargo`, `game/ride` | packages; vehicles |
| `game/jobs`, `game/biz` | contracts, reviews, modes; staff, hubs, machines, rivals |
| `game/save`, `game/draw`, `game/main` | save tape; instances; the order of a step and every export |

Distant life is cheap by design. Cars and pedestrians follow lanes until they are near enough to matter. The company is arithmetic, not agents, so eight hours away costs one call.

## The page

`web/src/main.ts` keeps the 60 Hz clock and connects the parts. It never changes rules: if a number in a menu matters to the game, it came from `dd_tell`.

**Rendering.** The core writes a list of instances. A compute pass tests each against the camera and the two shadow cascades, picks one of four levels of detail, and fills indirect draw arguments, so the processor's work barely depends on how much city is in view. Buildings are drawn once for depth alone, so hidden walls cost next to nothing, and the scene is then drawn forward with multisampling, followed by ambient occlusion, haze, bloom, depth of field, motion blur and tone mapping. If the graphics card falls behind, resolution drops before frame rate does.

There are no image textures for materials. Brick, windows, rooms, shop shelves, asphalt and posters are computed from position in `shaders/scene.wgsl` and `shaders/ground.wgsl`, and skin, cloth, fur, metal, stone and card in `shaders/material.wgsl`. They give a height as well as a colour, and are bent into relief from the height's screen derivatives. When a pattern becomes smaller than a pixel it fades to its average so it cannot sparkle. Two maps are made once at start-up: tiling cloud noise, and the height of every roof seen from above. The roof map tells any point how much sky it can see, which is what puts streets in soft shade. Grass (`shaders/grass.wgsl`) has no stored geometry: blades are placed around the camera from their index and hidden wherever the ground is not lawn.

Light is gathered in one function, `shade` in `shaders/common.wgsl`, from a small description of the surface: colour, roughness, metal, relief, and how much light leaks through from behind. Skin, leaves and wax use the last one, with the thickness that was baked into the model.

Still water and wet floors get a real second view. When one is in sight, the scene is drawn again from below the surface at a reduced size and with every shortcut, then blurred by roughness when it is read. Glass and car paint look for their reflection in the previous frame instead, and fall back to a painted skyline. Both are skipped when nothing nearby can show them.

Haze (`shaders/vol.wgsl`) walks a ray from the eye through the air at a third of the resolution and asks the shadow map at each step whether the sun gets there. Street lamps and neon add to it at night.

**Sound.** `audio.ts` synthesises every effect and plays the songs in `songs.ts` one note at a time, adding layers as things get tense.

**Saves.** `store.ts` keeps three slots in the browser, each with three rolling backups. The core's tape has a version and a checksum. A damaged save is refused and the next backup is tried.

**Replays.** `replay.ts` keeps the last few seconds of instance lists. A saved replay is those lists, compressed.

**Offline.** `web/sw.js` stores one complete release at a time, named by a fingerprint of its files.

## What is not there

There is no streaming of districts. The whole city is about 26,000 instances of shared models in 7 MB of memory, so it is built at once and culled on the graphics card. There is no server.

## Looking inside

Run `npm run dev` and open `http://localhost:5173/lab.html`. It shows one canvas, with `lab.core`, `lab.r` and `lab.step(60)` in the console. In the game, F3 shows timings, and `dod` in the console holds the running parts.
