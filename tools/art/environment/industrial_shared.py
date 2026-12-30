"""Small things the industrial kit scripts share."""
from kitlib import turn

FRONT = turn(x=90, z=180)      # lettering that faces +y
BACK = turn(x=90)              # lettering that faces -y
RIGHT = turn(z=90) @ turn(x=90)
LEFT = turn(z=-90) @ turn(x=90)


def gd(x, y, z):
    """Blender position to Godot."""
    return [x, z, -y]
