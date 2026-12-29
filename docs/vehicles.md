# Vehicles

A vehicle is one row in `content/rides.txt`:

```
Rusty Bicycle | bicycle | bike | 0 | 1 | 9 | 4.2 | 6 | 16 | 25 | .55 | b5651d | 8a4a22 | Two wheels, one brake, no regrets.
name          | model   | kind | price | level | top speed m/s | acceleration | grip | own kg | cargo kg | stability | colour | colour | blurb
```

After editing, run `npm run content && npm run core && npm test`. The tests call, mount, drive and leave every vehicle in the file.

## How they move

`core/game/ride.blood` treats every vehicle as one rigid body on up to six spring wheels. Each wheel casts a ray down, pushes back with spring and damper, and has a limited amount of grip to spend on driving, braking and turning. Load is real mass: a van full of anvils brakes like one.

`kind` picks the behaviour on top of that:

| Kind | Character |
|---|---|
| `board`, `skates`, `scooter`, `bike`, `moto` | balance and lean, hop on Jump, throw you off if they end up sideways |
| `cart` | you push it, on foot |
| `car`, `bot` | four wheels and forgiveness |
| `boat`, `amphib`, `hover` | float; `amphib` drives too, `hover` ignores the difference |
| `drone`, `jet`, `glider`, `plane` | fly by velocity, skim over ground and water |

Wheel positions, solid shapes, the seat and the cargo deck are set per model in `summon`. If your vehicle uses a new model, add a branch there. Models it does not recognise get wheels at the corners of their bounding box, which works surprisingly often.

## The workshop

`content/parts.txt` has eight slots: chassis, motor, wheels, suspension, cargo, stabiliser, gadget and decoration, with 26 parts in each. A part is a name and six percentages: speed, acceleration, grip, mass, cargo, stability. They add up. Every strong part should cost something, usually mass or balance.

A build is shared as a nine-character blueprint: one per slot and a check character.

## Pictures

`node tools/thumbs.mjs` photographs every package and vehicle with the game's renderer. `node tools/thumbs.mjs 43 45` retakes only vehicles 43 and 44.
