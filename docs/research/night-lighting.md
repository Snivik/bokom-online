# Night lighting, checked 2026-12-24

The night is what the owner cares about most. Bokom is a rough sketch of it, not the target.

## How Bokom does it
- One light in the cabin copies the nearest street lamp. It casts no shadows.
- One weak "moon" light does cast cabin shadows.
- Reflections come from one fixed picture made when the level loads. Passing lamps never appear in them, only as highlights from that one light.

## What we want, and how Godot would do it

| What you see | Godot 4.8 | Who does the work |
|---|---|---|
| Lamplight sweeping the cabin, with pillar and wheel shadows moving across it | Up to 88 shadow-casting lights in view by default | Built in |
| Lamps gliding over the dashboard and gauge glass | Highlights from real lights, area lights, and a reflection probe in the cabin | Built in, needs tuning |
| Dashboard and lamps mirrored in the windscreen | Not covered by the docs for transparent glass | Our shader |
| Drops, frost and wiper smears that catch each lamp | Nothing ready-made | Our shader |
| Glowing cones under lamps | Volumetric fog that reacts to lights and shadows | Built in |
| Headlight beams while moving fast | Volumetric fog leaves ghost trails behind moving lights | Our beam effect |
| Snow lit by lamps and headlights | Particles exist, lighting them is not documented | Our shader |
| Long streaks on icy asphalt | Screen-space reflections, with probes filling gaps | Built in, needs tuning |

Sources: [features](https://docs.godotengine.org/en/stable/about/list_of_features.html), [lights](https://docs.godotengine.org/en/stable/tutorials/3d/lights_and_shadows.html), [probes](https://docs.godotengine.org/en/stable/tutorials/3d/global_illumination/reflection_probes.html), [volumetric fog](https://docs.godotengine.org/en/stable/tutorials/3d/volumetric_fog.html), [area lights in 4.7](https://godotengine.org/releases/4.7/).

## Compared with Unreal
Unreal gives more of this ready-made through Lumen reflections. On Macs, hardware Lumen is still experimental. How either engine performs on a Steam Deck in this scene is unknown until measured.

## What the first build taught us (2026-12-24, Apple M5 Pro)
- **The cabin gets its own lamp lights.** Each nearby street lamp has a narrow twin aimed at the car that lights only the cabin. The whole shadow map lands on a few metres, so pillar and wiper shadows stay sharp.
- **Cameras skip lights outside their cull mask.** A light must share a render layer with the camera, not only with the objects it lights. This left the dashboard reflection black at first.
- **White paper on the dashboard sells the windscreen reflection** better than the dark dashboard does.
- **A few white LED lamps among the sodium ones** make the orange feel warmer, and turn the whole cabin blue as you pass.
- **Frame timing misleads on macOS** because of screen refresh. Use Godot's GPU time per viewport (`--profile`).
- GPU time at 1920 x 1080 was 12.4 ms: main view 9.9, mirror 1.8, windscreen reflection 0.5. The dearest effects were anti-aliasing 2.0, volumetric fog 1.3, street lamp shadows 1.2, screen reflections 1.2, glass 1.1, cabin shadows 1.1.
- **Steam Deck is a real concern.** It has far less graphics power than this Mac, so it will need a lighter preset. Nothing has been run on Linux yet.
