"""Puts the estate together: our own parts where it differs, those of the 21011 for the rest.

    blender -b --factory-startup -P tools/car/models/2102/car.py -- [folder] [only group ...]

Everything said in ../2101/car.py holds here. `estate`, `body` and `panels` put themselves in the place of the saloon's lines,
surfaces and sheets before its other parts are read.
"""
import importlib.util
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import panels  # noqa: E402,F401  with estate and body, before everything of ../2101

there = importlib.util.spec_from_file_location("saloon_car", os.path.join(HERE, "..", "2101", "car.py"))
car = importlib.util.module_from_spec(there)
there.loader.exec_module(car)
import glass  # noqa: E402
import loading  # noqa: E402
import stern  # noqa: E402
car.PROGRAM = os.path.abspath(__file__)
car.PRESSES = (("wing_br",), ("wing_fr",), ("door_fr", "gutter_r"), ("door_br", "panel_rear"), ("bonnet", "flap", "sill_r"), ("side_r", "scuttle"), ("roof",), ("panel_front", "gate_r"))
car.colours.RED = (0.578, 0.250, 0.024)  # ochre, as in the owner's drawing. The paint keeps its name, by which the game knows it
car.tail, car.trim = stern, glass
car.fittings.vent = lambda metal, paints: []  # the lamp stands where the saloon breathes out
fixed = car.fittings.make
car.fittings.make = lambda metal, paints: [*fixed(metal, paints), *loading.outside(metal, paints)]
car.inner.bulkhead = lambda paint: []  # the load space is open to the cabin
car.below.TAIL = -2.030
MIDDLE = -0.2245  # of the saloon's length. The estate is 8 cm shorter, but the game puts both down by this, so that cabin, driver and hands fit both
HINGE = (*stern.PIN, 0.75)
car.TURNS = {**{name: at for name, at in car.TURNS.items() if name != "boot"}, "gate": HINGE}
together = car.car


def estate(*wanted):
    made = together(*wanted)
    for one in made:
        if one.name == "roof":
            one["middle"] = MIDDLE
    return made


car.car = estate

if __name__ == "__main__":
    car.main("reference/cars/2102/model")
