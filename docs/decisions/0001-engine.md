# 0001: Engine

**Status:** Accepted by the owner, 2026-12-24: "let's support open source and go with Godot. If anything is missing we build it and contribute back!"

## Decision
Godot 4.8, with our own driving model, netcode and city generator on top.

## Why
- **It fits the platforms.** It runs on Mac and exports to macOS, Linux and Windows. Unreal cannot cross-compile Linux from a Mac, and its best rendering features are still beta there.
- **It suits building with AI.** Scenes, settings and scripts are text files, so an agent can read, edit, diff and test them. There are no terms restricting which agent may do so.
- **The server is the game.** One project runs as a client or headless, which is what "single player is a local server" needs.
- **It is free and open source.** No fees, and we can patch the engine if we hit a wall.
- **Its weak spots are parts we would write anyway.** The stock car is poor, but Bokom's handling is the point.

## Contributing back
When Godot lacks something, we build it. If it would help others, we offer it upstream: engine fixes as pull requests, reusable effects as add-ons. Write such code so it does not depend on the game. The owner approves anything before it is published.

Candidates so far: windscreen glare and reflections, moving headlight beams without ghosting, snow lit by nearby lights.

## Why not the others
- **Unity** is the runner-up. Its multiplayer and asset ecosystem are more mature. Against it: agent access only through interfaces Unity approves, licence costs past $200K, and a core rewrite due in 2027.
- **Unreal** has the best visuals and strong multiplayer. Against it: weakest fit for Mac to SteamOS, and much of its content is binary, which is hard for an agent to edit or review.
- **Our own engine.** AI makes writing one cheaper, but not finishing one: graphics drivers, shadows, streaming, audio, input, asset import and three platforms would take the time the game needs. We already write the three parts that make this game distinct.

## Risks
| Risk | Response |
|---|---|
| The night does not look good enough | Milestone 0 tests exactly this before any game code. See [night lighting](../research/night-lighting.md) |
| A dense snowy city runs too slowly on a Steam Deck | Milestone 2 measures it with one real district before more is built |
| No built-in open-world streaming | Write a simple chunk loader. Keep the map within about 8 x 8 km at first |
| Rigid-body rollback unavailable | Not needed under the model in 0002 |

## Revisit if
- The night cannot be made good enough in Godot even with our own effects.
- Milestone 2 cannot hold a steady frame rate on a Steam Deck after a fair attempt at optimising.
