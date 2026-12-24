# Engine research, checked 2026-12-24

## What the industry uses
- Secondary reports of the GDC 2026 survey put Unreal at 42% and Unity at 30% as primary engine. Godot is given as 8% or 11% depending on the article. The survey itself was not checked. Sources: [levvvel](https://levvvel.com/statistics/game-engine-market-share/), [voxbooster](https://voxbooster.com/blog/game-engine-statistics-2026).
- For 2024 Steam releases, VGI counted Unity at 51% and Unreal at 28%.

## Unity
- [6.7 LTS](https://unity.com/blog/unity-6.7-lts-is-now-available) came out 2026-12-09. Unity 7, with a new CoreCLR core, is due early 2027.
- AI agents may only access Unity through the Unity CLI or another interface Unity designates ([terms, updated 2026-11-16](https://unity.com/legal/terms-of-service), section 26). 6.7 ships that CLI for coding agents.
- Native Steam Deck and Linux work was [announced in March 2026](https://www.gamingonlinux.com/2026/03/unity-announce-expanded-supported-for-steam-linux-steam-deck-and-steam-machine). Which version delivers it was not found.
- Free below $200K in revenue and funding over 12 months, then Pro from $2,310 a year ([pricing](https://unity.com/products/pricing-updates)).

## Unreal
- Nanite and Virtual Shadow Maps are beta on Apple Silicon M2 and later. Hardware Lumen is experimental ([Mac requirements](https://dev.epicgames.com/documentation/unreal-engine/macos-development-requirements-for-unreal-engine)).
- A Mac cannot cross-compile Linux builds. That is Windows-only ([Linux requirements](https://dev.epicgames.com/documentation/unreal-engine/linux-development-requirements-for-unreal-engine)).
- One user reported 5.6 and 5.7 [hanging at startup on an M5 Mac](https://forums.unrealengine.com/t/unreal-engine-5-6-5-7-fails-to-start-on-apple-m5-macos-26/2720365). No Epic reply, and nothing on whether 5.8 fixes it.
- Not verified: the 5.8 announcement and the royalty terms (pages refused access).

## Godot
- [4.8 stable](https://godotengine.org/download/macos/) is dated 2026-12-10. Jolt has been the default 3D physics engine for new projects [since 4.6](https://godotengine.org/releases/4.6/).
- The same project runs [headless as a dedicated server](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_dedicated_servers.html).
- 4.8 adds texture streaming. No built-in open-world streaming was found, so we write our own.
- The built-in car, VehicleBody3D, ["has known issues and isn't designed to provide realistic 3D vehicle physics"](https://docs.godotengine.org/en/stable/classes/class_vehiclebody3d.html). We bring our own model.
- Stock Godot cannot re-simulate rigid bodies for rollback netcode ([netfox](https://foxssake.github.io/netfox/latest/netfox.extras/guides/physics/)). It needs a patched build or the Rapier add-on.
- Third-person games are comfortable to 4 to 8 km from the world origin. Beyond that needs a [custom double-precision build](https://docs.godotengine.org/en/stable/tutorials/physics/large_world_coordinates.html).
- Road to Vostok, a 3D survival shooter by one developer, [moved from Unity to Godot](https://store.steampowered.com/app/1963610) and set an April 2026 early-access date.

## AI-assisted work
Blog comparisons favour Godot for agents because its scenes are plain text, and rate Unity's and Unreal's official integrations as deeper. No controlled study was found, so treat this as opinion.
