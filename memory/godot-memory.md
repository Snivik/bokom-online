# Objects that hold each other never leave memory

Scripts in Godot are counted, not collected: two objects that hold each other stay for ever, and with them everything they hold. In the night to 2027-01-01 every change of map kept about 140 MB, because of one line: `player.person.elsewhere = func(): return meets.hears(player)`. The function holds `player`, and `player` holds the function.

The city bus did it again on 2027-01-02: a bus and its passengers held each other, and the passengers the racer they watched, who holds the map. It showed only when somebody had been watched, so the test failed now and then.

**Why:** one changes maps often in free roam, and a server runs for weeks. Nothing looks wrong until the memory is full.

**How to apply:** a function kept on an object must not use that object by name: give it a number to look it up by. Hold one's owner with `weakref` (as `Racers.sim` does). `tests/world_test.gd -- arrive` fails when something of the old map stays, also after a race; put whatever could hold on to a map into it. See also [Godot threads](godot-threads.md).
