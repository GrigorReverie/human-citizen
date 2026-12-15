# Cutaway: roof off, near hull + every interior partition cut at knee height (kit rule), far hull lining kept full height.
import bpy, bmesh
from mathutils import Vector
import t22_ext as E
from t22_ext import CUT, CEIL

def _bb(o):
    bb = [o.matrix_world @ Vector(v) for v in o.bound_box]
    return (Vector((min(v.x for v in bb), min(v.y for v in bb), min(v.z for v in bb))),
            Vector((max(v.x for v in bb), max(v.y for v in bb), max(v.z for v in bb))))

def bake_cut(o, z, capmat):
    """apply modifiers, drop everything above z, cap the cut with capmat."""
    dg = bpy.context.evaluated_depsgraph_get()
    eo = o.evaluated_get(dg)
    me = bpy.data.meshes.new_from_object(eo, preserve_all_data_layers=True, depsgraph=dg)
    me.transform(o.matrix_world)
    bm = bmesh.new(); bm.from_mesh(me)
    if not bm.verts: bm.free(); return None
    zmin = min(v.co.z for v in bm.verts); zmax = max(v.co.z for v in bm.verts)
    if zmin >= z - 1e-4: bm.free(); return None
    if zmax > z:
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        r = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, 0, z), plane_no=(0, 0, 1), clear_outer=True)
        ce = [e for e in r['geom_cut'] if isinstance(e, bmesh.types.BMEdge)]
        if ce:
            fr = bmesh.ops.holes_fill(bm, edges=ce, sides=0)
            if capmat.name not in [mm.name for mm in me.materials if mm]: me.materials.append(capmat)
            mi = [mm.name if mm else '' for mm in me.materials].index(capmat.name)
            for f in fr['faces']: f.material_index = mi; f.smooth = False
    bm.to_mesh(me); bm.free()
    no = bpy.data.objects.new(o.name + '_c', me); bpy.context.scene.collection.objects.link(no)
    for k in o.keys():
        try: no[k] = o[k]
        except Exception: pass
    return no

def apply(capmat, near_y=-1.9):
    bpy.context.view_layer.update()
    # cutter for the outer hull and the exterior bits: everything above the ceiling + the near side above the knee
    top = E.bx('cc_top', (0, 0, CEIL + 10.0 + 0.06), (60, 60, 20), None, 0)
    side = E.bx('cc_side', (0, near_y - 10, CUT + 10), (60, 20, 20), None, 0)
    rear = E.bx('cc_rear', (-6.45 - 10, 0, CUT + 10), (20, 60, 20), None, 0)
    nose = E.bx('cc_nose', (5.3 + 10, -1.0 - 10, CUT + 10), (20, 20, 20), None, 0)
    for c in (top, side, rear, nose): c.hide_render = True; c.hide_viewport = True
    objs = [o for o in bpy.context.scene.objects if o.type in ('MESH', 'CURVE', 'FONT') and not o.hide_render]
    for o in objs:
        if o.get('ceiling') or o.get('pod') or o.get('canopy'):
            bpy.data.objects.remove(o, do_unlink=True); continue
        b0, b1 = _bb(o)
        in_top = b0.z > CEIL + 0.06
        in_side = (b1.y < near_y or b1.x < -6.45) and b0.z > CUT
        if in_top or in_side:
            bpy.data.objects.remove(o, do_unlink=True); continue
        hits_top = b1.z > CEIL + 0.07
        hits_side = b0.y < near_y and b1.z > CUT
        hits_rear = b0.x < -6.45 and b1.z > CUT and not o.get('cls')
        hits_nose = o.name.startswith('HULL')
        cls = o.get('cls')
        if o.get('cutq') or (cls == 'unique' and b1.y < -1.8 and o.get('ext') is None) or (cls == 'unique' and b0.y < -1.0 and b1.z > CUT and o.name.startswith('ck_')):
            if o.type == 'MESH' and b1.z > CUT:
                bake_cut(o, CUT, capmat); bpy.data.objects.remove(o, do_unlink=True)
            continue
        if b1.y < near_y and b1.z > CUT and o.type == 'MESH' and not hits_top:
            bake_cut(o, CUT, capmat); bpy.data.objects.remove(o, do_unlink=True); continue
        if (hits_top or hits_side or hits_rear) and o.type == 'MESH':
            for c, h in ((top, hits_top), (side, hits_side), (rear, hits_rear), (nose, hits_nose)):
                if h:
                    b = o.modifiers.new('cc_' + c.name, 'BOOLEAN'); b.object = c; b.operation = 'DIFFERENCE'; b.solver = 'EXACT'
        elif (hits_top or hits_side or hits_rear):
            bpy.data.objects.remove(o, do_unlink=True)
