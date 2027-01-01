# A lamp that is made and never used can crash Godot as it closes

Found on 2027-01-01 in the first package of 0.0.1. `CarLook` makes a headlamp as it begins (`var _beam := SpotLight3D.new()`). The motorcade's cars extend it and made one of their own, so seven lamps on Rublyovka belonged to nobody. Godot 4.8 frees the memory of such leftovers while they still stand in its list of things to update, and the game ended with "double free or corruption".

**Why:** it showed in the packages nearly every time on that map, and in no test: those looked at what happens in the game, not at how it ends. `tools/pictures.sh` leaves out most of what Godot says, so nobody saw it there either.

**How to apply:** a node that is made has to be put somewhere or freed. In a class that others extend, make it in `_init`, or use the one that is there. `tests/world_test.gd -- exits <map>` fails if anything is left over. "ObjectDB instances were leaked at exit" is a fault to look into, not noise. See also [Godot memory](godot-memory.md).
