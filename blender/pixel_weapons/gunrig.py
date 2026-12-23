# hang a weapon and its holster on a person's rig (captain, crew, anyone with the same bones)
import bpy, math, json
from mathutils import Vector, Matrix
import gunlib
PALM = {'R': Vector((-0.030, 0.080, 0.004)), 'L': Vector((0.030, 0.080, 0.004))}     # palm centre in the wrist bone's frame
HOL_AT = Vector((-0.112, -0.070, 0.0)); HOL_T = 0.50; HOL_AIM = Vector((0.02, 0.06, -1.0))
Z = Vector((0, 0, 1))
SCALE = 1.2                        # drawn a fifth larger than life: at the game's pixel size a true 23 cm weapon is lost
HAND_FROM = 3                      # g_draw: from this frame on the weapon is out of the holster


def holster_at(P):
    """(grip point, barrel direction, weapon up) of a weapon in the right thigh holster, in rig space"""
    b1 = P['upperleg01.R'].head; b2 = P['upperleg02.R'].tail; d = (b2 - b1).normalized()
    q = Z.rotation_difference(-d)
    return b1 + d*(HOL_T*(b2 - b1).length) + q @ HOL_AT, (q @ HOL_AIM).normalized(), q @ Vector((0, 1, 0.0))


def frame4(pos, f, up):
    l = up.cross(f).normalized(); u = f.cross(l)
    m = Matrix((f, l, u)).transposed().to_4x4(); m.translation = pos; return m


def hand_matrix():
    """the weapon in the wrist bone's frame (the inverse of gunmoves.hand_R)"""
    y = Vector((0.93, 0.0, -0.37)).normalized(); x = Vector((0.0, -1.0, 0.0))
    W = Matrix((x, y, x.cross(y))).transposed()
    m = W.transposed().to_4x4(); m.translation = PALM['R']; return m


def _on(o, rig, bone, mw):
    o.parent = rig; o.parent_type = 'BONE'; o.parent_bone = bone; o.matrix_world = mw


class Gun:
    def __init__(self, rig, kind, tone='brown', idle_frame=None):
        s = bpy.context.scene
        if idle_frame is not None: s.frame_set(idle_frame)
        P = rig.pose.bones; mw = rig.matrix_world
        self.h = gunlib.build(kind, 'gunh'); self.t = gunlib.build(kind, 'gunt')
        bpy.context.view_layer.update()
        _on(self.h['root'], rig, 'wrist.R', mw @ P['wrist.R'].matrix @ hand_matrix())
        hm = mw @ frame4(*holster_at(P))
        _on(self.t['root'], rig, 'upperleg01.R', hm)
        e = bpy.data.objects.new('hol_root', None); s.collection.objects.link(e)
        self.hol = gunlib.holster(kind, self.t, tone)
        for o in self.hol: o.parent = e
        _on(e, rig, 'upperleg01.R', hm)
        for r in (self.h['root'], self.t['root'], e): r.scale = [v*SCALE for v in r.scale]
        bpy.context.view_layer.update()

    def objs(self, d): return [o for k in ('parts', 'slide', 'mag') for o in d[k]]

    def show(self, mv, i, u=None):
        """hand or holster, for frame i of a move"""
        out = mv.startswith('g_') and not (mv == 'g_draw' and i < HAND_FROM)
        for o in self.objs(self.h): o.hide_render = not out
        for o in self.objs(self.t): o.hide_render = out
        r = mv in ('g_reload', 'g_kreload')
        for o in self.h['mag']: o.hide_render = not out or r and 2 <= i <= 4
        kick = {1: -0.030, 2: -0.012}.get(i, 0.0) if mv in ('g_fire', 'g_kneel') else (-0.030 if r and 1 <= i <= 5 else 0.0)
        for o in self.h['slide']: o.location.x = kick
        return out

    def muzzle(self):
        m = self.h['muzzle']; return self.h['root'].matrix_world @ Vector((m[0], 0, m[1]))
