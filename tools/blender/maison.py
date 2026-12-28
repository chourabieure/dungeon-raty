"""La forge-boutique et sa cave : géométrie, UV1 répétée (matières), UV2 dépliée (lumière), lightmaps bakées dans Cycles.
Deux lightmaps : le jour + les bougies, et le feu du fourneau (modulé en temps réel dans le jeu).
Usage : python3 tools/blender/maison.py [spp]
"""
import sys, os, math; sys.path.insert(0, os.path.dirname(__file__))
import numpy as np, bpy
from sculpt import reset, ROOT, save_webp, srgb, V
SPP = int(sys.argv[1]) if len(sys.argv) > 1 else 192
LM = 1536
TILE = {"planches": .5, "pierre": .5, "enduit": .4, "poutre": .5, "roche": .30}
TEINTE = {"planches": (.30, .19, .11), "pierre": (.30, .29, .28), "enduit": (.62, .54, .42), "poutre": (.20, .12, .07), "roche": (.22, .23, .24)}
parts = {"maison": [], "marches": [], "rampe": []}


def box(x0, y0, z0, x1, y1, z1, mat, obj="maison", jitter=0.0):
    parts[obj].append((min(x0, x1), min(y0, y1), min(z0, z1), max(x0, x1), max(y0, y1), max(z0, z1), mat))


H = 3.0; T = .30
# --- rez-de-chaussée : plancher percé par l'escalier (x -5.6..-1.6, z 2.55..4)
for a in ((-6, -4, 6, 2.55), (-1.6, 2.55, 6, 4), (-6, 2.55, -5.6, 4)): box(a[0], -.22, a[1], a[2], 0, a[3], "planches")
box(-6, H, -4, 6, H + .15, 4, "planches")
for x in (-4.6, -2.3, 0, 2.3, 4.6): box(x - .11, H - .26, -4, x + .11, H, 4, "poutre")
box(-6, H - .50, -.12, 6, H - .24, .12, "poutre")
for x in (-6, 0, 6):
    for z in (-3.9, 3.9): box(x - .13, 0, z - .13, x + .13, H, z + .13, "poutre")
def mur(x0, z0, x1, z1, trous=()):
    """Mur bas en pierre, haut enduit, avec ouvertures (a, b, y0, y1) le long du mur."""
    alongx = abs(x1 - x0) > abs(z1 - z0); lo, hi = (x0, x1) if alongx else (z0, z1); c = z0 if alongx else x0; s = 1 if c > 0 else -1
    cuts = sorted({lo, hi} | {t[0] for t in trous} | {t[1] for t in trous})
    for a, b in zip(cuts, cuts[1:]):
        gaps = [(t[2], t[3]) for t in trous if t[0] <= a and t[1] >= b]
        for y0, y1, m, th in ((-.2, 1.05, "pierre", T), (1.05, H, "enduit", T * .8)):
            segs = [(y0, y1)]
            for g0, g1 in gaps: segs = [q for p, r in segs for q in ((p, min(r, g0)), (max(p, g1), r)) if q[1] - q[0] > .01]
            for p, r in segs:
                if alongx: box(a, p, c, b, r, c + s * th, m)
                else: box(c, p, a, c + s * th, r, b, m)
mur(-6, -4, 6, -4, [(3.1, 4.3, 1.25, 2.25)]); mur(-6, 4, 6, 4, [(3.1, 4.3, 1.25, 2.25)]); mur(-6, -4, -6, 4); mur(6, -4, 6, 4, [(-.65, .65, 0, 2.1), (1.7, 2.9, 1.1, 2.2)])
for z in (-4.0, 4.0):
    s = 1 if z > 0 else -1
    for x in (3.1, 4.3, 3.7): box(x - .05, 1.2, z - .06, x + .05, 2.3, z + s * .22, "poutre")
    for y in (1.2, 2.25): box(3.05, y - .05, z - .1, 4.35, y + .05, z + s * .24, "poutre")
for z in (-.70, .70): box(5.90, 0, z - .08, 6.34, 2.2, z + .08, "poutre")
box(5.90, 2.1, -.78, 6.34, 2.26, .78, "poutre")
for z in (1.7, 2.3, 2.9): box(5.92, 1.05, z - .04, 6.28, 2.25, z + .04, "poutre")
for y in (1.08, 2.2): box(5.88, y - .05, 1.62, 6.3, y + .05, 2.98, "poutre")
box(6.3, -.2, -1.2, 8.2, -.02, 1.2, "pierre")
# cloison basse et rambarde
for z in (2.45,):
    for x in (-5.5, -4.55, -3.6, -2.65, -1.7): box(x - .045, 0, z - .045, x + .045, .85, z + .045, "poutre")
    box(-5.6, .82, z - .06, -1.6, .92, z + .06, "poutre"); box(-5.6, .40, z - .03, -1.6, .46, z + .03, "poutre")
# socle de pierre sous le fourneau
box(-5.2, 0, -4, -1.9, .06, -2.3, "pierre")
# --- cave
C = -2.8
box(-6.2, C - .25, -3.6, .6, C, 4.2, "pierre")
box(-6.5, C - .2, -3.6, -6, -.1, 4.3, "pierre"); box(0, C - .2, -3.6, .4, -.2, 4.3, "pierre"); box(-6, C - .2, 4, 0, -.1, 4.4, "pierre")
for a in ((-6.3, -4.05), (-1.95, .3)): box(a[0], C - .2, -3.8, a[1], -.1, -3.3, "pierre")
box(-4.05, C + 2.15, -3.8, -1.95, -.1, -3.3, "pierre")
for x in (-4.9, -3.0, -1.0): box(x - .1, -.42, -3.4, x + .1, -.22, 2.55, "poutre")
box(-4.15, C, -3.42, -3.93, C + 2.2, -3.12, "poutre"); box(-2.07, C, -3.42, -1.85, C + 2.2, -3.12, "poutre"); box(-4.35, C + 2.05, -3.45, -1.65, C + 2.3, -3.08, "poutre")
# boyau : amorce de la grotte (blocs irréguliers)
rng = np.random.default_rng(4)
box(-4.6, C - .3, -6.6, -1.4, C, -3.6, "roche")
for i in range(9):
    z = -3.75 - i * .33; j = rng.uniform(-.12, .12, 3)
    box(-4.6, C, z - .36, -3.95 + i * .05 + j[0], C + 2.5, z, "roche"); box(-2.05 - i * .05 + j[1], C, z - .36, -1.4, C + 2.5, z, "roche"); box(-4.4, C + 2.1 - i * .04 + j[2], z - .36, -1.6, C + 2.7, z, "roche")
box(-4.6, C, -6.9, -1.4, C + 2.6, -6.7, "roche")
# escalier
N = 12
for i in range(N):
    y = -i * 2.8 / N; x = -1.6 - i * .30
    box(x - .34, y - 2.8 / N - .05, 2.62, x + .02, y - 2.8 / N, 3.95, "planches", "marches")
box(-1.62, -.6, 2.55, -1.5, -.05, 4, "poutre")


def make(name, uv=True):
    vs, fs, mats, slots = [], [], [], list(TILE)
    for x0, y0, z0, x1, y1, z1, m in parts[name]:
        b = len(vs); vs += [(x, -z, y) for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)]
        # sommets : x y z binaires ; faces extérieures (sens trigo vu de dehors, repère Blender)
        for f in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)): fs.append([b + i for i in f]); mats.append(slots.index(m))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
    for s in slots:
        mt = bpy.data.materials.get(s) or bpy.data.materials.new(s); mt.use_nodes = True
        next(n for n in mt.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (*[c ** 2.2 for c in TEINTE[s]], 1); me.materials.append(mt)
    me.polygons.foreach_set("material_index", mats)
    import bmesh
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    u1 = me.uv_layers.new(name="UVMap")
    for p in me.polygons:
        k = TILE[slots[p.material_index]]; n = p.normal; ax = max(range(3), key=lambda i: abs(n[i]))
        vsz = [me.vertices[v].co for v in p.vertices]; ext = [max(c[i] for c in vsz) - min(c[i] for c in vsz) for i in range(3)]
        off = (p.index // 6 * .377) % 1 if slots[p.material_index] in ("poutre",) else 0
        for li in p.loop_indices:
            c = me.vertices[me.loops[li].vertex_index].co
            a, b = ((c.y, c.z), (c.x, c.z), (c.x, c.y))[ax]; ea, eb = ((ext[1], ext[2]), (ext[0], ext[2]), (ext[0], ext[1]))[ax]
            # Le fil du bois suit la longueur de la pièce.
            if slots[p.material_index] == "poutre" and eb > ea: a, b = b, a
            u1.data[li].uv = (a * k + off, b * k + off)
    return ob


sc = reset(); obs = [make(n) for n in parts]
rampe = obs[2]
import bmesh
me = rampe.data; bm = bmesh.new(); q = [(-1.6, 0, 2.55), (-1.6, 0, 4), (-5.2, -2.8, 4), (-5.2, -2.8, 2.55)]
bm.faces.new([bm.verts.new((x, -z, y)) for x, y, z in q]); bm.to_mesh(me); bm.free()
vis = obs[:2]
for ob in vis:
    ob.data.uv_layers.new(name="UV2"); ob.data.uv_layers.active_index = 1
bpy.ops.object.select_all(action="DESELECT")
for ob in vis: ob.select_set(True)
bpy.context.view_layer.objects.active = vis[0]
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=.002, scale_to_bounds=False); bpy.ops.uv.pack_islands(margin=.002); bpy.ops.object.mode_set(mode="OBJECT")

# Occulteurs : le mobilier du kit forge, placé comme dans le jeu (voir src/hub/forge_scene.gd).
MEUBLES = [("fourneau", -3.2, 0.06, -3.35, 0), ("soufflet", -4.75, .06, -2.9, 90), ("enclume", -2.2, 0, -.9, 90), ("baquet", -3.9, 0, -.9, 0), ("etabli", -5.55, 0, .7, 90), ("coffre", -.6, 0, -3.6, 0), ("comptoir", 1.5, 0, -1.4, 90), ("tonneau", 5.5, 0, 3.5, 0), ("tonneau", 5.45, 0, -3.5, 40), ("caisse", .7, 0, 3.6, 10), ("caisse", -.4, 0, 3.6, -8), ("caisse", .2, .5, 3.6, 30), ("tonneau", -.6, -2.8, 3.3, 0), ("caisse", -.5, -2.8, 2.2, 12), ("tonneau", -.55, -2.8, .4, 0)] + [("presentoir", x, 0, z, 0) for z in (-3.25, 3.25) for x in (2.7, 3.9, 5.0) if not (z > 0 and x == 5.0)] + [("presentoir", 3.8, 0, .0, 0)]
glb = f"{ROOT}/assets/models/forge.glb"
if os.path.exists(glb):
    bpy.ops.import_scene.gltf(filepath=glb); kit = {o.name: o for o in bpy.context.selected_objects}
    for n, x, y, z, r in MEUBLES:
        o = kit[n].copy(); bpy.context.collection.objects.link(o); o.rotation_mode = "XYZ"; o.location = (x, -z, y); o.rotation_euler = (0, 0, math.radians(r))
    for o in kit.values(): bpy.data.objects.remove(o)


def light(kind, pos, color, power, size=.1, **k):
    l = bpy.data.lights.new("l", kind); l.color = color; l.energy = power
    if kind == "POINT": l.shadow_soft_size = size
    if kind == "AREA": l.shape = "RECTANGLE"; l.size, l.size_y = size
    o = bpy.data.objects.new("l", l); o.location = (pos[0], -pos[2], pos[1]); bpy.context.collection.objects.link(o); o.rotation_euler = k.get("rot", (0, 0, 0)); return o
FEU = [light("POINT", (-3.2, 1.05, -2.55), (1, .40, .12), 130, .22), light("POINT", (-3.2, 1.15, -1.9), (1, .45, .16), 45, .3)]
R = math.radians
JOUR = [light("AREA", (6.45, 1.15, 0), (.72, .82, 1), 95, (1.3, 2.0), rot=(R(90), 0, R(90))), light("AREA", (6.5, 1.65, 2.3), (.72, .82, 1), 60, (1.1, 1.0), rot=(R(90), 0, R(90))),
        light("AREA", (3.7, 1.75, -4.4), (.72, .82, 1), 55, (1.1, .95), rot=(R(-90), 0, R(180))), light("AREA", (3.7, 1.75, 4.4), (.72, .82, 1), 55, (1.1, .95), rot=(R(90), 0, 0))]
JOUR += [light("POINT", p, (1, .62, .30), e, .06) for p, e in (((1.5, 2.15, -1.4), 34), ((3.8, 2.3, 1.6), 30), ((-5.5, 1.75, .9), 22), ((-1.2, 2.2, 1.2), 22), ((-5.6, -1.0, 1.0), 26), ((-.5, -1.0, -1.4), 24))]
JOUR += [light("POINT", (-3.0, -2.0, -5.7), (.25, .85, .75), 26, .3)]
sc.world.use_nodes = True; sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.0
img = bpy.data.images.new("lm", LM, LM, float_buffer=True, alpha=False); img.colorspace_settings.name = "Non-Color"
for s in TILE:
    nt = bpy.data.materials[s].node_tree; t = nt.nodes.new("ShaderNodeTexImage"); t.image = img; nt.nodes.active = t
sc.render.bake.margin = 6; sc.render.bake.use_selected_to_active = False
sc.cycles.samples = SPP; sc.cycles.max_bounces = 5; sc.cycles.sample_clamp_indirect = 6
from scipy.ndimage import median_filter, gaussian_filter
for name, on, off in (("jour", JOUR, FEU), ("feu", FEU, JOUR)):
    for l in on: l.hide_render = False
    for l in off: l.hide_render = True
    bpy.ops.object.select_all(action="DESELECT")
    for ob in vis: ob.select_set(True)
    bpy.context.view_layer.objects.active = vis[0]
    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT", "INDIRECT"}, use_clear=True)
    b = np.empty(LM * LM * 4, np.float32); img.pixels.foreach_get(b); b = b.reshape(LM, LM, 4)[..., :3]
    b = np.stack([median_filter(b[..., i], 3) for i in range(3)], -1)
    # Encodage racine, plage 0..4 : assez de précision dans les ombres sur 8 bits.
    save_webp(f"{ROOT}/assets/textures/maison_lm_{name}.webp", np.sqrt(np.clip(b / 4, 0, 1)), 95); print(name, "max", b.max(), "moy", b.mean(), flush=True)
bpy.ops.object.select_all(action="DESELECT")
for ob in obs: ob.data.uv_layers.active_index = 0; ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=f"{ROOT}/assets/models/maison.glb", export_format="GLB", use_selection=True, export_materials="PLACEHOLDER", export_tangents=True, export_yup=True, export_animations=False)
print("maison ok")
