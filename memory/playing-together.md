# Playing together

Asked for on 2026-12-25: a lobby where servers register, a server one can run and choose the map on, and a sample server for 8 people. The owner's friends are in the UAE and in Russia, so the host must be reachable from both. Only other people's position matters, not the state of their windscreens.

The owner offered Railway. Measured the same day, no data came through from it to 9 of 10 Russian homes, on its TCP proxy either, so the owner chose a small Frankfurt server at EDIS and rented it the same day: `45.151.74.128`, Debian 13. The address is built into the packages (`HOME` in `game/net/lobby.gd`).

**How to apply:** before recommending any host or service, test it from Russia and the UAE by fetching data, because blocked addresses still answer a ping. How it works and how to run it: `docs/multiplayer.md`.
