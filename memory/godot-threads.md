# Untyped maths on threads can crash Godot 4.8

Found on 2026-12-26 from crash reports of our own test runs (signal 11, a jump to address 0 or into a wrong function). Mended in the game on 2026-12-27; `tests/threads_test.gd` keeps it so.

The first time some operators run, Godot looks up the function for them and remembers it inside the script's code. When several threads run that line for the first time together, one can call the function before it is stored, and the game is gone. In `gdscript_vm.cpp` the types are written down before the function, and other threads read them without the lock. It is rare in the game: on a very busy computer one of about a hundred starts crashed once, and another time none of 616. So starting it often proves little. What did show it was a script that compiled the game's threaded files anew every round, so that each line ran for the first time again and again: 46 of 198 such runs of the old code crashed within 10 seconds, and none of 594 of the mended code.

Three kinds of lines do it. Each kind was raced in a small script until it crashed:
- **A side without a type**: `a[0] * b[1]` with values out of an Array or Dictionary, the result of `Callable.call()`, a lambda's argument without a type, `for x in range(..) if c else []`.
- **Whole numbers with `/` or `%`**, typed or not, also `Vector2i / 2`. Only in the program that players get, never in the editor or in tests, because Godot takes a slow and safe way there.
- **Objects** with `not`, `==`, `!=` or `in`, typed or not.

**How to apply:** in everything that runs on a thread, and all that it calls:
- Give a value a type before calculating: `var wide: float = piece[3]`, `float(piece[3])`, `for y: int in ...`, `const ROOM: Array[float] = [...]`.
- Write `posmod(n, k)` for `n % k`, `n & 1` for `n % 2`, `n >> 1` for `n / 2`, `floori(n / float(k))` for `n / k`. Below zero these round down, while `%` and `/` go towards zero.
- Write `if thing:`, `is_instance_valid(thing)` or `is_same(a, b)`. `if` and `x if thing else y` are safe, `not thing` is not.
- Run `tests/threads_test.gd`. It asks Godot for the type on both sides of every operator that a thread can reach, so it needs no luck. What it cannot see stands at the top of `tests/thread_code.gd`.

Godot knows about it: https://github.com/godotengine/godot/issues/124010 (open on 2026-12-26). Once a Godot with the fix is out, this rule and the test can go.
