"""Textures de roche raccordables, bakées dans Blender (Cycles).
Le bruit est évalué en 4D sur un tore : (u, v) -> (cos u, sin u, cos v, sin v). Résultat parfaitement raccordable.
Usage : python3 tools/blender/roches.py [style...]
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
import numpy as np, bpy
from scipy.ndimage import gaussian_filter
from sculpt import reset, save_webp, srgb, ROOT, V

PX = 1024


def bake_fields(seed):
    """Trois images flottantes de 3 champs : [fissures, dalles, gros bruit], [bruit moyen, fin, masque], [cailloux dist, id, veines]."""
    sc = reset(); sc.cycles.samples = 1
    bpy.ops.mesh.primitive_plane_add(size=1); ob = bpy.context.object
    mat = bpy.data.materials.new("m"); mat.use_nodes = True; ob.data.materials.append(mat); nt = mat.node_tree; N = nt.nodes; N.clear(); L = nt.links
    out = N.new("ShaderNodeOutputMaterial"); em = N.new("ShaderNodeEmission"); L.new(em.outputs[0], out.inputs[0])
    uv = N.new("ShaderNodeTexCoord"); sep = N.new("ShaderNodeSeparateXYZ"); L.new(uv.outputs["UV"], sep.inputs[0])
    def math_(op, a, b=None):
        n = N.new("ShaderNodeMath"); n.operation = op
        for i, x in enumerate((a, b)):
            if x is None: continue
            if isinstance(x, (int, float)): n.inputs[i].default_value = x
            else: L.new(x, n.inputs[i])
        return n.outputs[0]
    ax = math_("MULTIPLY", sep.outputs[0], 2 * math.pi); ay = math_("MULTIPLY", sep.outputs[1], 2 * math.pi)
    cu, su, cv, sv = math_("COSINE", ax), math_("SINE", ax), math_("COSINE", ay), math_("SINE", ay)
    def torus(node, off, warp=None):
        comb = N.new("ShaderNodeCombineXYZ")
        for i, x in enumerate((cu, su, cv)): L.new(math_("ADD", x, off * 1.7 + i), comb.inputs[i])
        vec = comb.outputs[0]
        if warp:
            nn = N.new("ShaderNodeTexNoise"); nn.noise_dimensions = "4D"; nn.inputs["Scale"].default_value = 2.2; nn.inputs["Detail"].default_value = 4
            L.new(comb.outputs[0], nn.inputs["Vector"]); L.new(sv, nn.inputs["W"])
            mx = N.new("ShaderNodeVectorMath"); mx.operation = "MULTIPLY_ADD"; L.new(nn.outputs["Color"], mx.inputs[0]); mx.inputs[1].default_value = (warp,) * 3; L.new(vec, mx.inputs[2]); vec = mx.outputs[0]
        L.new(vec, node.inputs["Vector"]); L.new(math_("ADD", sv, off + seed * 3.1), node.inputs["W"])
    def noise(scale, detail, off, rough=0.55, warp=None):
        n = N.new("ShaderNodeTexNoise"); n.noise_dimensions = "4D"; n.inputs["Scale"].default_value = scale; n.inputs["Detail"].default_value = detail; n.inputs["Roughness"].default_value = rough
        torus(n, off, warp); return n.outputs[0]
    def voro(scale, off, feature, out="Distance", warp=None):
        n = N.new("ShaderNodeTexVoronoi"); n.voronoi_dimensions = "4D"; n.feature = feature; n.inputs["Scale"].default_value = scale; torus(n, off, warp); return n.outputs[out]
    sets = [
        (voro(0.75, 1, "DISTANCE_TO_EDGE", warp=0.7), voro(2.1, 2, "DISTANCE_TO_EDGE", warp=0.5), noise(1.1, 5, 3)),
        (noise(3.5, 8, 4, 0.62), noise(16, 5, 5, 0.7), noise(1.6, 6, 6, 0.6, 0.6)),
        (voro(5.0, 7, "F1", warp=0.16), voro(5.0, 7, "F1", "Color", warp=0.16), voro(1.1, 8, "DISTANCE_TO_EDGE", warp=0.9)),
    ]
    img = bpy.data.images.new("b", PX, PX, float_buffer=True, alpha=False); img.colorspace_settings.name = "Non-Color"
    tn = N.new("ShaderNodeTexImage"); tn.image = img; N.active = tn
    sc.render.bake.margin = 0
    res = []
    for s in sets:
        c = N.new("ShaderNodeCombineColor")
        for i, x in enumerate(s): L.new(x, c.inputs[i])
        L.new(c.outputs[0], em.inputs["Color"]); bpy.ops.object.bake(type="EMIT")
        b = np.empty(PX * PX * 4, np.float32); img.pixels.foreach_get(b); b = b.reshape(PX, PX, 4); res += [b[..., i].copy() for i in range(3)]
    return res


def blur(x, s): return gaussian_filter(x, s, mode="wrap")
def step(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def norm(x): lo, hi = np.percentile(x, 0.5), np.percentile(x, 99.5); return np.clip((x - lo) / (hi - lo + 1e-6), 0, 1)
def mix(a, b, t): return a * (1 - t[..., None]) + b * t[..., None]


# Chaque style : 4 tons de lavis (ombre -> lumière, sRGB) pour le mur et le sol, mousse ou dépôt, quantité, veines.
# Les ombres tirent vers le violet, les lumières vers le jaune : jamais de gris pur.
STYLES = {
    "humide": dict(mur=((.37, .33, .37), (.49, .44, .43), (.61, .56, .50), (.72, .67, .57)), sol=((.36, .29, .28), (.48, .39, .33), (.59, .49, .39), (.68, .58, .45)), dep=(.50, .54, .33), q=.34, veine=0),
    "mousse": dict(mur=((.31, .32, .31), (.42, .43, .37), (.54, .54, .42), (.66, .65, .48)), sol=((.31, .31, .24), (.42, .42, .28), (.54, .53, .33), (.65, .62, .40)), dep=(.47, .50, .29), q=.50, veine=0),
    "os": dict(mur=((.44, .36, .36), (.58, .48, .42), (.71, .61, .49), (.81, .72, .57)), sol=((.43, .35, .32), (.57, .47, .38), (.69, .59, .46), (.79, .70, .54)), dep=(.86, .79, .65), q=.26, veine=0),
    "cristal": dict(mur=((.31, .31, .42), (.42, .43, .54), (.55, .57, .66), (.69, .71, .76)), sol=((.32, .32, .42), (.43, .44, .53), (.55, .57, .64), (.67, .69, .73)), dep=(.76, .82, .86), q=.24, veine=.5, rare=.24),
    "braise": dict(mur=((.25, .18, .22), (.37, .26, .27), (.49, .35, .32), (.60, .44, .37)), sol=((.24, .18, .21), (.35, .25, .25), (.46, .33, .30), (.57, .42, .35)), dep=(.67, .47, .33), q=.24, veine=.9, rare=.28),
}
ENCRE = np.array((.17, .11, .11), np.float32)


def lavis(t, tons, grain):
    """Aplats à bords irréguliers + liseré de pigment au bord de chaque passage, comme une aquarelle qui sèche."""
    t = np.clip(t + (grain - .5) * .10, 0, 1) * (len(tons) - 1); col = np.zeros((*t.shape, 3), np.float32) + np.array(tons[0], np.float32); bord = np.zeros_like(t)
    for i in range(1, len(tons)):
        s = step(i - .5 - .05, i - .5 + .05, t); col = mix(col, np.array(tons[i], np.float32), s); bord = np.maximum(bord, np.exp(-((t - i + .5) / .055) ** 2))
    return col * (1 - .10 * bord[..., None]) * (1 + .06 * (blur(grain, 3) - .5)[..., None]), bord


def trait(d, ep, vie):
    """Trait d'encre le long de d = 0, épaisseur modulée par vie (0 = le trait se lève)."""
    e = ep * np.clip(vie, 0, 1); return np.clip((e - d) / (ep * .30 + 1e-6), 0, 1) * (e > .12 * ep)


def hachures(masque, n=46, seed=0):
    """Petits coups de plume obliques, raccordables."""
    y, x = np.mgrid[0:PX, 0:PX] / PX; u = (x + y) * n; k = np.floor(u).astype(int) % n; fr = np.abs(u % 1 - .5) * 2
    v = ((x - y) * 7 + np.random.default_rng(seed).random(n)[k] * 3) % 1
    return (fr < .26) * step(.05, .2, v) * (1 - step(.62, .8, v)) * masque


def ecrire(chemin, col, h, encre, em, amt=7.0):
    col = mix(col, ENCRE, np.clip(encre, 0, 1)); hb = blur(h, 5); gy, gx = np.gradient(np.pad(hb, 1, mode="wrap")); nx, ny = -gx[1:-1, 1:-1] * amt, -gy[1:-1, 1:-1] * amt; s = np.sqrt(nx * nx + ny * ny + 1)
    save_webp(chemin + "_a.webp", np.dstack([np.clip(col, 0, 1), h]), 90); save_webp(chemin + "_n.webp", np.dstack([nx / s * .5 + .5, ny / s * .5 + .5, np.ones_like(h), em]), 90)


def compose(name, st, F, part):
    crack, slab, big, mid, fine, mask, peb, pebid, vein = F
    mid, fine, big, mask, pebid = map(norm, (mid, fine, big, mask, pebid)); vie = norm(blur(mid, 14))
    dalle = step(.0, .16, crack); L = lambda c: np.array(c, np.float32)
    if part == "mur":
        t = norm(blur(.65 * big + .35 * mid, 7)) * .62 + .34 * dalle * norm(blur(slab, 6)); h = norm(t)
        col, bord = lavis(.12 + .80 * h, st["mur"], fine)
        ink = trait(crack, .015, (vie - .22) * 1.7) + .75 * trait(slab, .013, (vie - .66) * 3.4)
        # Accent clair sous le trait : l'arête prend la lumière.
        lum = np.roll(ink, (5, 4), (0, 1)) * (1 - np.clip(ink, 0, 1)); col = mix(col, L(st["mur"][3]) * 1.06, lum * .45)
        ink = np.maximum(ink, .55 * hachures((1 - step(.16, .30, h)) * step(.35, .55, vie)))
    else:
        h = norm(blur(.6 * big + .4 * mid, 9)); col, bord = lavis(h * .85, st["sol"], fine); p = 1 - norm(peb); ch = pebid > .62; d = p - .56
        pierre = step(0, .02, d) * ch; col = mix(col, lavis(np.clip(.25 + d * 1.6 + .3 * (pebid - .8), 0, 1), st["mur"], fine)[0], pierre)
        ink = np.exp(-(d / .022) ** 2) * ch * (.35 + .65 * step(.25, .6, vie)) + .5 * trait(vein, .012, (vie - .45) * 3)
        ink = np.maximum(ink, .45 * hachures((1 - step(.10, .22, h)) * (1 - pierre), 38, 3)); h = norm(h + .35 * pierre * (.4 + d))
    # Mousse : taches rondes cernées, bord festonné.
    m = mask * .8 + .30 * (blur(fine, 2) - .5); bordm = 1 - st["q"] * .85; dep = step(bordm, bordm + .02, m); liser = np.exp(-((m - bordm) / .012) ** 2)
    col = mix(col, L(st["dep"]) * (1 + .16 * step(.05, .07, m - bordm)[..., None]), dep * .92); ink = ink * (1 - .75 * dep) + .30 * liser
    # rare : les veines se cantonnent à quelques zones, sinon elles couvrent la roche et noient les objets.
    r = st.get("rare", 0); v = st["veine"] * trait(vein, .034 - .05 * r, .5 + vie) * step(.35 + r, .5 + r, mask) * (.6 if part == "sol" else 1)
    ecrire(f"{ROOT}/assets/textures/{name}_{part}", col, h, ink * (1 - v), v)


def maison():
    """Matières peintes de la forge : planches, pierre de taille, enduit, poutre."""
    F = bake_fields(3); crack, slab, big, mid, fine, mask, peb, pebid, vein = F
    mid, fine, big, mask = map(norm, (mid, fine, big, mask)); vie = norm(blur(mid, 14)); L = lambda c: np.array(c, np.float32)
    y, x = np.mgrid[0:PX, 0:PX] / PX; rg = np.random.default_rng(1); Z = np.zeros_like(big); T = f"{ROOT}/assets/textures/maison_"
    def bois(n, nom, tons):
        r = y * n; row = np.floor(r).astype(int) % n; fy = r % 1; off = rg.random(n)[row]; cx = (x + off) % 1; end = np.minimum(cx, 1 - cx); dx = (np.arange(PX)[None, :] + (off * PX).astype(int)) % PX
        fil = norm(blur(mid, (3, 60)))[np.arange(PX)[:, None], dx]; tone = rg.random(n)[row]
        h = np.clip(.30 + .42 * (tone - .3) + .45 * (fil - .4), 0, 1); col, b = lavis(h, tons, fine)
        # Veinage : quelques lignes de niveau du fil, pas du bruit.
        niv = np.abs((fil * 7) % 1 - .5) * 2; ink = .55 * trait(1 - niv, .10, (vie - .30) * 1.7)
        ink = np.maximum(ink, trait(np.minimum(fy, 1 - fy) / n, .0042, .6 + .6 * vie))
        if nom == "planches":
            ink = np.maximum(ink, trait(end, .0042, .9 + 0 * vie))
            for sg in (.18, .82): ink = np.maximum(ink, (np.hypot(np.minimum(np.abs(cx - .018), np.abs(cx - .982)), (fy - sg) / n) < .0042) * .9)
        ecrire(T + nom, col, h, ink, Z, 4)
    bois(6, "planches", ((.38, .26, .22), (.50, .35, .26), (.61, .45, .31), (.70, .54, .37))); bois(2, "poutre", ((.29, .20, .19), (.38, .26, .22), (.46, .33, .26), (.55, .40, .30)))
    n = 5; m = 3; wx = (big - .5) * .06; wy = (blur(mid, 8) - .5) * .05; r = (y + wy) * n; row = np.floor(r).astype(int) % n; u = (x + wx + (row % 2) * .5 / m + rg.random(n)[row] * .08) * m; c = np.floor(u).astype(int) % m
    fx, fy = u % 1, r % 1; ax, ay = np.minimum(fx, 1 - fx) / m, np.minimum(fy, 1 - fy) / n; R0 = .030; qx, qy = np.maximum(R0 - ax, 0), np.maximum(R0 - ay, 0); d = R0 - np.hypot(qx, qy) - .009
    tone = rg.random((n, m))[row, c]; h = np.clip(.22 + .5 * tone + .5 * (norm(blur(mid, 6)) - .4), 0, 1); col, b = lavis(h, STYLES["humide"]["mur"], fine); pier = step(0, .003, d); col = mix(np.zeros_like(col) + L((.42, .35, .32)), col, pier)
    lum = step(.004, .007, d) * (1 - step(.009, .013, d)) * (fy < .5); col = mix(col, L((.80, .75, .64)), lum * .5)
    ecrire(T + "pierre", col, norm(pier + .2 * h), np.exp(-(d / .0032) ** 2) * (.45 + .55 * vie) + .5 * trait(slab, .014, (vie - .62) * 4) * pier, Z, 6)
    worn = mask - .74; col, b = lavis(norm(blur(.5 * big + .5 * mid, 12)) * .8, ((.68, .58, .47), (.76, .67, .53), (.83, .75, .60), (.88, .81, .66)), fine)
    w = step(0, .006, worn); col = mix(col, L((.60, .45, .36)), w); ecrire(T + "enduit", col, 1 - w, .75 * np.exp(-(worn / .007) ** 2) + .35 * hachures(w, 40, 5) + .4 * trait(crack, .010, (vie - .6) * 4), Z, 5)


if __name__ == "__main__":
    A = sys.argv[1:]; want = [a for a in A if a in STYLES] or ([] if "maison" in A else list(STYLES))
    F = [bake_fields(1), bake_fields(2)] if want else []
    for i, n in enumerate(want):
        compose(n, STYLES[n], F[i % 2], "mur"); compose(n, STYLES[n], F[(i + 1) % 2], "sol"); print("roche", n, flush=True)
    if not A or "maison" in A: maison()
