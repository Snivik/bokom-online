# Checklists

The owner, on 2026-12-31: «часть скилла должна включать чеклисты в каждом этапе, чтобы после проделанных кусков работы проверялось всё ли мы сделали, что хотели сделать. У меня у самого память не очень, поэтому я сам забуду что куда» (the skill should have a checklist in every step, so that after each piece of work it is checked whether we did all we wanted to. My own memory is not great, so I will forget what goes where). Nothing they picked may get lost, and they will not notice for you when it does. It has happened: the picked engine voice was finished and praised in the wizard, and the game went on playing the old one.

Each car has one list, `docs/cars/<id>/checklist.json`, made right after "Send" in step 4.

```bash
node tools/car/checklist.mjs <id>          # everything, by step
node tools/car/checklist.mjs <id> short    # only what is not done
```

It complains about each pick, note and standard point without a line, about "done" that cannot be proven, and about "open" without a reason. `tools/test.sh` runs the same check, so a pick that gets lost later fails a test.

## A line

```json
{"id": "stance=lower", "step": 7, "what": "Two fingers lower", "state": "done", "where": "from the side: 30 mm less air over the tyres", "proof": [{"file": "game/car/car_kit.gd", "has": "\"low\": 0\\.030"}], "checked": "2026-12-31"}
```

| `id` | Where it comes from |
|---|---|
| `group=option`, `drive=set`, `sound=voice` | `picks.json`. One line for each, also for each ticked box |
| `note:page#word` | the owner's notes in the wizard. **One line for each wish in it**, not one for the note |
| `wish:word` | what they or somebody through them said later. With `said`, their own words, and `date` |
| `found:word` | what you noticed yourself while checking. With `date` |
| `step5:word` | a standard point from `assets/checklist.json`, the same for every car |

| `state` | Needs |
|---|---|
| `done` | `where` one sees or hears it in the game, and `proof` or `checked` |
| `open` | `why` |
| `planned` | a later `step` |
| `dropped` | only the owner can drop something: `said` and `date` |

A proof is a file of the game with a pattern that it has (`has`) or must not have (`lacks`), or a comparison the program knows: `{"same": "drive", "of": "<kind>"}` for the numbers, `{"same": "voice", "of": "<folder>"}` for the engine. Teach it another (`SAME` in `checklist.mjs`) when a pick can be compared, because a pattern only shows that something is there, not that it is right.

`checked` is the date on which somebody looked or listened **in the game itself**. Not in a render, not in the code. Do not write it from memory.

## At the end of a step

1. Run it. Go through the lines of this step and look at each one in the game.
2. Read what the owner said since the last step once more, and give each wish a line.
3. Whatever you noticed and did not mend is a `found:` line. It is allowed to be small.
4. A step is finished when no line of it is without an answer: done, or open with a reason. Then its number goes into `finished`.
5. **The open lines go into your report**, in plain words. That is what the owner needs the list for.
