"""V3 world round 11a: frontier infrastructure, the small works that say people live out here and lead you along
the land (world trails): a weather station, a comm relay mast with a solar skirt, a small wind turbine, survey stakes
with flags, a supply cache locker, a distance milestone, an above-ground pipeline run on saddles, a seismic sensor.
Neutral frontier kit: galvanised steel, graphite, faded safety orange, one amber light each where it matters.

Same passes, camera and atlas as the town kit (town.py). Real sizes. Built in game axes: x east, y north.

    blender -b --python infra.py -- <cells dir> inf_weather,... --cells      (Grigor's PC)
    python3 blender/pixel_town/infra.py <copy of pixel/town> --pack-cells <staged cells>   (cloud: pack)
"""
import math
import os
import random
import sys

import bpy  # noqa: F401
import numpy as np  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import town as T  # noqa: E402

C = T.C
GALV = (0.62, 0.63, 0.62)
GRAPH = (0.24, 0.25, 0.27)
ORANGE = (0.86, 0.44, 0.16)
AMBER = T.AMBER
CONC = (0.56, 0.54, 0.50)


def k_weather(b):
    """A weather station: a 3 m mast, cup anemometer and vane on top, a louvred instrument box, a rain gauge."""
    g = b.m("galv", GALV)
    b.cyl((0, 0, 1.5), 0.04, 3.0, g, segs=8)
    b.box((0, 0, 0.05), (0.6, 0.6, 0.1), b.m("conc", CONC))
    for k in range(3):
        a = k / 3 * 6.28
        b.line((0, 0, 3.0), (math.cos(a) * 0.25, math.sin(a) * 0.25, 3.0), 0.01, g, segs=3)
        b.dome((math.cos(a) * 0.25, math.sin(a) * 0.25, 2.98), 0.05, 0.05, b.m("cup", GRAPH), segs=8)
    b.box((0.25, 0, 2.7), (0.4, 0.02, 0.12), b.m("vane", ORANGE))
    b.box((0, -0.25, 1.5), (0.35, 0.3, 0.45), b.m("box", (0.86, 0.86, 0.82)))
    for k in range(4):
        b.box((0, -0.41, 1.33 + k * 0.1), (0.3, 0.01, 0.02), b.m("louvre", (0.70, 0.70, 0.66)))
    b.cyl((0.5, 0.3, 0.5), 0.08, 1.0, g, segs=10)
    b.box((0, 0.2, 2.2), (0.5, 0.03, 0.3), b.m("panel", (0.14, 0.18, 0.28)))
    return 3.1, 0.6


def k_relay(b):
    """A comm relay: a 7 m guyed mast, two panel antennas, a small dish, a battery box, an amber top light."""
    g = b.m("galv", GALV)
    b.cyl((0, 0, 3.5), 0.07, 7.0, g, segs=8)
    for k in range(3):
        a = k / 3 * 6.28 + 0.4
        b.line((0, 0, 5.5), (math.cos(a) * 3.0, math.sin(a) * 3.0, 0.0), 0.01, b.m("guy", (0.50, 0.50, 0.50)), segs=3)
        b.box((math.cos(a) * 3.0, math.sin(a) * 3.0, 0.1), (0.2, 0.2, 0.2), b.m("conc", CONC))
    for a in (0.0, 2.1):
        b.box((math.cos(a) * 0.18, math.sin(a) * 0.18, 6.2), (0.08, 0.25, 0.9), b.m("ant", (0.86, 0.86, 0.82)), rot=a)
    b.dome((0.2, -0.25, 5.0), 0.3, 0.12, b.m("dish", (0.86, 0.86, 0.82)), segs=14)
    b.box((0, 0.5, 0.35), (0.6, 0.4, 0.7), b.m("batt", GRAPH))
    b.box((0, 0.29, 0.5), (0.15, 0.01, 0.05), b.m("led", (0.40, 0.95, 0.55)), glow=True)
    b.cyl((0, 0, 7.05), 0.07, 0.1, b.m("top", AMBER), segs=10, glow=True)
    return 7.1, 3.0


def k_turbine(b):
    """A small wind turbine on a 6 m pole, three blades, a tail fin, a cable box at the foot."""
    g = b.m("galv", GALV)
    b.cyl((0, 0, 3.0), 0.08, 6.0, g, segs=10)
    b.cyl((0, 0, 6.05), 0.15, 0.6, b.m("nacelle", (0.86, 0.86, 0.82)), segs=12, axis="Y")
    b.box((0, 0.55, 6.05), (0.02, 0.4, 0.35), b.m("fin", ORANGE))
    for k in range(3):
        a = k / 3 * 6.28 + 0.3
        ob = b.box((math.cos(a) * 0.7, -0.32, 6.05 + math.sin(a) * 0.7), (1.3, 0.03, 0.14), b.m("blade", (0.92, 0.92, 0.90)))
        ob.rotation_euler = (0, -a, 0)
    b.box((0.2, 0, 0.3), (0.3, 0.2, 0.4), b.m("box", GRAPH))
    return 6.8, 1.2


def k_stakes(b):
    """Survey stakes: a line of four wooden stakes with orange flagging tape, a tripod benchmark at one end."""
    for k in range(4):
        y = -1.5 + k * 1.0
        b.line((0, y, 0), (0.02, y, 0.8), 0.025, b.m("stake", (0.60, 0.48, 0.32)), segs=4)
        b.box((0.06, y, 0.75), (0.12, 0.01, 0.06), b.m("flag", ORANGE))
    for k in range(3):
        a = k / 3 * 6.28
        b.line((math.cos(a) * 0.35, 2.0 + math.sin(a) * 0.35, 0.0), (0, 2.0, 1.2), 0.02, b.m("tri", GRAPH), segs=3)
    b.cyl((0, 2.0, 1.25), 0.06, 0.1, b.m("prism", ORANGE), segs=8)
    return 1.3, 2.4


def k_cache(b):
    """A supply cache: a locker box on a concrete pad, a solar lid, a keypad (amber), stencil stripe."""
    b.box((0, 0, 0.08), (1.2, 0.9, 0.16), b.m("conc", CONC))
    b.box((0, 0, 0.6), (1.0, 0.7, 0.9), b.m("locker", (0.40, 0.44, 0.40)))
    ob = b.box((0, 0.05, 1.08), (1.0, 0.75, 0.04), b.m("panel", (0.14, 0.18, 0.28)))
    ob.rotation_euler = (math.radians(-8), 0, 0)
    b.box((0.3, -0.36, 0.75), (0.12, 0.02, 0.16), b.m("keypad", AMBER), glow=True)
    b.box((0, -0.36, 0.4), (0.8, 0.01, 0.1), b.m("stripe", ORANGE))
    return 1.15, 0.8


def k_milestone(b):
    """A distance milestone: a squat concrete post, its face painted with a direction band and a reflector."""
    b.box((0, 0, 0.45), (0.3, 0.3, 0.9), b.m("conc", CONC))
    b.box((0, -0.16, 0.7), (0.28, 0.02, 0.18), b.m("band", ORANGE))
    b.box((0, -0.16, 0.45), (0.12, 0.02, 0.06), b.m("refl", AMBER), glow=True)
    b.box((0, 0, 0.92), (0.32, 0.32, 0.04), b.m("cap", (0.48, 0.46, 0.42)))
    return 0.95, 0.3


def k_pipeline(b):
    """A 10 m run of above-ground pipe on concrete saddles, a flange and a valve wheel at the middle; runs east-west."""
    p = b.m("pipe", (0.54, 0.50, 0.44))
    ob = b.cyl((0, 0, 0.7), 0.25, 10.0, p, segs=16, axis="X")
    for x in (-4.5, -1.5, 1.5, 4.5):
        b.box((x, 0, 0.3), (0.4, 0.7, 0.6), b.m("saddle", CONC))
    b.cyl((0, 0, 0.7), 0.32, 0.12, b.m("flange", GRAPH), segs=16, axis="X")
    b.cyl((0.3, 0, 1.12), 0.05, 0.3, b.m("stem", GRAPH), segs=6)
    b.cyl((0.3, 0, 1.28), 0.18, 0.03, b.m("wheel", ORANGE), segs=12)
    b.box((2.8, 0.0, 0.96), (0.6, 0.02, 0.15), b.m("rust", T.RUST))
    return 1.3, 5.0


def k_sensor(b):
    """A seismic sensor: a buried pod with a short whip antenna and a small solar plate, flagged so nobody drives on it."""
    b.cyl((0, 0, 0.06), 0.2, 0.12, b.m("pod", GRAPH), segs=12)
    b.line((0.05, 0, 0.12), (0.05, 0, 1.0), 0.008, b.m("whip", GRAPH), segs=3)
    ob = b.box((-0.3, 0.1, 0.12), (0.3, 0.25, 0.02), b.m("panel", (0.14, 0.18, 0.28)))
    ob.rotation_euler = (math.radians(20), 0, 0)
    b.line((0.4, -0.3, 0), (0.4, -0.3, 0.9), 0.012, b.m("stick", (0.60, 0.48, 0.32)), segs=3)
    b.box((0.46, -0.3, 0.85), (0.12, 0.01, 0.08), b.m("flag", ORANGE))
    b.cyl((0.05, 0, 0.14), 0.03, 0.03, b.m("led", (0.40, 0.95, 0.55)), segs=6, glow=True)
    return 1.0, 0.5


INFRA = {
    "inf_weather": (k_weather, ["clue", "use"], 1.4, 1.2),
    "inf_relay": (k_relay, ["signal", "landmark", "light"], 6.4, 6.4),
    "inf_turbine": (k_turbine, ["power", "landmark"], 2.0, 1.4),
    "inf_stakes": (k_stakes, ["trail", "clue"], 1.0, 5.0),
    "inf_cache": (k_cache, ["loot", "use", "light"], 1.4, 1.2),
    "inf_milestone": (k_milestone, ["trail", "light"], 0.5, 0.5),
    "inf_pipeline": (k_pipeline, ["cover", "trail"], 10.2, 1.0),
    "inf_sensor": (k_sensor, ["clue"], 1.2, 1.0),
}
T.KINDS.update(INFRA)


if __name__ == "__main__":
    T.main()
