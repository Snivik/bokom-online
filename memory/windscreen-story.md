# The windscreen story

Told by the owner on 2026-12-24, from driving Ladas in Russian winters:
1. Frozen: wipers struggle to scrape the ice, and the side windows are iced over with frozen splashes.
2. The car warms up, and there is a perfect moment when everything has melted and the wipers clear the glass.
3. With the heater still on it starts to fog up. Turning the heater off reverses the process, at a faster pace.
4. At speed, snow lands faster than it melts and turns to ice where the wipers do not reach. Only stopping with the heater on gets it off. It is gradual.

They also asked for puddles and ditches whose slush traffic sprays over you, oncoming headlights that blind up close, a hanging Elochka air freshener, and spare change that slides around.

After the next build they asked for the heater on **H**, with a low and a high mode. Since 2026-12-26: **U** warmer, **H** cooler, no longer round and round.

After driving that, they set the rules (2026-12-24): "The idea is to constantly force player into switching it on and off."
- Off: freezes up pretty quickly.
- Low: slowly thaws the windscreen and slowly fogs it. Stops helping when driving fast. Never thaws the side windows.
- High: thaws the windscreen faster, can thaw the side windows, fogs up quite fast.
- Splashes from other cars must be random, not a haze that darkens the whole window. The driver controls the wiper speed.
- After driving it they called the mechanics great, but wanted every direction faster, "so that it's not so subtle". `PACE` in `glass_weather.gd` went from 1.0 to 1.7.
- They like how the wipers scrape ice off bit by bit. Keep that.
- On 2026-12-25 they asked: "When following other racers, snow dust from their wheels should spray snow on your windshield." Built as dry powder that builds up in a racer's wake and goes with one stroke; not judged by them yet.
- Later that day they asked for fog that starts where the vents blow, per window, never "the whole car", and for every drive to start with ideal windows.
- Then for real freezing mechanics (2026-12-25), replacing "no setting is right for long": the glass in many sections, each with a temperature and six states (ice crust; slush the wipers only smudge; easier slush; warm, snow turns to water; very warm, water runs off; hot, fog forms). Outside temperature, snow and speed cool it. Wipers warm it a little, but clog with grime and snow, which makes them random; washer fluid cleans them and leaves a slush crust on cold glass once the alcohol evaporates. High heat is fast, low is gradual and stable, but "going super fast with low heater on should still drive ambient down". Heat passes to colder neighbours and is lost at the edge. Vents: along the bottom of the windscreen, and at the mirrors. "We can tweak it in game until it feels right if you give me dev settings sliders for everything."
- They also want a clear window mode for judging the map.

**How to apply:** their slider values are in `~/Library/Application Support/Godot/app_userdata/Bokom Online/glass_settings.cfg`; when they say it feels right, make those the standard. This is a core part of the feel, so keep it when changing the car or the weather. `game/tests/glass_test.gd` checks the order of events.
