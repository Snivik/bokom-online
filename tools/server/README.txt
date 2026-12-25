BOKOM ONLINE SERVER
The game server and the lobby (the list of servers in the game's menu) for a
Debian 12+ or Ubuntu 24.04+ computer with x86-64 and at least 1 GB of free memory.

INSTALL OR UPDATE, as root:   sh install.sh --name="Kotany" --map=cats --players=8
REMOVE:                       sh install.sh remove
WHAT IS GOING ON:             journalctl -fu bokom-game

Ports: 24640 UDP and TCP for the game, 24650 TCP for the list.
