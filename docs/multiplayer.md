# Playing together

Built on 2026-12-25. A server runs in Frankfurt at `45.151.74.128` (EDIS, Debian 13, one core, 4 GB), rented by the owner, called "Котаны". **Since 2027-01-01 it runs version 0.0.2 (protocol 4)** with all three maps and room for 16. Tested there with 16 pretend players. Not yet tried between real people.

## What a player does
**With friends** in the menu lists the open servers. Choose one, type an address, or open a server on your own computer for friends in the same network. The world map then shows how many people are on which map, and you pick where to come down. You move to another map by highway or from the pause menu, and only you: the others stay where they are. Races are gathered at the roadside, alone and with friends alike ([how it works](how-it-works.md#gatherings-and-races)). Only cars are shared: where they are, how they move, how their engines turn, their horns and indicators, and what hangs from their mirror. Glass, heater, radio and weather stay on each computer.

## The parts
| Part | Where | Does |
|---|---|---|
| Lobby | `lobby/lobby.mjs` | The list of servers. Node, no packages, HTTP on port 24650. Servers call every 10 s and vanish after 35 s of silence |
| Server | `game/net/host.gd` | The game itself started with `--serve`: no picture. Lines, names, and who is on which map. Port 24640, UDP and TCP |
| One map of it | `game/net/room.gd` | Relays the cars of those who are there, owns traffic, racers, snow, gatherings and races. Rests while nobody is there |
| Alone | `Host.own(plan)` | The same server inside the game, with one room and no line (`Link.call_here`) |
| Player | `game/net/online.gd` | Joins, keeps the server's clock, sends the own car 30 times a second |
| Others | `game/net/friend.gd`, `guess.gd` | Shows friends where they are *now*, worked out from news that is a little old |
| Traffic | `game/net/shared_traffic.gd` | Shows the server's cars in place of the own ones, motorcades and snow ploughs too |
| Street racers | `game/net/shared_racers.gd` | Shows the server's racers as if they were friends, with ids from 200 on |
| Snow | `game/net/shared_snow.gd` | Tells each player how the snow lies around him |
| Line | `game/net/link.gd` | UDP first. If nothing comes through in 4 s, a web socket on the same port number, and so on in turn |
| Words | `game/net/wire.gd` | Every message as bytes. Raise `PROTOCOL` when one changes |

## Rules that hold it together
- Each computer drives its own car, so steering never waits for the server. In a crash each side works out only its own car, and both tell the other what they gave (`Friend.dealt`, `hit_me`), so whoever felt less gets the rest. Without that, one of two could get five times what the other lost.
- Both must have the same map. `Wire.chart_of` is a fingerprint of the map's files; a player with other files is told to update. So changing a map means new packages for all *and* a new server.
- What comes from others is never trusted: sizes, numbers and names are checked in `wire.gd`, and the server drops who sends too much.
- The clock comes from the quickest answers (`net_clock.gd`). Never add up frame times instead: a slow computer would fall behind.
- Every computer works out the snow by itself, from the same clock and the same cars. The server only sends rows of road that do not lie as usual: first those a player comes near, then all within 160 m in turn, about one a minute each. So whoever joins late sees what the ploughs did before, and small differences do not grow.
- The street racers live on the server, with the same code as in single player (`town/racers.gd`), so everybody meets the same ones. The horn is one bit in the news of a car. The server hears it, decides that a chase begins, who is ahead and how it ends, and tells that player six times a second (`CHASE`, 6 bytes). It judges by where it guesses the player is *now*, just as the player sees the racer now, so 200 ms of delay make no difference: both show the same gap to within about 2 m. Several players can chase the same racer. Whoever passes first gets the respect. How often somebody has beaten whom stays on their own computer, and the server takes their word for it.
- Snowbanks need no messages. A friend's car is where its own computer says, and yours works out from that how deep its nose is, what flies up and what hollow stays (`Snowbank.look`, `Dents`). Whoever joins late does not see hollows that were dug before. If you run into a friend who is stuck, the hit is told like any other, and their computer sets them free.
- The line must not leave out positions after one slow moment. ENet does that by itself for several seconds; `throttle_configure` in `link.gd` stops it.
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

**Numbers on the wire:** players 1 to 199, street racers 200 to 204, computer drivers in races 210 to 239.

## Put a server on the internet
Needs a Debian 12 or Ubuntu 24.04 computer (x86-64, 1.5 GB of free memory) that you can reach by SSH. To install or update:
```bash
tools/deploy_server.sh root@ADDRESS --name="Котаны" --players=16
```
Check that data arrives in Russia and the UAE:
```bash
python3 tools/reach.py ADDRESS 24650 /servers
```
Anyone who has the address can see the list and join.

**Names instead of numbers (since 0.3.0).** The owner's domain is bokom.online, and two names lead to the computer in Frankfurt:

| Name | For |
|---|---|
| `discovery.bokom.online` | The list of servers, port 24650. First of `HOMES` in `game/net/lobby.gd` |
| `kotany.bokom.online` | The server "Котаны", port 24640. The list names it so, because it was installed with `--address=kotany.bokom.online` |

Something may be wrong with a name, so there is always a second way (the owner, 2027-01-02: «Сначала пробовать через ДНС, но если какая жопа попробовать напрямую по известному адресу»):
- **The list:** `HOMES` holds the name and then the number. The address that answers is kept until it falls silent; then all are asked again, the name first.
- **A server:** the list tells the number (`ip`) beside the name, from `PUBLIC_IP` in `/etc/bokom.env`, which `install.sh` finds out by itself. The game tries the name, by UDP and web socket, and then the number. The number of "Котаны" is also known from the start (`Lobby.spares`), for who types the name. Older games take no notice of `ip`.

`link.gd` looks a name up by itself (IPv4), without holding the game up. `net_test.gd -- names` tries it all: both names fine, either one dead, both dead.

**To move to another computer:**
1. Install the server there: `tools/deploy_server.sh root@NEW_ADDRESS --archive=builds/BokomOnline-server.tar.gz --name="Котаны" --players=16 --address=kotany.bokom.online`.
2. See that it answers: `http://NEW_ADDRESS:24650/servers`.
3. Change the A records of both names to the new address, at GoDaddy.
4. Leave the old computer on until nobody comes there any more: a name may be remembered for as long as its TTL says.
5. Put the new number into `HOMES` and `spares`, for the next version. Packages that are out already need nothing. Games older than 0.3.0 only know the old number.

Where to rent: [research/hosting-2026-12.md](research/hosting-2026-12.md).

An update keeps the settings that are there. To install exactly what was tested, without building again, name the archive: `tools/deploy_server.sh root@ADDRESS --archive=builds/BokomOnline-server.tar.gz`.

**What an update does.** The new version is built and copied first, and only then does the old one stop. Until the new one has loaded its maps nobody can play. Games that are on the server keep calling for 30 seconds (`Online.KEEP_TRYING`) and come back by themselves, others press Join again. **Protocol 5 (2027-01-01) does not get along with anything before it:** a new server and new packages for everybody have to come at the same time, and older games are told to update.

**0.2.0 stays at protocol 5 (2027-01-01).** It adds four cars and no message, and the number goes up when old and new would misunderstand each other, not when one of them has a car the other has never seen. 0.1.0 and 0.2.0 drive together: tried on one computer with pretend players, old and new games on an old and on a new server. What goes wrong is a picture: a game or a server with 0.1.0 takes every Tvåa for a 2105, and such a server says so to everybody else. Raising the number would have shut people out for that. So servers and packages are renewed together all the same, and the changelog says so to players.

**0.3.0 is protocol 6 (2027-01-02).** All three maps changed, so the chart already keeps 0.2.0 and 0.3.0 apart. But the list of servers would have shown a server of the other version as one to join, and then said that the map is different. With the new number the list says "another version", and the server says "older than this server". Also, each computer dresses the traffic by itself from the map's list of cars, and a motorcade sends its mood in `signals`, which 0.2.0 takes for lamps. Server and packages have to come at the same time.

**Without the 2105:** whoever sends a 2105 from an older game is shown in an Öre. An older game shows every car it does not know as a 2105, as before.

**Back to the version before** (since 2026-12-31; the installer keeps the last one that ran, with its settings, in `/opt/bokom.before`):
```bash
ssh root@ADDRESS sh /opt/bokom/install.sh back
```
**Old and new together.** Tried on 2026-12-31 on one computer, with the version of 2026-12-30 (105f805) and the one after it: old and new games join old and new servers, see each other, and come back when one server takes the place of the other, both ways. A game or server from before 2026-12-31 does not know which car somebody drives or what hangs on their mirror, so there everybody is a VAZ-2105 without a toy. A new server and new packages are both needed to see that. Frankfurt has had the new one since 2027-01-01, and with protocol 4 older games cannot join any more.

## Measured (2026-12-25, M5 Pro)
| | |
|---|---|
| Server with 8 players | 430 MB, 7% of one processor core, 50 KB/s out |
| Each player | 7 KB/s in, 0.7 KB/s out |
| 8 players, 128 ms there and back, 2% lost, UDP | Others move at most 0.08 m unevenly in a frame |
| The same with 5% lost | At most 0.23 m |
| The same by web socket, 1% held up | At most 0.10 m |
| 6 friends nearby in the real game | 79 fps in place of 83 |

The rented server in Frankfurt with 8 players, driven from the owner's Mac about 100 ms away: 8% of its one core, 400 MB at most, others at most 0.11 m uneven, by UDP and by web socket alike.

The server takes logins by SSH key only (the owner's "DevBox" key in 1Password, set in `/etc/ssh/sshd_config.d/00-key-only.conf`). If the key is ever lost, use the console in the hoster's panel.

To see how it is doing (who joined, players, load):
```bash
ssh root@45.151.74.128 journalctl -u bokom-game -n 40 --no-pager -o cat
```

**With living snow and ploughs (2026-12-26, protocol 3, on the owner's Mac):** the server needs 9 to 12% of one core with 8 players and up to 35 cars, and each player gets 9.6 KB/s, 1.8 of them for the snow. In Frankfurt since 2026-12-30.

**With all maps, gatherings and more traffic (2027-01-01, protocol 4, on the Linux computer, i5-13600KF):** 16 pretend players on one map take 7% (estate), 12% (1905) and 11% (Rublyovka) of one core. Three maps in one program took 947 MB.

**The same in Frankfurt (2027-01-01):** 16 pretend players on the 1905 map take 31% of its one core, 8 on Rublyovka 25%. It holds 890 MB. An update kept everybody out for 51 seconds, nearly all of it loading the three maps. Data came through to 10 of 10 Russian homes and 3 of 4 points in the UAE (`tools/reach.py`; the fourth was a data centre in Dubai). With 8 players from the Linux computer, 39 ms away, others moved at most 0.29 m unevenly in a frame by UDP and 0.23 m by web socket. With 16 it was up to 1.5 m, but there one test program played all 16 and could not keep up, on a computer busy with other tests. **So how smooth 16 real players look is not known.**

**With more cars on highways (2027-01-01, protocol 5, same computer):** old and new server side by side, each with 16 pretend players on one map, six servers at once. The old one took 27% (estate), 31% (1905) and 38% (Rublyovka) of a core, the new one 32%, 36% and 41%, so a tenth to a fifth more. (Alone on the machine the old one needed 7 to 12%; only the difference counts here.) Each player gets 3 to 8% more data. A race costs as much as before: with four cars 6 to 8% of a core together with the streets around one player, with eight cars 10%. Old and new do not get along, because both sides must have the same number of cars.

**Changing the map, until protocol 3:** the old one leaves the memory (it did not before 2026-12-30: 180 to 310 MB stayed each time). The server in Frankfurt needs at most 800 MB of its 4 GB with Rublyovka, but 17 s to load it, where the owner's Mac needs 2 s. Meanwhile it answers nobody, so the games call for up to a minute (`Online.LOADING`).

## Not there yet
Real people in a race over the internet, damage, police, voice. Voice chat would be a problem of its own in the UAE, which restricts internet calls.
