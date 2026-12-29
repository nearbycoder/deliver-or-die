# Contracts

A contract is a situation, a twist, a package, a customer and two addresses. The generator in `core/game/jobs.blood` picks a situation you have the level for, a package that suits it, someone who would want it, and stops at a sensible distance. The clock and the pay follow from distance, weight, fragility and twist.

- `content/scenarios.txt`: 24 situations. Which package traits fit, a weight limit, a level, the kind of address, and one line of brief.
- `content/twists.txt`: 24 twists. An effect, a pay multiplier and a line. The effects are in `jobs.blood` and `cargo.blood`.
- `content/customers.txt`: who they are, which district, and what they are like. `archetypes.txt` decides what each type cares about and how they complain.
- `content/events.txt`: things that happen to the city, with a kind, a district and a warning headline. Every event warns first.

## Reviews

Stars start from how much of the contract you kept: time, condition, temperature, liquid. Then the customer's taste weighs in. Some want speed, some want care, some want a show. They remember you: regulars who had a good time ask again and tip better.

## Codes

A contract fits in thirteen characters, like `F36R-E0501-Y30P`. It is 55 bits of choices and a 10-bit check, in an alphabet without I, L, O and U. The code is in `web/src/codes.ts`. A link with `play/?contract=CODE` offers it to whoever opens it.

Codes store positions in the content tables. **Add new rows at the end** of `packages.txt`, `customers.txt`, `scenarios.txt` and `twists.txt`, so that old codes keep their meaning. The same goes for anything a save refers to: vehicles, upgrades, achievements and parts.
