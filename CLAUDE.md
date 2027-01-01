# Working on this project

This is a long-running game project worked on across many sessions. Assume you remember nothing: the repo is the memory.

@memory/MEMORY.md

## At the start of a session
1. Read `docs/roadmap.md` for the current milestone.
2. Read the decisions in `docs/decisions/` that touch your task. Do not reopen an Accepted decision unless the owner asks or new facts break it.

## A new map, or a place that looks wrong
Use the skill `build-map` (`.claude/skills/build-map/SKILL.md`). It holds the way of working and what went wrong the first time. `docs/map-format.md` explains the files.

## A new car, or a car that looks, sounds or drives wrong
Use the skill `build-car` (`.claude/skills/build-car/SKILL.md`). It goes from a name through photos and the owner's picks in a wizard to a model of our own. Look into `docs/cars/<id>/` first: the car may be half finished.

## Before you finish
- A choice that would be costly to reverse gets a numbered file in `docs/decisions/`. Mark it Proposed until the owner agrees, then Accepted.
- Facts looked up go in `docs/research/` with the source link and the date checked. Say what could not be verified.
- Preferences, corrections and surprises go in `memory/`, one fact per file, with a line in `memory/MEMORY.md`. Update an existing file rather than adding a duplicate, and delete what turns out wrong.
- Update the status in `docs/roadmap.md`.
- Run `tools/test.sh`. For anything visible, take pictures with `tools/pictures.sh` and look at them.

## Rules for the code
- The game is a Godot 4.8 project in `game/`. Read `docs/how-it-works.md` before changing it.
- If Godot lacks something, build it. Keep reusable parts free of game code so they can be contributed back. Publish nothing without the owner's yes.

## Rules for the game
- Every gameplay feature works in multiplayer from its first version. Single player is a local server with one player.
- The night atmosphere comes first. Judge visual work by looking at it in motion from the driver's seat, not from a feature list.
- Fun beats realism.
- Test on macOS and Linux/SteamOS. Windows comes last.
