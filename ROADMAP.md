# Roadmap

## Not built yet

1. **Couriers together.** Two to four players in one city, carrying the same sofa. The simulation is deterministic and takes its input as one small block per step, which was chosen with this in mind. It still needs more than one courier in `core/game/world.blood`, a connection service, and a fair answer to late input.
2. **Shared boards.** A place to browse contract codes, and one worldwide table for the daily delivery. Both need a server and a way to reject invented scores. The replayable simulation can check a run, if the inputs are recorded.
3. **Saves that travel.** Optional sync between computers. Until then, export and import from Settings.
4. **Compressed models.** The model library is 2.7 MB and loads whole. Splitting it by district would start the game sooner on slow lines.

## Would make it better

- More interiors. Today the city is streets, roofs, balconies, scaffolds and the Underline.
- Longer career. The opening, middle and company stages are in place, but how many hours it holds has not been measured with real players.
- Tuning on more graphics cards and phones.
- Translations. All words the player reads about the world are already in `content/`; the menus are not.

If you want one of these, open an issue before starting so two people do not build it twice.
