# Playing together

Built on 2026-12-25 and tested with 8 pretend players on one Mac. Not yet tried between real people, on Linux or over the real internet.

## What a player does
**With friends** in the menu lists the open servers. Choose one, type an address, or open a server on your own computer for friends in the same network. Whoever has been on a server longest can pick another map from the pause menu, and everybody comes along. Only cars are shared: where they are and how they move. Glass, heater, radio and weather stay on each computer.

## The parts
| Part | Where | Does |
|---|---|---|
| Lobby | `lobby/lobby.mjs` | The list of servers. Node, no packages, HTTP on port 24650. Servers call every 10 s and vanish after 35 s of silence |
| Server | `game/net/host.gd` | The game itself started with `--serve`: no picture. Relays the cars, owns the traffic. Port 24640, UDP and TCP |
| Player | `game/net/online.gd` | Joins, keeps the server's clock, sends the own car 30 times a second |
| Others | `game/net/friend.gd`, `guess.gd` | Shows friends where they are *now*, worked out from news that is a little old |
| Traffic | `game/net/shared_traffic.gd` | Shows the server's cars in place of the own ones |
| Line | `game/net/link.gd` | UDP first. If nothing comes through in 4 s, a web socket on the same port number, and so on in turn |
| Words | `game/net/wire.gd` | Every message as bytes. Raise `PROTOCOL` when one changes |

## Rules that hold it together
- Each computer drives its own car, so steering never waits for the server. In a crash each side works out only its own car.
- Both must have the same map. `Wire.chart_of` is a fingerprint of the map's files; a player with other files is told to update. So changing a map means new packages for all *and* a new server.
- What comes from others is never trusted: sizes, numbers and names are checked in `wire.gd`, and the server drops who sends too much.
- The clock comes from the quickest answers (`net_clock.gd`). Never add up frame times instead: a slow computer would fall behind.
- When news arrives, `Guess` must compare both places at the same moment. Comparing with the next one showed everybody 0.6 m behind at 72 km/h.

## Try it on one computer
```bash
node lobby/lobby.mjs
```
```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path game -- --serve --map=cats --name="Test" --lobby=http://127.0.0.1:24650
```
```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path game -s res://tests/bots.gd -- --to=127.0.0.1 --bots=6 --seconds=300
```
Then start the game and look under **With friends**. `node tools/bad_line.mjs 25000 24640 60 15 0.02` puts a bad line in between: join `127.0.0.1:25000`.

## Put a server on the internet
Needs a Debian 12 or Ubuntu 24.04 computer (x86-64, 1 GB of free memory) that you can reach by SSH. To install or update:
```bash
tools/deploy_server.sh root@ADDRESS --name="Котаны" --map=cats --players=8
```
Check that data arrives in Russia and the UAE:
```bash
python3 tools/reach.py ADDRESS 24650 /servers
```
Then set `HOME` in `game/net/lobby.gd` to `http://ADDRESS:24650` and build new packages. Anyone who has the address can see the list and join.

Where to rent: [research/hosting-2026-12.md](research/hosting-2026-12.md).

## Measured (2026-12-25, M5 Pro)
| | |
|---|---|
| Server with 8 players | 430 MB, 7% of one processor core, 50 KB/s out |
| Each player | 7 KB/s in, 0.7 KB/s out |
| 8 players, 128 ms there and back, 2% lost, UDP | Others move at most 0.08 m unevenly in a frame |
| The same with 5% lost | At most 0.23 m |
| The same by web socket, 1% held up | At most 0.10 m |
| 6 friends nearby in the real game | 79 fps in place of 83 |

A rented processor core is several times slower than this Mac's, so expect 20 to 40% there. That is a guess until a server runs.

## Not there yet
Races together, damage, police, voice. Voice chat would be a problem of its own in the UAE, which restricts internet calls.
