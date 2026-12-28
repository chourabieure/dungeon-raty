"""Le livre, les strates, le titre et les petites pièces d'interface."""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd
from encre import Dessin, ellipse, poly, bruit, rgb, ENCRE, _reduit
from objets import met, champ, os_seul, BOIS, CUIR, OR, OS, CORDE

R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")


def brut(d, taille):
    im = np.dstack([d.c, d.a.astype(float)])
    im[..., 3] = np.maximum(im[..., 3], 0)
    return _reduit(Image.fromarray((np.clip(im, 0, 1) * 255).astype(np.uint8), "RGBA"), taille)


def cuir():
    d = Dessin(5, 156, 90, 1500, 1.0)
    d.forme([(3, 10, 1), (6, 6.5), (40, 6), (72, 7), (78, 8.5), (84, 7), (116, 6), (150, 6.5), (153, 10, 1), (153.5, 45), (153, 84, 1), (150, 87), (116, 87.4), (84, 87), (78, 88), (72, 87), (40, 87.4), (6, 87), (3, 84, 1), (2.5, 45)], "#7d4329", "#4c2519", "#a5633c", r=5, trait=0.55, hachures=False)
    # Couture et coins de laiton.
    for x0, x1 in ((5.2, 75), (81, 150.8)):
        for y in (8.4, 85.2):
            for x in np.arange(x0 + 7, x1 - 5, 1.9):
                d.trait([(x, y), (x + 1.1, y)], 0.28, "#d9a566", fin=0.6)
    for x in (4.6, 151.4):
        for y in np.arange(16, 78, 1.9):
            d.trait([(x, y), (x, y + 1.1)], 0.28, "#d9a566", fin=0.6)
    for sx in (0, 1):
        for sy in (0, 1):
            f = lambda p: [((156 - q[0]) if sx else q[0], (93.7 - q[1]) if sy else q[1]) + tuple(q[2:]) for q in p]
            d.forme(f([(1.8, 5, 1), (13, 5.2, 1), (11.5, 8), (7.5, 9.5), (6, 13), (3.8, 16, 1), (1.6, 16, 1)]), OR, "#a06a26", "#fff0a8", r=2.4, trait=0.42, hachures=False)
            d.forme(f(ellipse(4.6, 7.8, 0.8, 0.8)), "#a06a26", r=1, trait=0.25, hachures=False)
    return brut(d, 1350)


def pages():
    d = Dessin(9, 156, 90, 1500, 1.0)
    cote = lambda e, b: [(8 - e, 11.5 + b, 1), (30, 9.6 + b * 0.4), (60, 9.8), (74, 11), (78, 13.2, 1), (82, 11), (96, 9.8), (126, 9.6 + b * 0.4), (148 + e, 11.5 + b, 1), (148 + e, 82.5 + b, 1), (126, 80.6 + b), (96, 80.4 + b), (82, 82 + b * 0.8), (78, 84.4 + b * 0.5, 1), (74, 82 + b * 0.8), (60, 80.4 + b), (30, 80.6 + b), (8 - e, 82.5 + b, 1)]
    for i in range(6, 0, -1):
        d.forme(cote(i * 0.34, i * 0.42), "#d8bf8c" if i % 2 else "#ead6a6", r=3, plat=True, trait=0.22)
    M = d.forme(cote(0, 0), "#f8e3b4", r=6, plat=True, trait=0.42)
    x, y = d.xx / d.k, d.yy / d.k
    n = bruit(d.H, d.W, 170, 3) + 0.55 * bruit(d.H, d.W, 60, 4) + 0.22 * bruit(d.H, d.W, 20, 6)
    bord = np.minimum(np.minimum(np.abs(x - 8), np.abs(148 - x)), np.minimum(np.abs(y - 10), np.abs(82 - y)))
    c = d.c
    enc = d.c.mean(-1) < 0.25
    # Papier vieilli : grandes auréoles nettes, plus fréquentes vers les bords.
    t = n + 0.95 * np.exp(-bord / 5.0)
    for s, f in ((0.62, 0.955), (0.98, 0.94), (1.3, 0.93)):
        q = (t > s) & M & ~enc
        c[q] = c[q] * np.array([f, f * 0.985, f * 0.95])
        l = q ^ nd.binary_erosion(q, iterations=2)
        c[l & M & ~enc] *= np.array([0.95, 0.93, 0.89])
    # Fibres, puis courbure vers la reliure.
    c[M] *= (1 + 0.018 * bruit(d.H, d.W, 3, 8) + 0.012 * nd.zoom(np.random.default_rng(2).uniform(-1, 1, (d.H, d.W // 40 + 1)), (1, d.W / (d.W // 40 + 1)), order=1)[:d.H, :d.W])[M][:, None]
    g = np.abs(x - 78)
    k = 1 - 0.40 * np.exp(-g / 1.6) - 0.13 * np.exp(-g / 6.0) + 0.035 * np.exp(-((g - 13) / 6) ** 2) - 0.07 * np.exp(-bord / 1.4)
    c[M & ~enc] *= (k[..., None] * np.array([1, 1, 1]) + (1 - k[..., None]) * np.array([0.35, 0.12, 0.0]))[M & ~enc]
    d.trait([(78, 13), (78.2, 48), (78, 84)], 0.5)
    h = (np.abs(((x + y * 0.7) % 0.9) - 0.45) < 0.07) & (g < 2.1 + 0.9 * d.n2) & (g > 0.4) & M
    c[h] = c[h] * 0.72 + ENCRE * 0.28
    # Filet d'encadrement à la plume.
    for x0, x1 in ((11.2, 73.8), (82.2, 144.8)):
        for e, l in ((0, 0.17), (0.75, 0.09)):
            for p in ([(x0 + e + 3, 13.4 + e), (x1 - e - 3, 13.4 + e)], [(x0 + e + 3, 78.6 - e), (x1 - e - 3, 78.6 - e)], [(x0 + e, 16.4 + e), (x0 + e, 75.6 - e)], [(x1 - e, 16.4 + e), (x1 - e, 75.6 - e)]):
                d.trait(p, l, "#8a6a50", fin=0.8)
        for cx, sx in ((x0, 1), (x1, -1)):
            for cy, sy in ((13.4, 1), (78.6, -1)):
                d.trait([(cx, cy + sy * 3), (cx + sx * 1.7, cy + sy * 2.4), (cx + sx * 2.4, cy + sy * 1.7), (cx + sx * 3, cy)], 0.2, "#8a6a50", fin=0.6)
                d.forme(ellipse(cx + sx * 1.0, cy + sy * 1.0, 0.42, 0.42, 8), "#a5402e", plat=True, trait=0.1)
    return brut(d, 1350)


def onglet():
    """Languette de tissu blanche : la couleur vient du jeu."""
    d = Dessin(3, 60, 40, 600, 1.0)
    M = d.forme([(5, 44, 1), (5, 8), (9, 4), (51, 4), (55, 8), (55, 44, 1)], "#ffffff", "#c9c0c4", "#ffffff", r=5, trait=1.0, hachures=False)
    for x in (9, 51):
        for y in range(8, 40, 4):
            d.trait([(x, y), (x, y + 2.2)], 0.5, "#6b5a58", dans=M, fin=0.7)
    return brut(d, 160)


def ruban():
    d = Dessin(4, 24, 60, 1000, 1.0)
    M = d.forme([(4, -4, 1), (20, -4, 1), (20.5, 30), (20, 56, 1), (12, 48, 1), (4, 56, 1), (3.5, 30)], "#b93c2c", "#7a2028", "#dd6b4e", r=8, trait=0.8)
    d.trait([(6.5, -2), (6.3, 30), (6.6, 49)], 0.4, OR, dans=M, fin=0.8); d.trait([(17.5, -2), (17.8, 30), (17.4, 49)], 0.4, OR, dans=M, fin=0.8)
    return brut(d, 120)


def case_(sel=False):
    d = Dessin(11 if sel else 7, 100, 100, 512, 1.0)
    p = [(8, 5), (92, 6), (95, 9), (94, 92), (91, 95), (8, 94), (5, 91), (6, 8)]
    M = d.forme([(a, b) for a, b in p], "#f7c96a" if sel else "#dcc292", r=9, plat=True, trait=2.6 if sel else 0)
    if not sel:
        # Simple lavis aux bords mangés.
        e = nd.distance_transform_edt(M) / d.k
        a = np.clip(0.42 + 0.16 * d.n1 + 0.32 * np.exp(-e / 1.6), 0, 1) * (e > 0.6 + 1.2 * d.n2)
        im = np.dstack([np.full(M.shape, 0.66), np.full(M.shape, 0.49), np.full(M.shape, 0.30), a * M])
        return _reduit(Image.fromarray((np.clip(im, 0, 1) * 255).astype(np.uint8), "RGBA"), 160)
    d.trait([(11, 12), (50, 10.5), (89, 12)], 1.0, "#fff3c4", dans=M)
    return brut(d, 160)


def pinceau():
    """Coup de pinceau : fond de la ligne choisie."""
    d = Dessin(21, 200, 24, 1000, 1.0)
    x, y = d.xx / d.k, d.yy / d.k
    b = nd.zoom(np.random.default_rng(5).uniform(-1, 1, (48, 14)), (d.H / 48, d.W / 14), order=1)[:d.H, :d.W]
    h = 9.6 + d.n1 * 1.2 - 5 * np.exp(-x / 2.2) - 6 * np.exp(-(200 - x) / 5.0)
    M = (np.abs(y - 12 - d.n1 * 0.6) < h) & ~((b > 0.42 + 0.9 * np.clip((200 - x) / 90, 0, 1)) & (x > 90))
    v = 1 + 0.06 * b + 0.05 * d.n1
    im = np.dstack([0.985 * v, 0.775 * v, 0.40 * v, nd.gaussian_filter(M.astype(float), 1.2)])
    return Image.fromarray((np.clip(im, 0, 1) * 255).astype(np.uint8), "RGBA").resize((1000, 120), Image.LANCZOS)


# --- Affichage en jeu -----------------------------------------------------------------------------------------------
def jauge():
    """Cadre de fer creux, posé par-dessus le remplissage. Intérieur : x 5 à 95 %, y 27 à 73 %."""
    d = Dessin(17, 200, 24, 1000, 1.0)
    v = [(10, 6.6), (100, 6.2), (190, 6.6), (191.5, 12), (190, 17.4), (100, 17.8), (10, 17.4), (8.5, 12)]
    met(d, [(7, 3), (100, 2.4), (193, 3), (196, 12), (193, 21), (100, 21.6), (7, 21), (4, 12)], "fer", r=2.6, trait=0.9, trou=v)
    d.trait([(12, 7.0), (100, 6.6), (188, 7.0)], 0.8)
    for x in (7, 193):
        d.forme([(x - 5.4, 2, 1), (x + 5.4, 2, 1), (x + 5.4, 22, 1), (x - 5.4, 22, 1)], OR, "#a06a26", "#fff0a8", r=3, trait=0.9, hachures=False)
        d.forme(ellipse(x, 12, 2.2, 2.2), "#a06a26", r=2, trait=0.6)
    return brut(d, 120)


def etiquette():
    """Bande de papier déchirée, étirée en trois morceaux par le jeu (bouts de 60 px sur 600)."""
    d = Dessin(23, 200, 30, 900, 1.0)
    b = [(4, 4, 1), (60, 3.4), (140, 4.2), (196, 3.4, 1), (192, 8, 1), (197, 12, 1), (193, 17, 1), (197, 22, 1), (194, 26.6, 1), (140, 26), (60, 26.8), (5, 26, 1), (8, 21, 1), (3, 17, 1), (7, 11, 1), (3, 8, 1)]
    d.forme(b, "#f8e3b4", "#d9b888", "#fff3d0", r=2.6, trait=0.9, hachures=False)
    return brut(d, 90)


def cible():
    """Anneau de laiton où doit tomber le marteau."""
    d = Dessin(19, 100, 100, 768, 1.0)
    d.forme(ellipse(50, 50, 46, 46, 20), OR, "#a06a26", "#fff0a8", r=5, trait=1.3, trou=ellipse(50, 50, 36, 36, 20))
    d.trait([(p[0], p[1]) for p in ellipse(50, 50, 36, 36, 20)] + [(86, 50)], 1.2, fin=1)
    for i in range(8):
        a = i * np.pi / 4 + np.pi / 8
        d.forme(ellipse(50 + 41 * np.cos(a), 50 + 41 * np.sin(a), 2.1, 2.1), "#a06a26", r=2, trait=0.7)
    return brut(d, 256)


# --- Strates : une coupe de la montagne, de bas en haut ---------------------------------------------------------------
def strate(i):
    L, H = 160, 30
    d = Dessin(31 + i, L, H, 360, 1.0)
    roche = ["#8a7768", "#7d7f56", "#a18a6d", "#7281a0", "#7a4038"][i]
    fond = ["#4c4448", "#48512f", "#5a4636", "#2f4468", "#a83a20"][i]
    lueur = ["#7f8a6a", "#a9a94c", "#c79a58", "#7fc3d8", "#ffb03a"][i]
    d.forme(poly((-9, -9), (L + 9, -9), (L + 9, H + 9), (-9, H + 9)), roche, plat=True, trait=0)
    for k in range(70):
        r = np.random.default_rng(100 * i + k)
        x, y = r.uniform(0, L), r.uniform(0, H)
        d.trait([(x, y), (x + r.uniform(1, 4), y + r.uniform(-1.5, 1.5)), (x + r.uniform(4, 7), y + r.uniform(-2, 2))], 0.28)
    # Puits qui relie les niveaux, puis la salle.
    r = np.random.default_rng(7 + i)
    xs = np.linspace(26, L - 5, 12)
    haut = [(x, 6.6 + r.uniform(-1.6, 1.8)) for x in xs]
    bas = [(x, 25.4 + r.uniform(-1.1, 1.1)) for x in xs[::-1]]
    P = d.masque([(7, -9, 1), (17, -9, 1), (17.5, 8), (20, 11)] + haut + [(L - 2, 16)] + bas + [(20, 25), (17, 27), (17, H + 9, 1), (7, H + 9, 1), (8, 15)])
    d.forme(P, fond, plat=True, trait=0.55)
    x, y = d.xx / d.k, d.yy / d.k
    hal = np.exp(-(((x - 96) / 46) ** 2 + ((y - 20) / 10) ** 2)) + 0.09 * d.n1
    for s, a in ((0.32, 0.22), (0.62, 0.28), (0.86, 0.34)):
        q = (hal > s) & P & (d.c.mean(-1) > 0.17)
        d.c[q] = d.c[q] * (1 - a) + rgb(lueur) * a
    # Corde et barreaux du puits.
    for cx in (9.6, 14.4):
        d.trait([(cx, -2), (cx + 0.2, 15), (cx, H + 2)], 0.75, fin=1); d.trait([(cx, -2), (cx + 0.2, 15), (cx, H + 2)], 0.35, CORDE, fin=1)
    for yb in range(2, H, 5):
        d.forme([(8.4, yb), (15.6, yb - 0.4), (15.6, yb + 1.0), (8.4, yb + 1.2)], BOIS, r=1, trait=0.3, hachures=False)
    def pic(px, w, h, c=roche, bas_=False):
        d.forme([(px - w, 26.5, 1), (px + 0.3, 26.5 - h, 1), (px + w, 26.5, 1)] if bas_ else [(px - w, 4.5, 1), (px + 0.4, 4.5 + h, 1), (px + w, 4.5, 1)], c, r=1.6, trait=0.38)
    for px, w, h in ((34, 1.8, 8), (52, 1.2, 6), (74, 2.0, 9), (118, 1.5, 7), (146, 2.2, 9)):
        pic(px, w, h)
    if i == 0:
        for px in (44, 88, 132):
            for dx in (-6, 6):
                d.forme(poly((px + dx - 0.9, 8), (px + dx + 0.9, 8), (px + dx + 0.9, 26), (px + dx - 0.9, 26)), BOIS, r=1, trait=0.36)
            d.forme([(px - 8, 7, 1), (px + 8, 6.6, 1), (px + 8, 9, 1), (px - 8, 9.3, 1)], BOIS, r=1, trait=0.36)
        d.forme([(100, 26, 1), (102, 18, 1), (114, 18, 1), (116, 26, 1)], "#6b5a58", r=2, trait=0.4)
        for px in (104, 112):
            d.forme(ellipse(px, 26, 1.7, 1.7), "#8a4b2b", r=1, trait=0.36)
        for px in (104, 107.5, 111):
            met(d, poly((px - 2, 18), (px, 15.6), (px + 2, 18)), "bronze", r=1, trait=0.32)
    elif i == 1:
        for px, k, c in ((40, 0.12, "#eebc3e"), (47, 0.17, "#d9703a"), (66, 0.10, "#eebc3e"), (84, 0.19, "#eebc3e"), (96, 0.13, "#d9703a"), (110, 0.17, "#eebc3e"), (128, 0.12, "#d9703a"), (138, 0.18, "#eebc3e")):
            gros(d, px, 26.6, k, c)
    elif i == 2:
        for px, py, k in ((42, 23.6, 1.0), (50, 24.3, 0.8), (46, 20.4, 0.8), (104, 23.8, 1.0), (126, 24.2, 0.85), (132, 23.4, 1.0), (129, 20.0, 0.8)):
            crane(d, px, py, k)
        for px in (66, 70, 74, 78, 82):
            d.trait([(px, 26), (px - 2.4, 18), (px + 2, 12)], 1.7, fin=0.6); d.trait([(px, 26), (px - 2.4, 18), (px + 2, 12)], 1.0, OS, fin=0.6)
        d.trait([(62, 25.6), (74, 24.6), (88, 25.6)], 2.0, fin=0.7); d.trait([(62, 25.6), (74, 24.6), (88, 25.6)], 1.2, OS, fin=0.7)
    elif i == 3:
        for px, w, h in ((38, 1.8, 9), (41, 1.4, 12), (45, 1.5, 7), (88, 1.8, 10), (92, 2.0, 14), (96, 1.6, 9), (134, 1.8, 12), (138, 1.5, 8)):
            d.forme([(px - w, 26.5, 1), (px - w, 26.5 - h * 0.75, 1), (px + 0.4, 26.5 - h, 1), (px + w, 26.5 - h * 0.7, 1), (px + w, 26.5, 1)], "#8fdcec", "#3f86b4", "#eaffff", r=1.6, trait=0.38, hachures=False)
        d.forme([(50, 24.4), (66, 23.4), (82, 24.4), (84, 26), (66, 27), (49, 26)], "#5fb4d0", "#3a7fa8", "#d3f6ff", r=2, trait=0.34, hachures=False)
        d.trait([(56, 24.8), (64, 24.4)], 0.4, "#ffffff"); d.trait([(70, 25.4), (76, 25.1)], 0.4, "#ffffff")
    else:
        d.forme([(22, 24.6), (50, 23.6), (80, 25), (110, 23.8), (156, 24.8), (156, 29), (90, 28), (22, 29)], "#ff9a2e", "#e8501f", "#fff0a0", r=3, trait=0.4, hachures=False, dans=P)
        for px, w, h in ((40, 3, 8), (70, 4, 6), (104, 2.6, 10), (136, 3.6, 7)):
            pic(px, w, h, "#5a2c2a", True)
        for px, py in ((56, 21), (86, 18), (92, 21.5), (120, 20), (148, 18)):
            d.forme(ellipse(px, py, 0.55, 0.7, 8), "#ffd25a", plat=True, trait=0)
    im = np.dstack([d.c, np.ones(d.a.shape)])
    return Image.fromarray((np.clip(im, 0, 1) * 255).astype(np.uint8), "RGBA").resize((960, 180), Image.LANCZOS)


def gros(d, x, y, k, c):
    f = lambda p: [(x + (a - 50) * k, y + (b - 92) * k) + tuple(q) for a, b, *q in p]
    d.forme(f([(42, 46), (58, 46), (60, 70), (64, 92), (36, 92), (40, 70)]), "#efe0c0", "#b3946f", r=1.6, trait=0.34, hachures=False)
    d.forme(f([(4, 48), (14, 20), (50, 4), (86, 20), (96, 48), (70, 55), (50, 57), (30, 55)]), c, r=3, trait=0.42)
    for a, b, r in ((32, 28, 7), (60, 20, 6), (74, 38, 6)):
        d.forme(f(ellipse(a, b, r, r * 0.8, 8)), "#fff4cf", plat=True, trait=0.16)


def crane(d, x, y, k):
    f = lambda p: [(x + a * k, y + b * k) + tuple(q) for a, b, *q in p]
    d.forme(f([(-3.4, 0), (-2.6, -3), (0.4, -3.8), (3.2, -2.4), (3.4, 0.4), (2, 1.6), (1.8, 3, 1), (-1.6, 3, 1), (-2, 1.5)]), OS, "#b99c7a", r=2.4, trait=0.38)
    for a in (-1.4, 1.3):
        d.forme(f(ellipse(a, 0, 0.85, 0.95, 8)), ENCRE, plat=True, trait=0)
    d.trait(f([(0, 1), (0.1, 1.8)]), 0.4)


# --- Écran titre ----------------------------------------------------------------------------------------------------
def titre():
    from fontTools.ttLib import TTFont
    import io
    t = TTFont(R + "/assets/fonts/titre.woff2"); t.flavor = None
    b = io.BytesIO(); t.save(b)
    d = Dessin(14, 236, 136, 1360, 1.0)
    def mots(txt, taille, x, y, courbe):
        """Lettres posées une à une, dansantes, avec leur masque."""
        b.seek(0); f = ImageFont.truetype(io.BytesIO(b.getvalue()), int(taille * d.k))
        T = np.zeros((d.H, d.W), bool)
        for i, c in enumerate(txt):
            w = f.getlength(c)
            u = Image.new("L", (int(w * 1.8), int(taille * d.k * 1.9)))
            ImageDraw.Draw(u).text((w * 0.4, taille * d.k * 0.2), c, font=f, fill=255)
            u = u.rotate(courbe[i][0], Image.BICUBIC, center=(w * 0.9, taille * d.k * 0.8))
            v = Image.new("L", (d.W, d.H)); v.paste(u, (int(x * d.k - w * 0.4), int((y + courbe[i][1]) * d.k)))
            T |= np.asarray(v) > 127
            x += w / d.k + taille * 0.015
        return T
    D = mots("Dungeon", 47, 8, 0, [(4, 3), (-3, 0), (3, -1), (-4, -2), (4, -1), (-2, 0), (4, 2)])
    A = mots("Raty", 72, 58, 30, [(5, 2), (-4, 0), (4, -1), (-5, 1)])
    for T, c, o, e, r in ((D, "#f3e4bf", "#b98f5f", "#fffdf0", 4), (A, "#f0772c", "#a52c20", "#ffd98a", 5)):
        # Épaisseur : la même lettre décalée, à l'encre.
        ep = np.zeros_like(T)
        for q in range(0, int(2.6 * d.k), 3):
            ep |= np.roll(np.roll(T, q, 0), int(q * 0.45), 1)
        ep = nd.binary_dilation(ep, iterations=int(0.75 * d.k))
        d.forme(ep, "#2c1712", plat=True, trait=0)
        d.forme(T, c, o, e, r=r, trait=0.8, seuil=(0.40, 0.84))
    return d.sortie(700, 0.9)


def creature(nom):
    ims = Image.open(os.path.join(os.environ.get("PIECES", "/tmp/p"), nom + ".png"))
    d = Dessin(sum(map(ord, nom)))
    d.image(ims, k={"chauve_souris": 1.0}.get(nom, 0.98))
    return d
