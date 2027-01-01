# 0005: One server program holds all maps

**Status:** Accepted, 2027-01-01. That the server always has all maps is the owner's wish ([free-roam.md](../free-roam.md)). How it is done was Claude's proposal; the owner answered the questions that went with it and said to build all of it. Built the same night, not yet on the rented server.

## Decision
One program, one port, and in it a room for each map: its plan, traffic, snow, street racers, races and the players who are there. A player says which room they want and is moved alone. All rooms are loaded when the server starts. A room without players keeps its map in memory and works out nothing.

Somebody who plays alone has the same server inside the game (`Host.own`), with a room only for the map they are on. The world map loads another one when they go there.

## Why
- Measured on 2026-12-31: all three maps in one program take 947 MB, in three programs 1570 MB. 24 players on three maps need about a quarter of one core.
- Players change maps without a new connection, and the server knows how many are where.
- `Host` already keeps everything about its map in its own fields; three of them ran side by side in one program without a change.

## What it costs
- If the program crashes, everybody is out, on all maps. It starts again by itself, but loads all maps first.
- Whatever takes long in one room holds up the others. So loading at start only, and lines for bots in small pieces.
- It all runs on one core. If that is ever too little, rooms can move into programs of their own; the messages should not assume that they never do.

## The other way
One program for each map, each with its own port, listed by the lobby as today. Almost nothing to build on the server, and a crash stays on one map. But it takes two thirds more memory, every change of map is a new connection, and somebody has to add up who is where.
