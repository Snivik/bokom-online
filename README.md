# Bokom Online (working name)

A multiplayer, free-roam winter driving game set at night in a snowbound Moscow and its suburbs. Arcade handling with a rally feel, built for macOS and Linux/SteamOS first, Windows after.

It grows out of [Bokom](docs/reference-bokom.md), a single-player browser drift game.

**Status:** milestone 0 is approved by the owner. Its street can be driven in a VAZ-2105, among real car models. Next is milestone 1. The engine is Godot 4.8, and the game is in `game/`.

| Read | For |
|---|---|
| [docs/vision.md](docs/vision.md) | What the game is and is not |
| [docs/roadmap.md](docs/roadmap.md) | Milestones and what each must prove |
| [docs/decisions/](docs/decisions/) | Choices made, with the reasons |
| [docs/research/](docs/research/) | Facts gathered, with sources and dates |
| [memory/MEMORY.md](memory/MEMORY.md) | Project memory for AI sessions |
| [CREDITS.md](CREDITS.md) | Who made the car models, and their licences |

## Night drive

![Behind a Lada on the night street, from the driver's seat](docs/images/behind-a-lada.jpg)

Needs [Godot 4.8](https://godotengine.org/download). On a Mac with Godot in Applications, from this folder:

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path game
```

| Do | Keyboard | Gamepad |
|---|---|---|
| Drive, brake, reverse | W A S D or arrows | Triggers and left stick |
| Handbrake | Space | A or right bumper |
| Heater: off, low, high | H | X |
| Wipers slower, faster | Q, E | D-pad down, up |
| Look around | Mouse | Right stick |
| Back on the road | R | Y |
| Let the car drive itself | 1, 2, 3 | |
| Pause, hide text, quit | P, T, Esc | |

The car starts frozen over, and no heater setting is right for long:

| Heater | Windscreen | Side windows | Fog |
|---|---|---|---|
| Off | Freezes over in about 10 s | Freeze | Clears in seconds |
| Low | Thaws slowly, not at all above about 65 km/h | Never thaw | Builds up slowly |
| High | Thaws quickly | Thaw | Builds up in about 10 s |

At speed, ice grows where the wipers do not reach, even on high. Stand still with the heater on to clear it. Wipers keep falling snow and thrown slush off, but only where they reach.

![Parked cars under snow and traffic, seen from the pavement](docs/images/cars-outside.jpg)

## Checks

Runs every test side by side in a few seconds (needs Node and Godot):

```bash
tools/test.sh
```

`tools/pictures.sh` photographs a scripted drive, for judging the look.
