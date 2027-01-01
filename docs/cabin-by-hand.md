# The cabin by hand

A plan for later, asked for by the owner on 2026-12-31. Nothing of it is built yet.

## Decided by the owner
- **Every car has features of its own.**
- **Keys are only for what every car needs to be driven.** Everything else is done with the cursor and the mouse.

What came to their mind:

| What | How | Notes |
| --- | --- | --- |
| Buttons of the stereo | press them | |
| The toy on the mirror | flick it with the fingers, so that it swings | it swings from pushes already |
| Heater | turn it | the hand goes there already |
| Mixture (the choke), in the Öre only | pull the knob | what it does to the engine has to be thought through |
| The drink | take a sip | |
| A rag on the passenger's seat | click it to pick it up, then hold the mouse where it should wipe | wipes the breath off a misted windscreen. Gears must change normally with the rag in the hand, and nothing else can be done meanwhile |
| The small window, or the whole one | open it | makes the cabin colder |

The rag needs mist as a state of its own: on a warm window water settles bit by bit, and the rag takes it to nothing where it wipes.

In their words, 10:14: «в разных автомобилях должны быть разные фичи. Кнопки нужны только для универсальных действий нужных для движения, все остальные лучше сделать курсором и мышкой. […] Это всё надо записать и отложить на потом в плане, наверное.»

## Open questions
Notes of the two agents, not decisions.

- **Which keys go?** By this rule the toy (Y) and the cup holder (V) do. Also not needed for driving: the six of the stereo (N, B, O, C, +, −) and perhaps the heater (U, H). Wipers, washer and horn are needed while both hands are busy, so they would stay. The owner asked for U and H themselves (`memory/mechanics-round.md`), so ask before those go.
- **One mouse for two things.** It looks around now. Does a held button bring the cursor, or does whatever lies in the middle of the view light up and answer to a click? The second needs no mode, and works the same with a gamepad: look at it with the right stick and press a button.
- **A gamepad needs a way to do all of it**, also on a Steam Deck.
- **Mist, heater, open window and the air in the cabin are one system.** `GlassWeather` knows the cabin's air, breath on the glass (`fog`) and the heat of each window. An open window and the steam of the coffee, which does not mist the glass yet, belong into the same sum. Plan them together.
- **In multiplayer** friends could see an open window. The rest is only for whoever sits there.
- **A question for the wizard and the skill `build-car`:** which features does this car have?
- **Mixture:** with electricity that follows the engine (`Electrics`) there is already a cold engine to help along. A first idea: a cold engine without choke stumbles and stalls, a warm one with it smokes, drinks and pulls worse.
