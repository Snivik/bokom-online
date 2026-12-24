# 0002: Multiplayer model

## Accepted (owner, 2026-12-24)
Multiplayer is first class. Single player is a self-hosted multiplayer game: the same server, running locally.

## Proposed
- **Each player's computer simulates that player's own car,** so steering never feels laggy. The server checks speed and position for plausibility and passes the state on.
- **The server owns everything shared:** traffic, public transport, police, damage, repairs, races, weather and time.
- **Other cars are smoothed and predicted** a little ahead from their last known motion.
- **Car-to-car hits** are the hard part, because each side sees the other slightly late. Milestone 1 tests this early.

The trade-off: a modified client could cheat a little. That is fine for friends on self-hosted servers, and would need stricter checks for public ranked play.

The alternative is a server that simulates every car while clients predict and roll back. It is fairer, but stock Godot cannot re-simulate rigid bodies.
