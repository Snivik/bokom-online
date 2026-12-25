# Models: what exists, what is missing, who builds it

## The catalogue

| walk says | seen at | how often | how near | have / bend / missing | name and options | done |
|---|---|---|---|---|---|---|
| bright green sheet fence, 2.2 m | Б. Декабрьская L 84-186 m | 100 m | 4 m | have | `edge: green_sheet` | |
| cream pillars with an iron grille | Макеева L | 250 m | 3 m | bend | `edge: cemetery`, `tall`; caps are flat, should be pyramids | |
| stepped tower with a needle | axis of the avenue | once, **key** | from 2 km to 30 m | missing | 128 m high, sketch below | |

Bend before you build: most "missing" things turn out to be a colour, a size or an option of something. The options of a thing are the `o.get(...)` lines of its function in `game/town/kit/`.

Before anything new is modelled, ask whether one could tell at 50 km/h, at night, through a wet windscreen. If not, take what exists.

Downloaded models: only with a licence that allows it, noted in `CREDITS.md`, and after the user has agreed to the download (what, from where, how big).

## Briefing the builders

- One family for each builder, at most five at once. Give everybody a copy of the game: `git worktree add` or `cp -Rc game <copy>/game`. Never the user's folder.
- Fill in `assets/brief.md` once and give it to all, then to each only their list. They cannot see your frames. Give them the lines from `walk.md` with measurements, and a sketch for shapes.
- They write new files in `town/kit/` only, so that taking over is copying.
- Each has a `demo()` street and looks at it: `tools/pictures.sh kits <kit> [shot,shot]` from their copy. Three rounds at least. A builder who reports without having looked at pictures is not done.
- Their windows spoil frame-rate measurements and annoy a player. While somebody plays they build and read code, and take pictures afterwards.
- A builder's report is not proof. Open the sheet yourself.

## Taking over

1. Copy the new files into a test copy, not into the folder being played.
2. `Godot --headless --path game --import`, and read the output. Godot ends with code 0 in spite of script errors.
3. Add the kind to the lists that `stage.gd`, `stock.gd` and the dresser use (`demo()`, `KINDS`), and tell `Town.taken` what ground it covers. A kind that does not say so will be built over. For a big house that is its real outline, steps and eaves below 4.5 m included, not the rectangle around it: a lane may run close past a slanting corner.
4. Run `tools/test.sh`, look at the thing in its place on the map, then bring it over.

## What a model must keep to

These are in the brief, with the reason here:

| Limit | Because |
|---|---|
| repeated things through `town.scatter` with a sensible `seen_from` | 5 km of street are thousands of copies; one draw call for each kills the frame rate |
| `seen_from` beyond where the haze hides it, or a soft fade | things that pop up in plain sight were on the owner's list |
| no shadow on what is small or far | shadows cost more than the picture itself |
| at most one real light, glow for the rest | the night has hundreds of lamps |
| closed below, feet on the ground, tolerant of a slope | a petrol station floated, signs sank |
| nothing random without a fixed seed | everybody online must see the same town |
| words invented or generic, real only for streets, directions and metro | the game is shared |
