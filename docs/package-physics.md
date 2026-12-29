# Package physics

This is the part the rest of the game exists for. The code is `core/game/cargo.blood`, on top of `core/engine/physics.blood`.

## What a package knows

| | Changed by | Seen as |
|---|---|---|
| condition | hits harder than its fragility allows, falls, water, being hugged by a truck | dents and tears in the model, the bar on screen, the review |
| temperature | time, rain, sun, thermal upgrades | steam, dripping, an ice swan getting smaller |
| fill | tipping beyond what the level allows, sudden stops | liquid sloshing in the model, puddles |
| balance | mass, shape, a high centre of mass, whatever is stacked on it | wobble |
| mood | being alive | wandering, bouncing, floating off |

Packages are rigid boxes in the same solver as vehicles and loose street furniture. There is no separate "carried" rule that keeps them safe: what you hold is pulled to your hands by springs, and a stack is held only by friction, your posture and good intentions.

## Carrying

Hands follow the package, not the other way round. Weight slows you down, lengthens turns and shortens jumps. Small things go in one hand, and can be thrown. Tall stacks sway against your acceleration. If the spring to your hands stretches too far, you have dropped it.

On a vehicle, cargo inside the deck is tied down by joints that can break. Straps are an upgrade.

## Liquid

The fluid is a tilting plane, not particles. It has a level and two slopes that chase the acceleration of the container with a spring, so it lags, overshoots and settles. What goes over the rim is gone. It costs almost nothing, and it makes a coffee frightening.

## Damage

Each contact reports its impulse. Impulse divided by mass is a speed change. Above a threshold set by the fragility column, the excess comes off the condition, softened by the difficulty setting and padding upgrades. The shader bends the model along with it.

## Adding one

```
Actually Ming Vase | vase | 2f6fd0 | f4d36b | 1.2 | 6 | .95 | UWD | 190
name               | model | colour | colour | scale | kg | fragility 0 to 1 | traits | base pay
```

Traits are listed at the top of `content/packages.txt`: `L` liquid, `H` hot, `C` cold, `U` keep upright, `W` top heavy, `A` alive, `B` bouncy, `V` floats, `G` changes weight, `R` round, `N` noisy, `E` escapes, `Z` slippery, `S` stack, `D` pays double if perfect. Combine them. Hot, liquid and slippery is a classic.

Then `npm run content && npm run core && npm test`. The tests drop every package in the file and complain if one hurts itself, vanishes or sinks.
