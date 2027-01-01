# 0002: Multiplayer model

## Accepted (owner, 2026-12-24)
Multiplayer is first class. Single player is a self-hosted multiplayer game: the same server, running locally.

## Built (2026-12-25)
- **Each player's computer simulates that player's own car,** so steering never feels laggy. The server checks that speed and position make sense and passes the state on, 30 times a second.
- **The server owns everything shared:** so far that is the traffic and the map. Public transport, police, races, weather and time belong there too when they come.
- **Other cars are smoothed and predicted** a little ahead from their last known motion.
- **In a hit, each computer works out its own car only.** Both agree within half a metre afterwards, but whether it feels fair is for people to say.
- **UDP first, web socket second,** on the same port number, because some providers cut one or the other.
- **The lobby is a separate small service** that only keeps the list, so it can move or fail without touching a game.

**Was open, done on 2027-01-01** ([0005](0005-one-server-all-maps.md), [0006](0006-free-roam-is-the-game.md)): free roam alone and the events did not go through a local server then. They used the same simulation without one. "Open one here" does start a local server.

The trade-off: a modified client could cheat a little. That is fine for friends on self-hosted servers, and would need stricter checks for public ranked play.

The alternative is a server that simulates every car while clients predict and roll back. It is fairer, but stock Godot cannot re-simulate rigid bodies.
