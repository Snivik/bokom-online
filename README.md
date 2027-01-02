# Bokom Online (working name)

A multiplayer, free-roam winter driving game set at night in a snowbound Moscow and its suburbs. Arcade handling with a rally feel, built for macOS and Linux/SteamOS first, Windows after.

It grows out of [Bokom](docs/reference-bokom.md), a single-player browser drift game.

**Status:** three maps in one world, all in one free roam, alone or with up to 16 friends: races, a rally stage, a drift contest and an errand that begin at the roadside, and street racers to chase. The engine is Godot 4.8, and the game is in `game/`.

| Read | For |
|---|---|
| [docs/vision.md](docs/vision.md) | What the game is and is not |
| [docs/roadmap.md](docs/roadmap.md) | Milestones and what each must prove |
| [docs/decisions/](docs/decisions/) | Choices made, with the reasons |
| [docs/research/](docs/research/) | Facts gathered, with sources and dates |
| [docs/map-format.md](docs/map-format.md) | What a map is made of |
| [.claude/skills/build-map/](.claude/skills/build-map/SKILL.md) | How Claude builds a map of real streets from a route you draw: paste a map link and ask for it |
| [memory/MEMORY.md](memory/MEMORY.md) | Project memory for AI sessions |
| [CHANGELOG.md](CHANGELOG.md) | What is new in each version |
| [CREDITS.md](CREDITS.md) | Who made the car models, and their licences |

## Play

![Six Ladas on the start line of a race](docs/images/race-start.jpg)

Needs [Godot 4.8](https://godotengine.org/download), the standard one, and nothing else: everything is in this repository. On a Mac with Godot in Applications, from this folder:

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path game --import # once, and again after every pull
/Applications/Godot.app/Contents/MacOS/Godot --path game
```

The game opens with a short menu. Everything there is to do is out on the streets:

| | |
|---|---|
| **Free roam** | Three maps, picked on a map of the whole world: every highway that leads out of one takes you up there, and so does "Another map" in the pause menu. "Спальный район": 20 km of avenue, side streets, dacha lanes, garages and a dark forest road. "Покормить Серёгиных котанов": real streets between Улица 1905 года and Белорусский вокзал. "Рублёвка": a real ring of 20 km west of Moscow, with hills, forest, hairpins and motorcades. Snow piles up, wheels press it into tracks, junctions turn to ice, and packs of snow ploughs clear the main roads: slip through between two of them |
| **With friends** | Join a server, see who is on which map, drive around and race together, see [docs/multiplayer.md](docs/multiplayer.md) |

**At the roadside:** press M to see who stands where. The first time, the phone shows you the way to the nearest. Stop beside them and honk: the first one leads, others honk to join, and the leader starts. The streets stay open and full of traffic.

| Sign on the map | |
|---|---|
| Fire | **A race**, ten of them on three maps. The leader picks laps and cars, and computer drivers fill up the rest |
| Watch | **Rally stage** in "Спальный район": 4.7 km through the forest, the garages and the dachas against the clock, with every bend called out. With friends, one starts after the other |
| Tyre tracks | **Drift contest** in the supermarket car park there: 90 seconds. Long, fast slides score, lamp posts count double, and changing sides without straightening counts more. The tail may touch the snow, a nose in it takes the points back |
| Speech bubble | **Somebody asks for something**: feed Серёга's cats, 9 km there and back through real streets |

**Street racers:** in free roam a few locals race about, with their names above their cars. Honk near one and they take it up. Catch them, pass them, and then shake them off, because now they hunt you. Lose them for 12 seconds and they honk with respect. If they get away, it is over, until you meet them again.

While you drive one of these, the phone on the dashboard shows the way. Best results are kept on your computer.

**Another car:** stop, press Esc, choose "Car". Friends see it change.

![A bend on the rally stage, lit by a flare](docs/images/rally-stage.jpg)

![The town map with the race route](docs/images/town-map.jpg)

| Do | Keyboard | Gamepad |
|---|---|---|
| Drive, brake, reverse | W A S D or arrows | Triggers and left stick |
| Handbrake | Space | A or R1 |
| Heater warmer, cooler (off, low, high) | U, H | D-pad right, left |
| Wipers faster, slower | E, Q | D-pad up, down |
| Washer fluid | F | L1 |
| Horn | G | L3 |
| Look around | Mouse | Right stick |
| Map | M | Select / View |
| Back on the road (costs 6 seconds) | R | Y |
| Let the car drive itself, in free roam | 1, 2, 3 | |
| Stereo: next station or track, back | N, B | X |
| Stereo: on and off | O | B |
| Stereo: radio, cassette or your own music | C | |
| Music louder, quieter | =, - | |
| Sliders for the windows | Tab | |
| Recorder: if something flickers or stutters, once to start it and again right after you saw it | L | |
| Menu and pause, list of keys | Esc or P, T | Start / Menu |

These are the usual ones. **Settings > Controls**, in the main menu and in the pause menu, puts any of them on another key or gamepad button. Only Esc and Start always open the menu.

### Music

The stereo under the dashboard plays internet radio: Russian rap first, then phonk, dance, rock and synthwave. It shows the station, artist and title. **Settings > Sound** has a slider for the music and one for each kind of other sound.

- **Your own music:** put MP3, Ogg or WAV files into the folder that Settings > Sound > "Folder for my own music" opens, and press C until the stereo says МОЯ МУЗЫКА. File names like `Artist - Title.mp3` read best.
- **Your own stations:** put a `stations.json` like [game/music/stations.json](game/music/stations.json) into the same folder. They must send MP3.
- **Without internet** the stereo plays the music that comes with the game, or your own. There is none with the game yet, only a short tune.
- The stations are run by others and see your internet address, as they do when you open their site. Their music is not part of the game.

**Snowbanks:** go in nose first, or lean on one with the gas down, and you are stuck. Rock the car out: back, forward, back, with a light foot, because spinning wheels dig in. Or press R and wait until it is dug out. If a front wheel only brushes the snow, lift off and steer away at once. A tail that swings into a bank is pushed back and helps you round.

In free roam the car starts frozen over, and no heater setting is right for long:

| Heater | Windscreen | Side windows | Fog |
|---|---|---|---|
| Off | Freezes over in about 10 s | Freeze | Clears in seconds |
| Low | Thaws slowly, not at all above about 65 km/h | Never thaw | Builds up slowly |
| High | Thaws quickly | Thaw | Builds up in about 10 s |

At speed, ice grows where the wipers do not reach, even on high. Stand still with the heater on to clear it. Wipers keep falling snow and thrown slush off, but only where they reach.

![Parked cars under snow and traffic, seen from the pavement](docs/images/cars-outside.jpg)

## Share a build

```bash
tools/build.sh windows
```

```bash
tools/build.sh mac
```

`tools/build.sh linux` makes one for Linux. Each makes an archive in `builds/`, with the version in its name, with the game, a readme for players, the credits and all licences. The game in it opens on the world map, where one picks where to drive; Esc leads to the menu. They need Godot's export templates of the same version (in Godot: Editor > Manage Export Templates). Share them for free only, and always with the credits inside. The phone number on the dashboard card is part of the builds.

The Mac build is for Apple silicon only.

Neither build is signed with a paid certificate, so Windows and macOS both warn on the first start. The readme in the zip tells players what to do.

## Checks

Runs every test side by side in a few seconds (needs Node and Godot):

```bash
tools/test.sh
```

`tools/pictures.sh` photographs the game, for judging the look. `game/tests/clear_road.gd` checks that nothing stands on a road, and needs a window.
