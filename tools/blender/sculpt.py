"""Sculpture par champs de distance (numpy) -> high poly -> low poly + UV + bake Cycles -> atlas de kit.

Repère : celui de Godot (Y en haut, -Z devant), en mètres. Chaque pièce a son pivot à l'origine.
Un kit = un .glb sans matériau + un atlas partagé (albedo, ORM, normale, émission) => un seul matériau par kit.
"""
import math, os, sys, time
import numpy as np
from scipy.ndimage import map_coordinates, gaussian_filter
from skimage.measure import marching_cubes
import bpy

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
V = lambda *a: np.array(a, dtype=np.float32)

# --- matières : (rugosité, métal, émission, type de détail)
MAT = {
    "peau": (0.62, 0, 0, "peau"), "bois": (0.78, 0, 0, "bois"), "metal": (0.36, 1, 0, "metal"),
    "fer": (0.52, 0.9, 0, "metal"), "pierre": (0.9, 0, 0, "pierre"), "tissu": (0.95, 0, 0, "tissu"),
    "cuir": (0.7, 0, 0, "peau"), "os": (0.66, 0, 0, "peau"), "lueur": (0.4, 0, 1.0, "lisse"),
    "cristal": (0.12, 0, 0.35, "lisse"), "lisse": (0.3, 0, 0, "lisse"), "poil": (0.92, 0, 0, "poil"),
}


def rot(axis, deg):
    a = math.radians(deg); c, s = math.cos(a), math.sin(a)
    return {"x": np.array([[1, 0, 0], [0, c, -s], [0, s, c]]), "y": np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]), "z": np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])}[axis].astype(np.float32)


class Sculpt:
    """Accumule des primitives. k = rayon de fusion douce (0 = union nette). sub=True creuse."""

    def __init__(self):
        self.p = []

    def _add(self, f, lo, hi, col, mat, k, sub):
        self.p.append((f, np.minimum(lo, hi), np.maximum(lo, hi), V(*col), mat, k, sub)); return self

    def ball(self, c, r, col=(1, 1, 1), mat="peau", k=0.02, sub=False):
        c = V(*c); r = V(*(r if hasattr(r, "__len__") else (r, r, r)))
        def f(P):
            q = (P - c); k0 = np.linalg.norm(q / r, axis=-1); k1 = np.linalg.norm(q / (r * r), axis=-1)
            return k0 * (k0 - 1) / np.maximum(k1, 1e-6)
        return self._add(f, c - r, c + r, col, mat, k, sub)

    def limb(self, a, b, r1, r2=None, col=(1, 1, 1), mat="peau", k=0.02, sub=False):
        a, b = V(*a), V(*b); r2 = r1 if r2 is None else r2; ab = b - a; L = float(ab @ ab) + 1e-9; m = max(r1, r2)
        def f(P):
            t = np.clip(((P - a) @ ab) / L, 0, 1)
            return np.linalg.norm(P - a - t[..., None] * ab, axis=-1) - (r1 + (r2 - r1) * t)
        return self._add(f, np.minimum(a, b) - m, np.maximum(a, b) + m, col, mat, k, sub)

    def path(self, pts, radii, col=(1, 1, 1), mat="peau", k=0.02):
        for i in range(len(pts) - 1):
            self.limb(pts[i], pts[i + 1], radii[i], radii[i + 1], col, mat, k)
        return self

    def box(self, c, half, col=(1, 1, 1), mat="bois", k=0.0, r=0.01, R=None, sub=False, taper=0.0):
        c, h = V(*c), V(*half); R = np.eye(3, dtype=np.float32) if R is None else R
        ext = np.abs(R) @ (h * (1 + abs(taper)))
        def f(P):
            q = (P - c) @ R
            s = 1 + taper * q[..., 1] / h[1]
            q = np.stack([q[..., 0] / s, q[..., 1], q[..., 2] / s], -1)
            d = np.abs(q) - (h - r)
            return np.linalg.norm(np.maximum(d, 0), axis=-1) + np.minimum(d.max(-1), 0) - r
        return self._add(f, c - ext, c + ext, col, mat, k, sub)

    def cyl(self, c, rad, half, col=(1, 1, 1), mat="bois", k=0.0, r=0.008, R=None, sub=False, taper=0.0, hollow=0.0):
        """Cylindre d'axe Y local. hollow = épaisseur de paroi (tube)."""
        c = V(*c); R = np.eye(3, dtype=np.float32) if R is None else R
        m = rad * (1 + abs(taper)); ext = np.abs(R) @ V(m, half, m)
        def f(P):
            q = (P - c) @ R
            rr = rad * (1 + taper * q[..., 1] / half)
            l = np.hypot(q[..., 0], q[..., 2]) - rr
            if hollow: l = np.abs(l + hollow / 2) - hollow / 2
            d = np.stack([l + r, np.abs(q[..., 1]) - half + r], -1)
            return np.linalg.norm(np.maximum(d, 0), axis=-1) + np.minimum(d.max(-1), 0) - r
        return self._add(f, c - ext, c + ext, col, mat, k, sub)

    def ring(self, c, R0, r0, col=(1, 1, 1), mat="fer", k=0.0, R=None):
        c = V(*c); R = np.eye(3, dtype=np.float32) if R is None else R; ext = np.abs(R) @ V(R0 + r0, r0, R0 + r0)
        def f(P):
            q = (P - c) @ R
            return np.hypot(np.hypot(q[..., 0], q[..., 2]) - R0, q[..., 1]) - r0
        return self._add(f, c - ext, c + ext, col, mat, k, False)

    def mesh(self, res=110, rough=0.0, freq=6.0, facet=0.0, seed=0):
        """Évalue la grille et extrait la surface. rough = amplitude du bruit de forme, facet = aspect taillé."""
        lo = np.min([p[1] for p in self.p if not p[6]], 0) - 0.03 - rough; hi = np.max([p[2] for p in self.p if not p[6]], 0) + 0.03 + rough
        h = float((hi - lo).max()) / res
        n = np.ceil((hi - lo) / h).astype(int) + 1
        g = np.stack(np.meshgrid(*[lo[i] + np.arange(n[i]) * h for i in range(3)], indexing="ij"), -1).astype(np.float32)
        rng = np.random.default_rng(seed)
        D = None
        for f, _, _, col, mat, k, sub in self.p:
            d = f(g).astype(np.float32)
            if sub: D = np.maximum(D, -d)
            elif D is None: D = d
            elif k > 0:
                t = np.clip(0.5 + 0.5 * (D - d) / k, 0, 1); D = D * (1 - t) + d * t - k * t * (1 - t)
            else: D = np.minimum(D, d)
        if facet:
            # Coupe par des plans aléatoires : aspect cristal / caillou taillé.
            c = (lo + hi) / 2; e = (hi - lo) / 2
            for _ in range(int(14)):
                u = rng.normal(size=3); u /= np.linalg.norm(u)
                D = np.maximum(D, (g - c) @ u.astype(np.float32) - float(np.abs(u) @ e) * rng.uniform(facet, 1.0))
        # Micro-relief : des plans parfaitement plats font dérailler la décimation.
        D = D + 0.25 * h * noise3(g / h * 0.21, seed + 5)
        if rough:
            D = D + rough * noise3(g * freq, seed) + rough * 0.4 * noise3(g * freq * 2.7, seed + 1)
        v, faces, nrm, _ = marching_cubes(D, 0.0)
        S = gaussian_filter(D, 1.6)
        lap = map_coordinates(S - D, v.T, order=1) / h  # >0 : creux, <0 : arête (signe corrigé dessous)
        P = lo + v * h
        P = P.astype(np.float32)
        ds, cols, mats = [], [], []
        for f, _, _, col, mat, k, sub in self.p:
            if sub: continue
            ds.append(f(P)); cols.append(col); mats.append(MAT[mat])
        ds = np.stack(ds, -1); w = np.exp(-np.maximum(ds - ds.min(-1, keepdims=True), 0) / (0.35 * h + 0.002)); w /= w.sum(-1, keepdims=True)
        C = w @ np.stack(cols); M = w @ np.array([m[:3] for m in mats], dtype=np.float32)
        kinds = np.array([m[3] for m in mats])[ds.argmin(-1)]
        curv = np.clip(lap * 3.0, -1, 1)
        C, M = detail(P, C, M, kinds, curv, seed)
        return P, faces, np.clip(C, 0, 1), np.clip(M, 0, 1)


def noise3(P, seed=0):
    """Bruit de valeur lissé, vectorisé, dans [-1, 1]."""
    rng = np.random.default_rng(1000 + seed); T = rng.uniform(-1, 1, (32, 32, 32)).astype(np.float32)
    s = P.shape[:-1]
    return map_coordinates(T, (P.reshape(-1, 3).T + 7.3) % 32, order=1, mode="grid-wrap").reshape(s)


ENCRE = V(.16, .10, .10)


def detail(P, C, M, kinds, curv, seed):
    """Peinture à la main : aplats, une touche d'ombre et une de lumière, quelques traits d'encre. Aucun bruit photo."""
    st = lambda a, b, x: np.clip((x - a) / (b - a), 0, 1)[:, None]
    n1 = noise3(P * 9, seed + 2); lav = noise3(P * 3.5, seed + 4)
    out = C * (1 + .05 * np.sign(lav)[:, None] * st(.12, .16, np.abs(lav)))  # deux passages de lavis
    # Lumière peinte par le haut, ombre teintée violet par le bas des formes (indépendant des lampes, très léger).
    edge = st(.34, .44, curv); pit = st(.40, .62, -curv)
    out = out * (1 + .22 * edge); out = out * (1 - .80 * pit) + ENCRE * .80 * pit
    vie = st(-.25, .35, n1)
    for kind in np.unique(kinds):
        m = kinds == kind; p = P[m]
        if kind == "bois": ligne = st(.60, .68, noise3(p * V(60, 5, 60), 9))
        elif kind == "poil": ligne = st(.66, .74, noise3(p * V(75, 75, 13), 11))
        elif kind == "metal": ligne = 0 * p[:, :1]; f = noise3(p * V(9, 16, 9) + p[:, 1:2] * 7, seed + 6); out[m] = out[m] * (1 + .30 * st(.20, .26, f) - .24 * st(.14, .20, -f))
        elif kind == "pierre": ligne = st(.90, .96, 1 - np.abs(noise3(p * 11, seed + 7)) * 2.6) * st(.0, .2, noise3(p * 6, seed + 8)) * .8
        elif kind == "tissu": ligne = st(.72, .80, noise3(p * V(34, 7, 34), 12)) * .7
        else: ligne = 0 * p[:, :1]
        ligne = ligne * vie[m] * .62; out[m] = out[m] * (1 - ligne) + out[m] * V(.42, .36, .42) * ligne
    return out, M


# ---------------------------------------------------------------- Blender

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene; s.render.engine = "CYCLES"; s.cycles.device = "CPU"
    s.cycles.use_denoising = False
    s.world = bpy.data.worlds.new("w")
    return s


def to_blender(P):
    return np.stack([P[:, 0], -P[:, 2], P[:, 1]], -1)


def add_mesh(name, P, F):
    me = bpy.data.meshes.new(name); me.from_pydata(to_blender(P).tolist(), [], F.tolist()); me.update()
    ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
    me.shade_smooth()
    return ob


def emit_material(name, attr):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    o = nt.nodes.new("ShaderNodeOutputMaterial"); e = nt.nodes.new("ShaderNodeEmission"); a = nt.nodes.new("ShaderNodeAttribute")
    a.attribute_name = attr; nt.links.new(a.outputs["Color"], e.inputs["Color"]); nt.links.new(e.outputs[0], o.inputs[0])
    return m


def diffuse_material():
    m = bpy.data.materials.new("d"); m.use_nodes = True
    return m


def bake_part(name, data, tris, px, cage=0.02, seul=False):
    """Bake high -> low. Renvoie (objet low, images {a, m, n, o} en tableaux)."""
    sc = bpy.context.scene; P, F, C, M = data
    hi = add_mesh(name + "_hi", P, F)
    for attr, val in (("col", C), ("orm", M)):
        at = hi.data.attributes.new(attr, "FLOAT_COLOR", "POINT")
        at.data.foreach_set("color", np.concatenate([val, np.ones((len(val), 1))], 1).astype(np.float32).ravel())
    lo = add_mesh(name, P, F)
    bpy.context.view_layer.objects.active = lo; lo.select_set(True)
    md = lo.modifiers.new("d", "DECIMATE"); md.ratio = min(1.0, tris / max(len(F), 1)); bpy.ops.object.modifier_apply(modifier="d")
    lo.data.shade_smooth()
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=0.02, scale_to_bounds=False)
    bpy.ops.uv.pack_islands(margin=0.02, rotate=True)
    bpy.ops.object.mode_set(mode="OBJECT")
    img = bpy.data.images.new("bake", px, px, float_buffer=True, alpha=False); img.colorspace_settings.name = "Non-Color"
    lm = diffuse_material(); nt = lm.node_tree; tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = img; nt.nodes.active = tn
    lo.data.materials.clear(); lo.data.materials.append(lm)
    hi.select_set(True); lo.select_set(True); bpy.context.view_layer.objects.active = lo
    size = float(np.ptp(P, axis=0).max())
    b = sc.render.bake; b.use_selected_to_active = True; b.cage_extrusion = size * cage; b.max_ray_distance = size * cage * 2.5; b.margin = max(4, px // 64)
    out = {}
    mats = {"a": emit_material("a", "col"), "m": emit_material("m", "orm"), "n": diffuse_material(), "o": diffuse_material()}
    for key, typ, spp in (("a", "EMIT", 8), ("m", "EMIT", 1), ("n", "NORMAL", 4), ("o", "AO", 48)):
        hi.data.materials.clear(); hi.data.materials.append(mats[key]); sc.cycles.samples = spp
        sc.world.light_settings.distance = size * 0.5
        # seul : le low poly, posé sur le même volume, ne doit pas faire d'ombre au high poly.
        if seul: lo.visible_diffuse = lo.visible_glossy = lo.visible_shadow = lo.visible_transmission = False
        bpy.ops.object.bake(type=typ)
        buf = np.empty(px * px * 4, dtype=np.float32); img.pixels.foreach_get(buf); out[key] = buf.reshape(px, px, 4)[..., :3].copy()
    bpy.data.objects.remove(hi, do_unlink=True); lo.select_set(False); bpy.data.images.remove(img)
    return lo, out


def save_webp(path, arr, quality=90):
    from PIL import Image
    a = (np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8)[::-1]
    os.makedirs(os.path.dirname(path), exist_ok=True)
    Image.fromarray(a).save(path, quality=quality, method=4, exact=True)


def srgb(x):
    x = np.clip(x, 0, 1); return np.where(x <= 0.0031308, x * 12.92, 1.055 * np.power(x, 1 / 2.4) - 0.055)


def build_kit(kit, parts, atlas=2048):
    """parts : {nom: (Sculpt, {res, rough, freq, facet, tris, px})}. Couleurs des sculptures en sRGB."""
    t0 = time.time(); reset()
    A = np.zeros((atlas, atlas, 3), np.float32); O = np.ones_like(A); Nn = np.zeros_like(A) + V(0.5, 0.5, 1); E = np.zeros_like(A)
    order = sorted(parts, key=lambda k: -parts[k][1].get("px", 256))
    x = y = shelf = 0; lows = []
    for name in order:
        sc, o = parts[name]; px = o.get("px", 256)
        if x + px > atlas: x = 0; y += shelf; shelf = 0
        if y + px > atlas: raise SystemExit(f"atlas {kit} plein à {name}")
        shelf = max(shelf, px)
        data = sc.mesh(o.get("res", 110), o.get("rough", 0), o.get("freq", 6), o.get("facet", 0), o.get("seed", 0))
        lo, im = bake_part(name, data, o.get("tris", 500), px, seul=o.get("seul", False))
        ao = np.clip(im["o"][..., :1] * 1.05, 0, 1); sl = (slice(y, y + px), slice(x, x + px))
        # L'occlusion devient un aplat d'ombre violette à bord net.
        aob = gaussian_filter(ao[..., 0], px / 110)[..., None]; om = np.clip((aob - .42) / .07, 0, 1)
        # Les yeux et la gelée restent purs ; les membranes fines aussi (ao=0).
        om = np.maximum(om, (im["m"][..., :1] < .32) * 1.0) if o.get("ao", 1) else om * 0 + 1; A[sl] = im["a"] * (V(.66, .58, .68) * (1 - om) + om); O[sl] = np.concatenate([ao, im["m"][..., :1], im["m"][..., 1:2]], -1)
        Nn[sl] = im["n"]; E[sl] = im["a"] * im["m"][..., 2:3]
        uv = lo.data.uv_layers[0].data; b = np.empty(len(uv) * 2, np.float32); uv.foreach_get("uv", b); b = b.reshape(-1, 2)
        b = (b * px + V(x, y)) / atlas; uv.foreach_set("uv", b.ravel()); x += px
        lows.append(lo); print(f"  {kit}/{name}: {len(data[1])} -> {len(lo.data.polygons)} tris, {time.time()-t0:.0f}s", flush=True)
    for ob in lows: ob.data.materials.clear(); ob.select_set(True)
    os.makedirs(f"{ROOT}/assets/models", exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=f"{ROOT}/assets/models/{kit}.glb", export_format="GLB", use_selection=True, export_materials="NONE", export_tangents=True, export_yup=True, export_apply=False, export_animations=False)
    T = f"{ROOT}/assets/textures/kit_{kit}"
    save_webp(T + "_a.webp", A); save_webp(T + "_orm.webp", O); save_webp(T + "_n.webp", Nn, 94)
    if E.max() > 0.02: save_webp(T + "_e.webp", E)
    print(f"{kit}: {len(lows)} pièces, atlas {atlas}, {time.time()-t0:.0f}s", flush=True)
