# Deliver or Die

[![A city at dusk with the title Deliver or Die](web/public/media/card.jpg)](https://nearbycoder.github.io/deliver-or-die/)

You are an underpaid courier with a rusty bicycle. The city wants a piano on a rooftop by four.

**[Play it now](https://nearbycoder.github.io/deliver-or-die/play/)**, free and without an account, or [look around first](https://nearbycoder.github.io/deliver-or-die/).

Deliver or Die is a third-person open-city delivery game for the browser. Packages have weight, balance, temperature, liquid and opinions. You get them there by running, vaulting, climbing, wall running, grappling and gliding, or in one of 52 vehicles, one of which is a bathtub. Then you hire other people to do it.

- Ten connected districts, day and night, weather, traffic, and 52 kinds of trouble
- 150 packages that spill, melt, dent, wobble, escape or float away
- 576 combinations of situation and twist, before packages, customers and addresses
- 48 moves, 52 vehicles, a workshop with 208 parts, 312 upgrade levels
- A company to run: staff, hubs, machines, five rivals, and a second career
- Career and eight other modes, a contract editor with short share codes, 226 achievements
- Replays, photo mode, and optional audience votes, switched off until you ask

It needs WebGPU: a current Chrome or Edge, Safari 26, or Firefox 141 and later on most computers.

## Run it on your computer

You need [Node.js](https://nodejs.org/) 22 or later.

```sh
git clone https://github.com/nearbycoder/deliver-or-die.git
cd deliver-or-die
npm ci
npm run dev        # http://localhost:5173/
```

The compiled simulation and models are in the repository, so this is enough to work on the page, the renderer, the sound and the website. To change the simulation or its content:

```sh
npm run setup              # fetches the pinned Blood compiler and WASI SDK into .tools/
npm run content            # after editing content/*.txt
npm run core               # compiles core/ to WebAssembly, about 5 seconds
```

To change the models, run `bash tools/setup.sh --models` once, then `npm run assets`. See the [asset guide](docs/assets.md).

```sh
npm test                   # simulation tests, type check, browser tests
npm run bench              # time per simulated frame
```

## Find your way around

| | |
|---|---|
| `core/` | the whole game, in Blood: physics, city, courier, vehicles, packages, contracts, company, saves |
| `content/` | packages, vehicles, customers, events, upgrades and the rest, as plain text tables |
| `bloodshot/` | the model workshop, in Blood on Bloodshot |
| `shaders/`, `web/src/gpu.ts` | the WebGPU renderer |
| `web/` | the game page, the website, sound, controls and saves |
| `tools/`, `tests/`, `benchmarks/` | builds, films, checks and timings |

- [How it works](docs/architecture.md)
- [Vehicles](docs/vehicles.md), [package physics](docs/package-physics.md), [contracts](docs/contracts.md), [models](docs/assets.md)
- [Contributing](CONTRIBUTING.md), [roadmap](ROADMAP.md), [changelog](CHANGELOG.md)

## Licence

Code is MIT. Models, music, words and pictures are CC BY 4.0. Details in [CREDITS.md](CREDITS.md).
