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


# style : sombre, clair (sRGB), couleur de dépôt, quantité de dépôt, humidité, émission des veines
STYLES = {
    "humide": dict(d=(.17, .19, .23), l=(.46, .47, .47), sol=(.27, .22, .17), sol2=(.43, .36, .28), dep=(.20, .29, .19), q=.35, wet=.55, veine=0),
    "mousse": dict(d=(.15, .18, .15), l=(.40, .43, .34), sol=(.19, .19, .13), sol2=(.33, .35, .21), dep=(.27, .34, .17), q=.62, wet=.35, veine=0),
    "os": dict(d=(.24, .19, .15), l=(.63, .54, .42), sol=(.35, .29, .22), sol2=(.60, .52, .41), dep=(.72, .66, .54), q=.30, wet=.05, veine=0),
    "cristal": dict(d=(.15, .16, .23), l=(.42, .45, .55), sol=(.18, .20, .27), sol2=(.38, .41, .50), dep=(.52, .60, .74), q=.25, wet=.65, veine=.8),
    "braise": dict(d=(.09, .07, .07), l=(.30, .23, .21), sol=(.12, .09, .09), sol2=(.29, .22, .19), dep=(.38, .20, .12), q=.25, wet=.0, veine=1.0),
}


def compose(name, st, F, part):
    crack, slab, big, mid, fine, mask, peb, pebid, vein = F
    L = lambda c: np.array(c, np.float32)
    cr = step(0.0, 0.055, crack); sl = step(0.0, 0.10, slab); mid, fine, big, mask, pebid = map(norm, (mid, fine, big, mask, pebid))
    if part == "mur":
        t = norm(0.7 * big + 0.3 * mid) * 7.0; ter = (np.floor(t) + step(0.55, 1.0, t % 1.0)) / 7.0
        cr = 1 - (1 - step(0.0, 0.07, crack)) * step(0.25, 0.6, mask); sl = 1 - (1 - sl) * step(0.55, 0.8, big)
        h = 0.62 * ter + 0.16 * cr + 0.09 * sl + 0.16 * mid + 0.07 * fine
        col = mix(L(st["d"]), L(st["l"]), np.clip(0.15 + 0.55 * mid + 0.35 * norm(big) - 0.15 + 0.15 * (fine - .5), 0, 1))
        amt = 26.0
    else:
        p = 1 - norm(peb); stones = step(0.42, 0.60, p) * step(0.55, 0.62, pebid)
        h = 0.34 * big + 0.16 * mid + 0.05 * fine + 0.30 * stones * (0.5 + 0.5 * p)
        col = mix(L(st["sol"]), L(st["sol2"]), np.clip(0.2 + 0.6 * mid + 0.3 * (fine - .5), 0, 1))
        col = mix(col, mix(L(st["d"]), L(st["l"]), np.clip(0.15 + (pebid - .55) * 1.1 + 0.25 * (p - .5) + 0.2 * (mid - .5), 0, 1)), stones * 0.85)
        amt = 20.0
    h = norm(h)
    cav = np.clip((blur(h, 14) - h) * 3.2, 0, 1); edge = np.clip((h - blur(h, 5)) * 7, 0, 1)
    dep = step(1 - st["q"], 1 - st["q"] + 0.25, mask * 0.75 + 0.35 * cav + 0.12 * (fine - 0.5))
    col = mix(col, L(st["dep"]) * (0.75 + 0.5 * fine[..., None]), dep * 0.85)
    ao = np.clip(1 - 1.15 * cav - 0.25 * np.clip((blur(h, 40) - h) * 2, 0, 1), 0.15, 1)
    col = col * (0.35 + 0.65 * ao[..., None]) * (1 + 0.45 * edge[..., None])
    gy, gx = np.gradient(np.pad(blur(h, 0.7), 1, mode="wrap")); nx, ny = -gx[1:-1, 1:-1] * amt, -gy[1:-1, 1:-1] * amt
    s = np.sqrt(nx * nx + ny * ny + 1); nx, ny = nx / s, ny / s
    wet = st["wet"] * step(0.35, 0.75, 1 - h) * (1 - 0.6 * dep)
    rough = np.clip(0.88 - 0.12 * fine - 0.68 * wet + 0.05 * dep, 0.1, 1)
    v = st["veine"] * (1 - step(0.0, 0.035, vein)) * step(0.35, 0.6, mask)
    if part == "sol": v = v * 0.6
    col = np.clip(col * (1 - 0.5 * v[..., None]), 0, 1)
    save_webp(f"{ROOT}/assets/textures/{name}_{part}_a.webp", np.dstack([col, h]), 88)
    save_webp(f"{ROOT}/assets/textures/{name}_{part}_n.webp", np.dstack([nx * .5 + .5, ny * .5 + .5, rough, v]), 92)


if __name__ == "__main__":
    want = [a for a in sys.argv[1:] if a in STYLES] or ([] if 'maison' in sys.argv else list(STYLES))
    F = [bake_fields(1), bake_fields(2)] if want else []
    for i, n in enumerate(want):
        compose(n, STYLES[n], F[i % 2], "mur"); compose(n, STYLES[n], F[(i + 1) % 2], "sol"); print("roche", n, flush=True)


def maison():
    """Matières raccordables de la forge : planches, pierre de taille, enduit, poutre."""
    F = bake_fields(3); crack, slab, big, mid, fine, mask, peb, pebid, vein = F
    mid, fine, big, mask = map(norm, (mid, fine, big, mask)); L = lambda c: np.array(c, np.float32)
    y, x = np.mgrid[0:PX, 0:PX] / PX; rg = np.random.default_rng(1)
    def out(name, h, col, rough, amt, cavk=3.0):
        h = norm(h); cav = np.clip((blur(h, 10) - h) * cavk, 0, 1); edge = np.clip((h - blur(h, 4)) * 5, 0, 1); ao = np.clip(1 - cav, .2, 1)
        col = np.clip(col * (.4 + .6 * ao[..., None]) * (1 + .4 * edge[..., None]), 0, 1)
        gy, gx = np.gradient(np.pad(blur(h, .7), 1, mode="wrap")); nx, ny = -gx[1:-1, 1:-1] * amt, -gy[1:-1, 1:-1] * amt; s = np.sqrt(nx * nx + ny * ny + 1)
        save_webp(f"{ROOT}/assets/textures/maison_{name}_a.webp", np.dstack([col, h]), 88); save_webp(f"{ROOT}/assets/textures/maison_{name}_n.webp", np.dstack([nx / s * .5 + .5, ny / s * .5 + .5, np.clip(rough, .1, 1), np.zeros_like(h)]), 92); print("maison", name, flush=True)
    grain = blur(np.stack([np.roll(fine[i % 128], int(i * 0)) for i in range(PX)]), (0, 1))  # colonnes
    def bois(n, nom, d, l):
        r = (y * n + 0); row = np.floor(r).astype(int) % n; fy = r % 1; off = rg.random(n)[row]; cx = (x + off) % 1; end = np.minimum(cx, 1 - cx)
        warp = (mid * 26 + row * 37).astype(int); yy = (np.arange(PX)[:, None] + warp) % PX
        fib = norm(blur(fine, (0, 26)))[yy, (np.arange(PX)[None, :] + (off * PX).astype(int)) % PX]
        gap = np.minimum(np.minimum(fy, 1 - fy) / n * PX / 5, end * PX / 4 if nom == "planches" else 1); g = step(0, 1, gap)
        tone = rg.random(n)[row]; knots = step(.90, .97, mask) * .5
        h = .6 * g + .22 * fib + .08 * big + .10 * tone * g; col = mix(L(d), L(l), np.clip(.10 + .55 * fib + .40 * (tone - .4) + .15 * (mid - .5) - knots, 0, 1)); col = col * (.25 + .75 * g[..., None])
        out(nom, h, col, .72 - .12 * fib + .1 * mid, 12)
    bois(6, "planches", (.20, .12, .07), (.52, .35, .20)); bois(2, "poutre", (.15, .09, .05), (.40, .26, .15))
    n = 5; wx = (big - .5) * .05; wy = (mid - .5) * .035; r = (y + wy) * n; row = np.floor(r).astype(int) % n; m = 3; u = (x + wx + (row % 2) * .5 / m + rg.random(n)[row] * .08) * m; c = np.floor(u).astype(int) % m
    fx, fy = u % 1, r % 1; dist = np.minimum(np.minimum(fx, 1 - fx) / m, np.minimum(fy, 1 - fy) / n) * PX; blk = step(4, 20, dist); tone = rg.random((n, m))[row, c]
    out("pierre", .62 * blk + .2 * mid * blk + .1 * fine + .12 * tone * blk, mix(L((.22, .20, .18)), mix(L((.30, .29, .29)), L((.58, .55, .50)), np.clip(.55 * tone + .5 * mid - .1, 0, 1)), blk), .9 - .15 * blk, 18)
    worn = step(.70, .86, mask)
    out("enduit", .5 * big + .25 * mid + .12 * fine - .5 * worn, mix(mix(L((.58, .49, .37)), L((.78, .70, .56)), np.clip(.5 * mid + .5 * big, 0, 1)), L((.42, .34, .26)), worn), .92 + 0 * mid, 9)


if __name__ == "__main__" and (len(sys.argv) == 1 or "maison" in sys.argv): maison()
