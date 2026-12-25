---
name: cats-map
description: The real-streets map the owner knows by heart, how it was made right, and what they said about it
type: project
---

"Покормить Серёгиных котанов" is a drive the owner knows by heart, through real Moscow streets and back. They asked for it on 2026-12-25: "Make it feel like I'm home please, not like MSFS generated it out of satellite images."

- **What the owner remembers outranks the map data.** The first version came from data alone and was sent back with a list: too wide streets, missing levels, cars in walls and lamp posts, signs in the road, a petrol station on the road.
- After that list was worked off they drove it and said "Ok, looks great" (2026-12-25).
- It starts in a yard at the place they marked with an X. Races leave it in single file.
- Winter mist hides the end of the view, on their wish: it lets far things be simple and makes the atmosphere.
- `tests/places_test.gd` finds things that stand in each other or on a road. Run it after every change to a map.
- Streets come from OpenStreetMap. Street view was only looked at; none of its pictures or data are in the repository.
- Never write house numbers or home addresses into the game, the documents or commit messages.
