"""The fir branches of №9 on the rack of the estate, over the sledge that lies there. See docs/cars/2102/versions.md.

    blender -b --factory-startup -P tools/car/models/2102/fir_roof.py -- game/car/models/tvaa/car.gltf game/car/models/fir_estate

It is the saloon's load (../2101/fir_roof.py), moved back onto the rack. The pictures of the twigs are those in game/car/models/fir.
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "2101"))
# Blender puts the folder of the script first, and this file has the same name as the one it needs
import importlib.util

there = importlib.util.spec_from_file_location("fir_of_the_saloon", os.path.join(sys.path[0], "fir_roof.py"))
fir = importlib.util.module_from_spec(there)
there.loader.exec_module(fir)

fir.SHIFT = (0.0, 0.085, 0.640)
fir.GUTTER = (0.652, 1.362 - 0.085)
fir.BED = dict(wide=0.690, front=-0.720, back=0.930, high=0.170)
fir.HEAP = dict(z=0.36, x=0.0, wide=0.50, long=0.50, high=0.150)
fir.ROPES = (-0.50, 0.10, 0.66)

if __name__ == "__main__":
    fir.main()
