# Models and materials

Every model is a Blood function in `bloodshot/courierkit/`, built from [Bloodshot](https://github.com/anomalyco/bloodshot)'s solids: rounded boxes, lathes, sweeps, smooth unions and cuts. Car bodies are lofted through cross-sections in `coach.blood`, and foliage is leaf clusters in `green.blood`.

```sh
bash tools/setup.sh --models   # once: Bloodshot at the pinned commit, and wgpu
npm run assets                 # build, export one GLB, pack it
```

1. `main.blood` lists every model by name with `one(...)`, or `two(...)`, and `bake.blood` works out how much sky and how much solid lies around every vertex. `two(...)` is for foliage, which brings a distant version drawn by hand, because reducing loose leaves leaves gaps.
2. Bloodshot exports `assets/generated/courierkit.glb`, a standard file you can open in Blender. It is attached to each release rather than kept in Git.
3. `tools/pack.mjs` turns it into `kit.bin`: 16-byte vertices, 16-bit indices, sorted for the graphics card, stored as small differences and compressed. It also makes three lighter versions for the distance with `tools/lod.mjs`, which turns rods and bricks into plain boxes, thins leaves, and folds everything else together edge by edge. It checks bounds, normals and counts, and stops if something is missing.
4. The core refers to models by constants in `core/kit/ids.blood`, which the packer writes.

## Conventions

- One unit is one metre. Y is up. Vehicles and people face -Z.
- Packages are centred on their middle. Everything else stands on y = 0.
- Each vertex carries a paint slot and baked occlusion, stored in its texture coordinates. `lib.blood` lists the sixteen slots. The first two take the colours an instance brings along, so one van model makes every van.
- Surface detail such as brick, wood, cloth and asphalt is computed in `shaders/scene.wgsl`, and skin, fabric, metal, stone and card in `shaders/material.wgsl`. `clay.blood` has the shapes that are blended and dented rather than assembled.
- Collision shapes are written by hand in the core, as a few boxes. They are simpler than the model on purpose.

## Films

`tools/cinema.mjs` stages shots with the real game and renders them frame by frame. `tools/score.mjs` records a song from the synthesiser, and `tools/trailer.mjs` cuts both to the beat with captions. Nothing in the trailer was made outside the game.
