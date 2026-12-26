# Untyped maths on threads can crash Godot 4.8

Found on 2026-12-26 from three crash reports of our own test runs (signal 11, a jump to address 0).

The first time an untyped operator runs, such as `a[0] * b[1]` with values out of an Array or a Dictionary, Godot looks up the function for it and remembers it inside the script's code. When several threads run that line for the first time together, one can call the function before it is stored, and the game is gone. A script that compiles a fresh function each round and runs it with `WorkerThreadPool.add_group_task` crashed three times out of three within 25 seconds; with typed values it did 142 000 rounds without a crash.

In the game that is rare (about one start in a hundred while the computer is very busy), but the map loader (`town_plan.gd`, `road_marks.gd`, `kit/forest.gd`, `kit/forest_stock.gd`) and the radio's thread all have such lines.

**How to apply:** in everything that runs on a thread, give every value a type before calculating with it (`var wide: float = piece[3]`), also what comes out of `range(...) if ... else []`, `Callable.call()` and lambdas' arguments. Godot knows about it: https://github.com/godotengine/godot/issues/124010 (open on 2026-12-26). In `gdscript_vm.cpp` the types are written down before the function, and other threads read them without the lock. Once a Godot with the fix is out, this rule can go.
