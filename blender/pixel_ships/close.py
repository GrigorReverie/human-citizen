"""The close view of the ships (ZoomDetail): every picture of a parked ship and of her rooms again at 2 cm a dot, with the same
small things on her plates as the town's close view (rivets, seams, wear: blender/pixel_town/close.py).

  SHIP_AO=7 python3 blender/pixel_ships/close.py <cells dir> brask:body|brask:ramp|brask:pods|brask:main|brask:up|brask:bits|mule:parked|mule:cut
Writes <piece>.npz for blender/zoom/pack_fine.py. A new ship joins with a few lines here.
"""
import importlib.util
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT, WHAT = sys.argv[1], sys.argv[2]
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "pixel_town"))
os.environ["SHIP_SS"] = "2"
import town as T  # noqa: E402
spec = importlib.util.spec_from_file_location("town_close", os.path.join(HERE, "..", "pixel_town", "close.py"))
CL = importlib.util.module_from_spec(spec)
spec.loader.exec_module(CL)
C = T.C
FINE = 0.02
NAMES = {"p_body": "brask_landed", "c_main": "brask_main_cut", "c_up": "brask_up_cut"}


def put(name, col, anchor):
    np.savez_compressed(os.path.join(OUT, name + ".npz"), col=col, anchor=np.array(anchor, float), mpp=FINE)
    print("FINE", name, col.shape[1], "x", col.shape[0], flush=True)


def main():
    os.makedirs(OUT, exist_ok=True)
    ship, job = WHAT.split(":")
    sc = C.reset()
    sc.cycles.transparent_max_bounces = 8
    C.SS = T.SS = 2
    C.CLOSE[0] = CL.surface
    tmp = "/tmp/ship_close_%d.exr" % os.getpid()
    if ship == "brask":
        import brask as BR
        BR.MPP = FINE
        BR.keep = lambda out, name, r, **k: put(NAMES.get(name, "brask_" + name[2:]), r[0], r[2])
        if job == "body":
            BR.do_body(sc, tmp, OUT)
        elif job == "ramp":
            BR.do_ramp(sc, tmp, OUT, (0, 8))            # (the steps between pass in a second)
        elif job == "pods":
            BR.do_pods(sc, tmp, OUT, (0,))
        else:
            import brask_decks as D
            C.CLOSE[0] = None                           # (the rooms paint their own plates, as the Mule does)
            D.BR.MPP, D.BR.keep = BR.MPP, BR.keep
            if job == "bits":
                D.do_bits(sc, tmp, OUT)
            else:
                D.do_deck(sc, tmp, OUT, job)            # main | up
    else:
        import mule as M
        C.CLOSE[0] = None                               # (she paints her own plates, fine enough for this)
        M.SS = 2
        states = [("mule_landed", {"ramp": 0.0}), ("mule_shut", {"ramp": 1.0})] if job == "parked" else [("mule_landed_cut", {"ramp": 0.0, "cut": True}), ("mule_shut_cut", {"ramp": 1.0, "cut": True})]
        for n, st in states:
            b = M.make({"tilt": 0.0, "gear": True, **st})
            M.camera(1380, 1140, FINE, 60, 2)
            col, _, anc = M.shoot(b, sc, tmp, 1380, 1140, FINE, 60, True)
            put(n, col, anc)


if __name__ == "__main__":
    main()
