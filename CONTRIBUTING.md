# Contributing

Bug reports, packages, vehicles, jokes and fixes are all welcome.

**A good bug report** says what you did, what happened, and your browser and graphics card. Press F3 in the game for a line of timings worth pasting. If a delivery went wrong in an interesting way, open the replay with Y, save it and attach it.

**The easiest first change** is a row in `content/`. A package, a customer or an event needs no engine work. Add it at the end of its file, see the notes in [contracts](docs/contracts.md#codes), and run:

```sh
npm run setup      # once
npm run content && npm run core && npm test
```

Commit the regenerated files along with your change. The checks rebuild them and compare.

**Before a larger change**, open an issue. Say what the player will notice.

## House rules

- The game is decided in `core/`. The page may show a rule, never make one.
- Nothing may stall, corrupt a save, or fail a contract without warning and a chance to recover.
- Failing should be funny. If a failure is only annoying, it is a bug.
- Words are short and dry. People in the game can be ridiculous, but never because of who they are.
- Only add sounds, music, pictures and models that you made, and that you agree to share under CC BY 4.0. Code goes in under MIT.
- `core/` has no `unsafe`, no imports and no dependencies. The page has no runtime dependencies either.

## Checks

`npm test` runs the simulation tests, the type check and the browser tests. The browser tests want Chrome and a graphics card. `SOFT=1 npm test` draws in software instead, which is slow. `npm run bench` prints how long a step takes in several situations.
