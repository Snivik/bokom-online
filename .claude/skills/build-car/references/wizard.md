# Step 4: the wizard

```bash
node tools/car/wizard.mjs            # http://localhost:4820/?car=<id>
```

Start it from the app's preview when there is one (`.claude/launch.json`, name `car-wizard`), so that the owner sees it beside the chat. It writes `docs/cars/<id>/picks.json` after every change. `sent` holds the time when they pressed "Send"; it is empty again after any later change.

## What to put in

Copy the shape of `docs/cars/2101/car.json`. `node --test tools/car/car.test.mjs` says what does not fit.

- `name` (nickname), `line`, `cover`, `size`, `views`, `facts` (`what`, `value`, `from`)
- `numbers`: `id`, `name`, `short` (for the chart), `note` starting with "106 hp.", `car`
- `voices`: `id`, `name`, `note`, `voice` (values that differ from `PLAIN` in `voice.mjs`, or `"today"`)
- `recordings`: `name`, `note`, `page`, `credit`, and `file` if it is on this computer
- `steps`: `id`, `name` (one word), `title`, `lead`, `kind` (car, photos, drive, sound, send, or none for plain questions) and `groups`
- a group is a question: `id`, `kind` (one or many), `title`, `note`, `options` with `id`, `name`, `note`, and either `paint` (colour) or `photo` with `crop` (left, top, width, height as shares of the picture)

`suggest: true` marks your own choice. Everybody gets a finished car by pressing "Send" on the first page, so every question needs one.

## What to ask

Ask what the owner would enjoy deciding or would be cross about if you decided it: which version, colour, how worn, how it stands, wheels, extras, light of the dials, steering wheel, seats, toys, clothes, who sits in the traffic. About 25 questions are a pleasant quarter of an hour. Do not ask about triangles, file formats, or anything you can see on a photo.

Say where the real car lacks something the game needs (the 2101 has no rev counter, no headrests and no cup holder) and offer how to get round it.

A picture on an option beats any note. Look for crops in the photos before you write one.

## When there is nobody to ask

The owner may want the car without being asked. Then `car.json` is still written, since it holds the facts and the choices. `picks.json` gets your own suggestions, with `sent` empty and a line in `notes` that says so, and each pick goes into the checklist as usual. What they have said before about other cars counts as an answer: read `memory/real-cars.md` and the picks of the earlier cars. Decide everything that can be changed in an hour, write it down and go on. What is left to ask is what cannot be taken back, and **a shape of our own, which they have to see** (modelling.md).

## Before you open it for them

Go through every page yourself in the browser: narrow and wide, with the keyboard, choose, reload, add a picture. Start the sound with the output muted. Then **delete the `picks.json` of your trials**, or the owner finds your clicks instead of your suggestions.

When they have sent it, read `picks.json` whole, the notes above all. Repeat in two lines what you understood, then begin step 5.
