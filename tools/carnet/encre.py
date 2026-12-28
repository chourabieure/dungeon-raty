"""Petit moteur de dessin : des contours lissés, remplis en aplats, ombrés, hachurés puis encrés à trait vivant.
Coordonnées de 0 à 100, y vers le bas, lumière en haut à gauche."""
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

ENCRE = np.array([0.17, 0.10, 0.085])
HALO = np.array([0.995, 0.965, 0.88])


def bruit(h, w, echelle, graine):
    """Bruit lisse dans [-1, 1]."""
    r = np.random.default_rng(graine)
    g = r.uniform(-1, 1, (int(h / echelle) + 4, int(w / echelle) + 4))
    z = nd.zoom(g, (h / (g.shape[0] - 3), w / (g.shape[1] - 3)), order=3)[:h, :w]
    return z / max(1e-6, np.abs(z).max())


def rgb(c):
    if isinstance(c, str):
        c = c.lstrip("#")
        return np.array([int(c[i:i + 2], 16) / 255 for i in (0, 2, 4)])
    return np.array(c, float)


def lisse(pts, ferme=True, pas=14):
    """Catmull-Rom. Un point (x, y, 1) est un angle vif."""
    P = [(p[0], p[1]) for p in pts]
    vif = [len(p) > 2 and p[2] for p in pts]
    n = len(P)
    out = []
    for i in range(n if ferme else n - 1):
        a, b = np.array(P[i]), np.array(P[(i + 1) % n])
        z = np.array(P[(i - 1) % n]) if (ferme or i) else a
        c = np.array(P[(i + 2) % n]) if (ferme or i < n - 2) else b
        ta = np.zeros(2) if vif[i] else (b - z) * 0.5
        tb = np.zeros(2) if vif[(i + 1) % n] else (c - a) * 0.5
        if vif[i] and vif[(i + 1) % n]:
            ta = tb = b - a
        for t in np.linspace(0, 1, pas, endpoint=False):
            t2, t3 = t * t, t * t * t
            out.append((2 * t3 - 3 * t2 + 1) * a + (t3 - 2 * t2 + t) * ta + (3 * t2 - 2 * t3) * b + (t3 - t2) * tb)
    if not ferme:
        out.append(np.array(P[-1]))
    return np.array(out)


def poly(*p):
    return [(x, y, 1) for x, y in p]


def ellipse(cx, cy, rx, ry, n=14, rot=0.0):
    a = np.linspace(0, 2 * np.pi, n, endpoint=False)
    c, s = np.cos(np.radians(rot)), np.sin(np.radians(rot))
    return [(cx + rx * np.cos(t) * c - ry * np.sin(t) * s, cy + rx * np.cos(t) * s + ry * np.sin(t) * c) for t in a]


def tourne(pts, deg, cx=50, cy=50, k=1.0, dx=0, dy=0):
    c, s = np.cos(np.radians(deg)) * k, np.sin(np.radians(deg)) * k
    return [(cx + (p[0] - cx) * c - (p[1] - cy) * s + dx, cy + (p[0] - cx) * s + (p[1] - cy) * c + dy) + tuple(p[2:]) for p in pts]


class Dessin:
    def __init__(self, graine=1, w=100, h=100, px=768, marge=0.89):
        self.k = px / 100.0
        self.W, self.H = int(w * self.k), int(h * self.k)
        self.g = graine
        self.c = np.zeros((self.H, self.W, 3))
        self.a = np.zeros((self.H, self.W))
        self.n1 = bruit(self.H, self.W, 60, graine)
        self.n2 = bruit(self.H, self.W, 16, graine + 1)
        self.n3 = bruit(self.H, self.W, 5, graine + 2)
        self.yy, self.xx = np.mgrid[0:self.H, 0:self.W]
        self.t = None
        self.m = marge

    def _pts(self, pts, ferme=True):
        if self.t:
            pts = tourne(pts, *self.t)
        p = lisse(pts, ferme)
        if self.m != 1.0:
            p = (p - 50) * self.m + 50
        p = p * self.k
        i = np.clip(p.astype(int), 0, [self.W - 1, self.H - 1])
        # La main tremble un peu : le tracé suit un bruit lent.
        p[:, 0] += self.n1[i[:, 1], i[:, 0]] * 0.55 * self.k
        p[:, 1] += self.n1[i[:, 0] % self.H, i[:, 1] % self.W] * 0.55 * self.k
        return p

    def masque(self, pts):
        im = Image.new("L", (self.W, self.H))
        ImageDraw.Draw(im).polygon([tuple(p) for p in self._pts(pts)], fill=255)
        return np.asarray(im) > 127

    def sous(self, y):
        """Masque de tout ce qui est plus bas que y."""
        return self.yy / self.k > (y - 50) * self.m + 50

    def forme(self, pts, coul, ombre=None, clair=None, r=16, trait=1.15, hachures=True, seuil=(0.36, 0.86), dans=None, plat=False, trou=None, lavis=1.0):
        """Remplit, ombre en aplats, hachure et encre un contour. `dans` limite au masque donné. Renvoie le masque."""
        M = pts if isinstance(pts, np.ndarray) else self.masque(pts)
        if trou is not None:
            M = M & ~(trou if isinstance(trou, np.ndarray) else self.masque(trou))
        if dans is not None:
            M = M & dans
        if not M.any():
            return M
        coul = rgb(coul)
        ombre = coul * np.array([0.62, 0.52, 0.58]) if ombre is None else rgb(ombre)
        clair = coul + (np.array([1, 0.97, 0.88]) - coul) * 0.45 if clair is None else rgb(clair)
        d = nd.distance_transform_edt(np.pad(M, 1))[1:-1, 1:-1]
        col = np.repeat(coul[None], self.H * self.W, 0).reshape(self.H, self.W, 3)
        if not plat:
            R = r * self.k
            t = 1 - np.clip(d / R, 0, 1)
            z = nd.gaussian_filter(np.sqrt(np.clip(1 - t * t, 0, 1)) * R, 2.2 * self.k * r / 16)
            gy, gx = np.gradient(z)
            nz = 1 / np.sqrt(gx * gx + gy * gy + 1)
            L = np.array([-0.52, -0.62, 0.59])
            nl = (-gx * L[0] - gy * L[1] + L[2]) * nz + self.n2 * 0.07 + self.n1 * 0.05
            omb = nl < seuil[0]
            cla = (nl > seuil[1]) & (d > 1.3 * self.k)
            col[omb] = ombre
            col[cla] = clair
        col = col * (1 + (self.n1 * 0.05 + self.n2 * 0.035 + self.n3 * 0.02)[..., None] * lavis)
        # Le pigment s'accumule au bord, comme une aquarelle.
        col = col * (1 - 0.14 * np.exp(-d / (1.1 * self.k)) * lavis)[..., None]
        if hachures and not plat:
            s = (self.xx + self.yy * 0.8 + self.n1 * 6 * self.k / 3) / self.k
            h = (np.abs((s % 3.1) - 1.55) < 0.24 + 0.16 * self.n2) & omb & (d > 0.8 * self.k)
            col[h] = col[h] * 0.55 + ENCRE * 0.45
        self.c[M] = np.clip(col, 0, 1)[M]
        self.a = np.maximum(self.a, M)
        if trait:
            self._contour(M, trait, dans)
        return M

    def _contour(self, M, l, dans=None):
        P = np.pad(M, 1)
        d = np.where(P, nd.distance_transform_edt(P), nd.distance_transform_edt(~P))[1:-1, 1:-1]
        # Trait plus gras en bas à droite, là où tombe l'ombre.
        s = nd.gaussian_filter(M.astype(float), 1.5 * self.k)
        gy, gx = np.gradient(s)
        n = np.hypot(gx, gy) + 1e-6
        poids = 1.0 + 0.42 * (-(gx * 0.6 + gy * 0.75) / n)
        e = d < l * self.k * 0.62 * poids * (1 + 0.28 * self.n2)
        if dans is not None:
            e &= dans
        self.c[e] = ENCRE
        self.a = np.maximum(self.a, e)

    def trait(self, pts, l=0.9, coul=None, dans=None, fin=0.15):
        """Trait de plume : épais au milieu, effilé aux bouts."""
        p = self._pts(pts, False)
        im = Image.new("L", (self.W, self.H))
        dr = ImageDraw.Draw(im)
        n = len(p)
        for i in range(n - 1):
            for u in np.linspace(0, 1, 5):
                q = p[i] * (1 - u) + p[i + 1] * u
                t = (i + u) / (n - 1)
                r = l * self.k * 0.5 * (fin + (1 - fin) * np.sin(np.pi * np.clip(t, 0.02, 0.98)) ** 0.6)
                dr.ellipse([q[0] - r, q[1] - r, q[0] + r, q[1] + r], fill=255)
        M = np.asarray(im) > 127
        if dans is not None:
            M &= dans
        self.c[M] = ENCRE if coul is None else rgb(coul)
        self.a = np.maximum(self.a, M)

    def image(self, im, cx=50, cy=50, k=1.0, niveaux=True):
        """Pose un rendu 3D et l'encre : contour extérieur et arêtes internes."""
        t = int(100 * k * self.k)
        im = im.convert("RGBA").resize((t, t), Image.LANCZOS)
        A = np.zeros((self.H, self.W, 4))
        x, y = int(cx * self.k - t / 2), int(cy * self.k - t / 2)
        src = np.asarray(im) / 255.0
        x0, y0, x1, y1 = max(0, x), max(0, y), min(self.W, x + t), min(self.H, y + t)
        A[y0:y1, x0:x1] = src[y0 - y:y1 - y, x0 - x:x1 - x]
        M = A[..., 3] > 0.5
        col = A[..., :3] * (1 + (self.n1 * 0.05 + self.n3 * 0.03)[..., None])
        lum = nd.gaussian_filter(A[..., :3].mean(-1), 0.35 * self.k)
        g = np.hypot(nd.sobel(lum, 0), nd.sobel(lum, 1))
        ar = (g > 0.62 + 0.15 * self.n2) & M
        ar = nd.binary_opening(ar, iterations=1)
        col[ar] = col[ar] * 0.25 + ENCRE * 0.75
        self.c[M] = np.clip(col, 0, 1)[M]
        self.a = np.maximum(self.a, M)
        self._contour(M, 1.25)
        return M

    def sortie(self, taille=384, halo=1.7):
        """Image finale RGBA avec un liseré clair, comme une gravure découpée et collée dans le carnet."""
        k = self.k
        a, c = self.a.astype(float), self.c
        if halo:
            d = nd.distance_transform_edt(self.a < 0.5)
            H = np.clip((halo * (1 + 0.15 * self.n2) * k - d) / 1.5 + 0.5, 0, 1)
            c = c * a[..., None] + HALO * (1 - a[..., None])
            a = np.maximum(a, H)
        im = np.dstack([c, a])
        im = Image.fromarray((np.clip(im, 0, 1) * 255).astype(np.uint8), "RGBA")
        return _reduit(im, taille)

    def ombre(self, taille=192):
        """Silhouette d'un objet encore inconnu : lavis brun, hachures, bord irrégulier."""
        M = nd.binary_closing(self.a > 0.5, iterations=int(1.2 * self.k))
        d = nd.distance_transform_edt(M)
        s = (self.xx + self.yy) / self.k + self.n1 * 2
        t = 0.60 + 0.07 * self.n1 + 0.05 * self.n2 + 0.10 * np.exp(-d / (1.6 * self.k)) + 0.07 * (np.abs(s % 5.0 - 2.5) < 0.45)
        im = np.dstack([np.full(M.shape, 0.36), np.full(M.shape, 0.255), np.full(M.shape, 0.20), t * M])
        return _reduit(Image.fromarray((np.clip(im, 0, 1) * 255).astype(np.uint8), "RGBA"), taille)


def _reduit(im, taille):
    """Réduction en alpha prémultiplié : pas de frange sombre."""
    f = taille / min(im.size)
    a = np.asarray(im).astype(np.float32) / 255
    a[..., :3] *= a[..., 3:]
    t = (round(im.width * f), round(im.height * f))
    ch = [np.asarray(Image.fromarray(a[..., i]).resize(t, Image.BOX if f < 0.6 else Image.LANCZOS)) for i in range(4)]
    o = np.dstack(ch)
    o[..., :3] = np.where(o[..., 3:] > 1e-3, o[..., :3] / np.maximum(o[..., 3:], 1e-3), 0.95)
    return Image.fromarray((np.clip(o, 0, 1) * 255).astype(np.uint8), "RGBA")
