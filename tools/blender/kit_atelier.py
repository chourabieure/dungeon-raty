"""Atelier creusé : camp de départ, postes de travail, boutique, routes. Avant vers +Z, comme kit_forge. Une case = 2 m."""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
import math, numpy as np
from sculpt import Sculpt, build_kit, rot
G = (.62, .57, .52); GD = (.50, .45, .44); GC = (.72, .67, .60); BOIS = (.66, .47, .31); BD = (.51, .35, .25); BC = (.80, .61, .40); FER = (.50, .48, .50); BR = (.72, .42, .32); CUIR = (.58, .40, .27)
TOILE = (.88, .80, .64); ROUGE = (.70, .27, .21); VERT = (.42, .50, .30); BLEU = (.36, .45, .58); OR = (.86, .66, .30); CORDE = (.78, .66, .46); NOIR = (.20, .18, .20); FEU = (1., .55, .15)
P = {}
C, S_, TAU = math.cos, math.sin, math.tau
def pieds(s, x, z, h, r=.035, col=BD):
    for a in (-x, x):
        for b in (-z, z): s.box((a, h / 2, b), (r, h / 2, r), col, "bois", r=.008)
    return s

# --- Forge, premier et dernier niveau (le `fourneau` de kit_forge est entre les deux). Même gueule, même hauteur de foyer.
s = Sculpt()
for i in range(15): a = i / 15 * TAU; r = .56 + .03 * (i % 2); s.ball((C(a) * r, .16, S_(a) * r * .82), (.15, .17 + .03 * (i % 3), .14), (G, GD, GC)[i % 3], "pierre", k=0)
for i in range(11): a = math.pi + i / 10 * math.pi; s.ball((C(a) * .54, .42, S_(a) * .44), (.14, .15 + .02 * (i % 2), .13), (GD, G)[i % 2], "pierre", k=0)
s.ball((0, .52, -.40), (.44, .42, .20), (.70, .48, .36), "peau", k=.05).cyl((0, .28, .02), .47, .30, (.36, .30, .28), "pierre", r=.02)
rg = np.random.default_rng(2)
for i in range(24): a = i * 2.399; q = .40 * math.sqrt(i / 24); s.ball((C(a) * q, .60 + .06 * (1 - q), S_(a) * q * .8 + .04), rg.uniform(.05, .075), FEU if i % 3 else (.12, .09, .08), "lueur" if i % 3 else "pierre", k=0)
P["foyer_fortune"] = (s, dict(tris=1300, px=512, res=140, rough=.008, freq=8))
s = Sculpt().box((0, .45, 0), (.86, .45, .66), BR, "pierre", r=.03).box((0, 1.30, -.08), (.70, .55, .54), BR, "pierre", r=.04, taper=-.12, k=.03).cyl((0, 2.35, -.14), .40, .75, BR, "pierre", r=.03, taper=-.20, k=.03)
s.box((0, .98, .34), (.44, .28, .54), sub=True, r=.13).box((0, .74, .34), (.48, .035, .36), (.36, .36, .38), "pierre", r=.015)
for i in range(28): s.ball((rg.uniform(-.38, .38), .79 + rg.uniform(0, .06), rg.uniform(-.08, .46)), rg.uniform(.045, .075), (1., .66, .22) if i % 4 else (.95, .30, .08), "lueur", k=0)
for y, r in ((.90, 0), (1.72, 0)): s.box((0, y, -.03), (.90 if y < 1 else .66, .035, .70 if y < 1 else .56), FER, "fer", r=.01)
s.box((0, .98, .34), (.44, .28, .54), sub=True, r=.13)
for y in (2.0, 2.75): s.ring((0, y, -.14), .43 - (y - 2) * .10, .025, FER)
for g in (-1, 1): s.limb((g * .80, .20, .50), (g * .80, 1.55, .50), .055, .055, (.80, .55, .32), "metal", k=0).limb((g * .80, 1.55, .50), (g * .40, 1.90, .20), .055, .055, (.80, .55, .32), "metal", k=0).ring((g * .80, .90, .50), .070, .020, FER)
for i in range(9): a = math.pi * i / 8; s.box((C(a) * .50, 1.00 + S_(a) * .32, .57), (.055, .09, .10), GC, "pierre", r=.015, R=rot("z", math.degrees(a) - 90))
P["haut_fourneau"] = (s, dict(tris=2200, px=512, res=190, rough=.010, freq=9))

# --- Camp de départ
s = Sculpt()
for g in (-1, 1): s.box((g * .44, .56, 0), (.022, .80, .88), TOILE, "tissu", r=.02, R=rot("z", g * 38)); s.box((g * .74, .30, .30), (.024, .16, .20), ROUGE, "tissu", r=.02, R=rot("z", g * 38))
s.box((0, .50, -.80), (.42, .46, .018), (.80, .71, .55), "tissu", r=.015, taper=-.9)
for z in (-.88, .88):
    for g in (-1, 1): s.limb((g * .92, -.02, z), (-g * .10, 1.30, z), .026, .022, BD, "bois", k=0)
s.limb((0, 1.17, -1.0), (0, 1.17, 1.0), .028, .028, BD, "bois", k=0).box((0, .06, .05), (.32, .05, .72), VERT, "tissu", r=.04).ball((0, .13, -.52), (.22, .08, .13), TOILE, "tissu")
P["tente"] = (s, dict(tris=1100, px=512, res=150, rough=.008, freq=5))
s = Sculpt()
for x in (-.62, .62): s.cyl((x, .38, 0), .23, .38, BOIS, "bois", r=.02).ring((x, .16, 0), .235, .013, FER).ring((x, .60, 0), .235, .013, FER)
for i in range(3): s.box((0, .80 + .004 * i, -.20 + i * .20), (.98 - .04 * (i % 2), .025, .092), (BC, BOIS, BC)[i], "bois", r=.006, R=rot("y", (i - 1) * 1.2))
s.box((.45, .85, .02), (.13, .03, .10), CUIR, "cuir", r=.01).box((-.48, .84, 0), (.10, .015, .13), TOILE, "tissu", r=.006, R=rot("y", 15)).ball((.10, .845, .05), (.05, .02, .05), OR, "metal", k=0)
P["comptoir_fortune"] = (s, dict(tris=900, px=256, res=150))

# --- Boutique
def etal(col, toit=True):
    s = pieds(Sculpt(), .84, .30, .80).box((0, .80, 0), (.92, .030, .36), BOIS, "bois", r=.01).box((0, .60, .34), (.90, .17, .012), col, "tissu", r=.01).box((0, .845, 0), (.80, .018, .26), TOILE, "tissu", r=.014).box((0, .22, 0), (.84, .018, .30), BD, "bois", r=.008)
    for i in range(6): s.ball((-.75 + i * .30, .43, .34), (.15, .07, .012), col, "tissu", k=0)
    if toit:
        for x in (-.88, .88): s.limb((x, 0, -.36), (x, 2.05, -.36), .030, .026, BD, "bois", k=0)
        for i in range(8): s.box((-.805 + i * .23, 1.92, .08), (.114, .014, .56), col if i % 2 else TOILE, "tissu", r=.012, R=rot("x", 16)); s.ball((-.805 + i * .23, 1.74, .615), (.112, .09, .014), col if i % 2 else TOILE, "tissu", k=0)
        for x in (-.88, .88): s.limb((x, 1.45, -.36), (x, 1.80, .40), .018, .018, BD, "bois", k=0)
    return s
P["etal"] = (etal(ROUGE), dict(tris=1300, px=512, res=170)); 
s = Sculpt().box((0, .40, 0), (.92, .40, .34), BD, "bois", r=.012).box((0, .82, 0), (.95, .03, .37), BC, "bois", r=.01).box((0, .865, 0), (.84, .018, .28), BLEU, "tissu", r=.014)
for i in range(4): s.box((-.68 + i * .455, .42, .345), (.18, .26, .012), BOIS, "bois", r=.01).ball((-.68 + i * .455, .42, .365), .022, OR, "metal", k=0)
for x in (-.90, .90):
    for z in (-.32, .32): s.box((x, 1.22, z), (.022, .40, .022), OR, "metal", r=.005)
for z in (-.32, .32): s.box((0, 1.62, z), (.92, .025, .025), OR, "metal", r=.005)
for x in (-.90, .90): s.box((x, 1.62, 0), (.025, .025, .34), OR, "metal", r=.005)
s.box((0, 1.70, 0), (.40, .07, .03), BC, "bois", r=.03).ball((0, 1.72, .03), (.07, .05, .02), OR, "metal", k=0)
P["vitrine"] = (s, dict(tris=1100, px=512, res=170))
s = pieds(Sculpt(), .80, .24, 1.95, .035).box((0, 1.90, 0), (.86, .03, .28), BOIS, "bois", r=.01)
for y in (.30, .85, 1.38): s.box((0, y, 0), (.82, .02, .25), BOIS, "bois", r=.008)
for i, (x, y, r, col) in enumerate(((-.55, .97, .10, CUIR), (-.25, .95, .08, ROUGE), (.10, .96, .09, OR), (.50, .98, .11, BLEU), (-.50, 1.47, .075, VERT), (-.12, 1.48, .08, TOILE), (.30, 1.47, .07, ROUGE), (.58, 1.48, .08, CUIR))): s.ball((x, y, 0), (r, r * 1.1, r), col, "tissu" if i % 2 else "lisse", k=0).cyl((x, y + r, 0), r * .4, r * .35, col, "tissu", k=.01)
for x, w in ((-.45, .28), (.32, .34)): s.box((x, .50, 0), (w, .17, .20), BC, "bois", r=.01)
P["provisions"] = (s, dict(tris=1200, px=512, res=170))
s = Sculpt().limb((-.70, 0, 0), (-.70, 2.5, 0), .06, .05, BD, "bois", k=0).limb((-.80, 2.30, 0), (.62, 2.36, 0), .045, .04, BD, "bois", k=0).limb((-.70, 1.80, 0), (-.25, 2.30, 0), .03, .03, BD, "bois", k=0).box((.12, 1.78, 0), (.42, .30, .035), BC, "bois", r=.03)
for x in (-.18, .42): s.limb((x, 2.04, 0), (x, 2.34, 0), .012, .012, FER, "fer", k=0)
for z in (-.045, .045): s.box((.12, 1.72, z), (.17, .035, .02), OR, "metal", r=.008).box((.12, 1.80, z), (.07, .05, .02), OR, "metal", r=.008).box((.12, 1.87, z), (.20, .035, .02), OR, "metal", r=.008).limb((.30, 1.88, z), (.42, 1.90, z), .03, .008, OR, "metal")
for i in range(5): a = i / 5 * TAU; s.ball((-.70 + C(a) * .15, .06, S_(a) * .15), .10, G, "pierre", k=0)
P["grande_enseigne"] = (s, dict(tris=800, px=256, res=170))

# --- Postes de transformation
s = Sculpt().cyl((0, .12, 0), .62, .12, G, "pierre", r=.03).ball((0, .30, 0), (.58, .72, .58), BR, "pierre", k=.03).ball((0, .34, 0), (.42, .50, .42), sub=True).box((0, .38, .50), (.21, .22, .40), sub=True, r=.10).cyl((0, 1.10, -.05), .13, .24, BR, "pierre", r=.02, k=.03).cyl((0, 1.30, -.05), .08, .14, sub=True)
for i in range(14): s.ball((rg.uniform(-.25, .25), .28 + rg.uniform(0, .05), rg.uniform(-.2, .38)), .055, FEU if i % 3 else (.15, .1, .1), "lueur" if i % 3 else "pierre", k=0)
for i in range(7): a = math.pi * i / 6; s.box((C(a) * .26, .42 + S_(a) * .22, .56), (.05, .06, .07), GC, "pierre", r=.012, R=rot("z", math.degrees(a) - 90))
for i in range(5): s.box((.68, .05 + .075 * (i // 2), .22 + .17 * (i % 2)), (.12, .034, .07), (.80, .40, .28), "pierre", r=.008)
P["four_briques"] = (s, dict(tris=1500, px=512, res=150, rough=.012, freq=8))
s = Sculpt().cyl((-.42, .26, .22), .25, .26, BD, "bois", r=.02).cyl((-.42, .525, .22), .235, .012, BC, "lisse")
s.limb((-.50, .74, .20), (-.02, 1.02, .24), .018, .020, BOIS, "bois", k=0).box((-.50, .66, .20), (.10, .11, .022), (.80, .80, .84), "metal", r=.01, R=rot("z", -28))
for x in (.20, .78):
    for g in (-1, 1): s.limb((x, 0, -.10 + g * .30), (x, .82, -.10 - g * .16), .032, .028, BD, "bois", k=0)
s.limb((.0, .66, -.10), (.98, .68, -.10), .115, .105, BD, "bois", k=0).cyl((.99, .68, -.10), .095, .012, BC, "lisse", R=rot("z", 90))
for i in range(5): s.box((-.45, .035 + i * .05, -.55), (.44, .018, .10 + .02 * (i % 2)), BC if i % 2 else BOIS, "bois", r=.005, R=rot("y", (i % 3 - 1) * 2))
P["scierie"] = (s, dict(tris=1100, px=512, res=160))
s = Sculpt().box((0, .30, 0), (.50, .30, .34), GD, "pierre", r=.03).box((-.05, .70, 0), (.34, .10, .24), GC, "pierre", r=.02, R=rot("y", 8)).box((.36, .635, .22), (.05, .035, .10), FER, "fer", r=.01, R=rot("y", 30)).limb((.34, .64, .22), (.12, .66, .32), .016, .014, BOIS, "bois", k=0).limb((-.05, .83, .10), (.10, .98, .12), .018, .010, FER, "fer", k=0)
for i in range(4): s.box((-.74, .04 + i * .07, 0), (.17, .030, .24), GC if i % 2 else G, "pierre", r=.01, R=rot("y", (i % 3 - 1) * 5))
for i in range(6): s.ball((.55 + .10 * C(i * 2.4), .03, .30 * S_(i * 2.4)), .05, G, "pierre", k=0)
P["taille"] = (s, dict(tris=760, px=256, res=140, rough=.006, freq=9))
s = pieds(Sculpt(), .78, .28, .72).box((0, .74, 0), (.86, .03, .34), BD, "bois", r=.01).cyl((-.45, .98, 0), .22, .22, BR, "pierre", r=.03, taper=-.15).cyl((-.45, 1.22, 0), .11, .10, sub=True).box((-.45, .92, .20), (.09, .08, .14), sub=True, r=.04)
for i in range(6): s.ball((-.45 + .05 * (i % 3 - 1), .87, .05 + .03 * (i % 2)), .045, FEU, "lueur", k=0)
for i, (x, r, h, col) in enumerate(((.0, .065, .14, (.62, .84, .80)), (.20, .05, .19, (.86, .66, .40)), (.38, .07, .11, (.55, .70, .86)), (.58, .045, .16, (.80, .52, .52)))): s.cyl((x, .77 + h * .6, 0), r, h * .6, col, "cristal", r=.02).cyl((x, .77 + h * 1.4, 0), r * .4, h * .30, col, "cristal", k=.01)
s.limb((.05, .80, .22), (.75, .82, .20), .012, .012, FER, "fer", k=0)
P["verrerie"] = (s, dict(tris=1100, px=256, res=160))
s = Sculpt()
for x in (-.70, .70): s.box((x, .85, 0), (.04, .85, .05), BD, "bois", r=.01).box((x, .05, 0), (.05, .05, .36), BD, "bois", r=.01)
for y in (.42, 1.62): s.limb((-.76, y, 0), (.76, y, 0), .045, .045, BOIS, "bois", k=0)
s.box((0, 1.02, 0), (.58, .58, .010), TOILE, "tissu", r=.006)
for i, col in enumerate((ROUGE, BLEU, ROUGE, OR)): s.box((0, .56 + i * .11, 0), (.585, .035, .016), col, "tissu", r=.006)
for i in range(12): s.limb((-.55 + i * .10, 1.02, .02), (-.55 + i * .10, 1.60, .01), .006, .006, CORDE, "tissu", k=0)
s.box((0, .25, .40), (.45, .022, .12), BOIS, "bois", r=.008).box((-.35, .12, .40), (.03, .12, .10), BD, "bois", r=.006).box((.35, .12, .40), (.03, .12, .10), BD, "bois", r=.006).ball((.15, .33, .40), (.10, .08, .10), CORDE, "tissu", k=0)
P["metier"] = (s, dict(tris=1100, px=256, res=160))
s = pieds(Sculpt(), .60, .28, .74, .04).box((0, .77, 0), (.70, .035, .36), BC, "bois", r=.012).box((0, .81, .02), (.30, .012, .22), VERT, "tissu", r=.006).box((-.52, .92, -.10), (.12, .12, .18), BD, "bois", r=.01)
for i in range(3): s.box((-.52, .84 + i * .075, .09), (.10, .028, .008), BOIS, "bois", r=.004).ball((-.52, .84 + i * .075, .105), .012, OR, "metal", k=0)
s.limb((.40, .80, -.12), (.40, 1.10, -.12), .018, .015, OR, "metal", k=0).limb((.40, 1.10, -.12), (.14, 1.16, .02), .015, .012, OR, "metal", k=0).ring((.08, 1.10, .04), .085, .014, OR, "metal", R=rot("x", 25))
for i, col in enumerate(((.86, .22, .26), (.26, .46, .86), (.24, .70, .42))): s.box((-.12 + i * .13, .85, .08), (.032, .032, .032), col, "cristal", r=.004, R=rot("x", 45) @ rot("z", 35))
P["sertissage"] = (s, dict(tris=1000, px=256, res=150))
s = pieds(Sculpt(), .74, .28, .78, .04).box((0, .80, 0), (.84, .035, .36), BC, "bois", r=.012).box((.40, .86, .02), (.24, .018, .17), BOIS, "bois", r=.01).box((.38, .885, .02), (.13, .006, .025), (.82, .82, .86), "metal", r=.003).limb((.52, .89, .02), (.64, .89, .02), .014, .014, BD, "bois", k=0)
s.ball((-.42, .93, 0), (.19, .15, .19), NOIR, "fer", k=0).cyl((-.42, 1.10, 0), .3, .08, sub=True).ring((-.42, 1.02, 0), .165, .014, FER).cyl((-.42, 1.00, 0), .15, .006, (.72, .42, .18), "lisse")
for i, (x, col) in enumerate(((-.05, (.86, .42, .24)), (.06, (.60, .66, .34)), (.0, (.90, .80, .56)))): s.ball((x, .87, .10 - i * .10), (.055, .045, .055), col, "peau", k=0)
for x in (-.74, .74): s.limb((x, .80, -.28), (x, 1.70, -.28), .024, .022, BD, "bois", k=0)
s.limb((-.78, 1.66, -.28), (.78, 1.66, -.28), .022, .022, BD, "bois", k=0)
for i in range(4): x = -.50 + i * .33; s.limb((x, 1.64, -.28), (x, 1.46, -.27), .008, .008, CORDE, "tissu", k=0).ball((x, 1.36, -.27), (.05, .10, .05), ((.80, .46, .30), (.92, .86, .70), (.58, .62, .34), (.76, .36, .28))[i], "peau", k=0)
P["cuisine"] = (s, dict(tris=1300, px=512, res=160))

# --- Confort
s = Sculpt().box((0, .42, 0), (.80, .030, .16), BC, "bois", r=.012).limb((-.60, .40, 0), (.60, .40, 0), .02, .02, BD, "bois", k=0)
for x in (-.60, .60): s.box((x, .20, 0), (.04, .20, .13), BD, "bois", r=.012, taper=.1)
P["banc"] = (s, dict(tris=300, px=256))
s = Sculpt().cyl((0, .70, 0), .50, .035, BC, "bois", r=.012).cyl((0, .36, 0), .07, .34, BD, "bois", r=.01)
for a in (0, 90): s.box((0, .04, 0), (.36, .035, .05), BD, "bois", r=.01, R=rot("y", a))
s.cyl((.18, .80, .06), .06, .07, BOIS, "bois", r=.012).ring((.18, .80, .06), .062, .006, FER).ring((.25, .80, .06), .03, .008, BD, "bois", R=rot("x", 90)).cyl((-.16, .745, -.10), .14, .010, GC, "lisse", taper=.2).ball((-.16, .78, -.10), (.09, .04, .08), (.80, .52, .30), "peau", k=0)
for i in range(3): a = i * TAU / 3 + .6; s.cyl((C(a) * .74, .34, S_(a) * .74), .16, .025, BOIS, "bois", r=.01); [s.limb((C(a) * .74 + C(b) * .09, .33, S_(a) * .74 + S_(b) * .09), (C(a) * .74 + C(b) * .14, 0, S_(a) * .74 + S_(b) * .14), .018, .016, BD, "bois", k=0) for b in (0, 2.1, 4.2)]
P["table"] = (s, dict(tris=1000, px=256, res=160))
s = Sculpt().limb((0, 0, 0), (0, 2.05, 0), .055, .042, BD, "bois", k=0).limb((0, 1.95, 0), (.36, 2.02, 0), .028, .022, BD, "bois", k=0).limb((0, 1.62, 0), (.22, 1.98, 0), .018, .018, BD, "bois", k=0).limb((.33, 2.0, 0), (.33, 1.88, 0), .008, .008, FER, "fer", k=0)
s.cyl((.33, 1.70, 0), .075, .10, (1., .86, .46), "lueur", r=.03).cyl((.33, 1.845, 0), .11, .035, FER, "fer", taper=-.7, r=.006).cyl((.33, 1.585, 0), .09, .015, FER, "fer")
for i in range(4): a = i / 4 * TAU + .78; s.limb((.33 + C(a) * .085, 1.59, S_(a) * .085), (.33 + C(a) * .085, 1.84, S_(a) * .085), .008, .008, FER, "fer", k=0)
for i in range(5): a = i / 5 * TAU; s.ball((C(a) * .12, .04, S_(a) * .12), .085, G if i % 2 else GD, "pierre", k=0)
P["lampadaire"] = (s, dict(tris=760, px=256, res=180))
s = Sculpt().box((0, .012, 0), (.90, .012, .90), ROUGE, "tissu", r=.010).box((0, .017, 0), (.76, .012, .76), OR, "tissu", r=.010).box((0, .021, 0), (.70, .012, .70), (.52, .20, .18), "tissu", r=.010).box((0, .025, 0), (.34, .012, .34), OR, "tissu", r=.010, R=rot("y", 45)).box((0, .029, 0), (.27, .012, .27), VERT, "tissu", r=.010, R=rot("y", 45))
P["tapis"] = (s, dict(tris=160, px=256, res=200))
s = Sculpt().cyl((0, .17, 0), .19, .17, (.76, .46, .34), "peau", r=.02, taper=.18).ring((0, .33, 0), .215, .022, (.82, .54, .40), "peau").cyl((0, .325, 0), .19, .02, (.32, .24, .20), "peau")
for x, z, h, r, col in ((0, 0, .82, .20, (.80, .42, .32)), (.12, .06, .60, .12, (.88, .66, .34)), (-.10, .06, .54, .10, (.84, .50, .36))): s.ball((x, h + .02, z), (r, r * .60, r), col, "peau", k=0).ball((x, h - r * .30, z), (r * .92, r * .42, r * .92), sub=True).limb((x * .6, .28, z * .6), (x, h + .02, z), .034, .027, (.93, .87, .73), "peau", k=0).ball((x, h + .01, z), (r * .85, r * .14, r * .85), (1., .88, .58), "lueur", k=0)
P["pot_champi"] = (s, dict(tris=800, px=256, res=130))
s = Sculpt().box((0, .14, 0), (.40, .14, .40), G, "pierre", r=.03).box((0, .34, 0), (.32, .08, .32), GC, "pierre", r=.02).limb((0, .45, 0), (0, .86, 0), .21, .17, GC, "pierre").ball((0, 1.14, .02), (.23, .20, .20), GC, "pierre", k=.03).ball((0, 1.10, .22), (.05, .05, .08), GC, "pierre")
for g in (-1, 1): s.limb((g * .18, 1.16, 0), (g * .50, 1.28, -.05), .075, .012, GC, "pierre", k=.03).path([(g * .19, .82, 0), (g * .30, .66, .10), (g * .10, .60, .22)], [.075, .065, .06], GC, "pierre", k=.03).ball((g * .085, 1.17, .175), (.045, .05, .03), (.40, .36, .36), "pierre", k=0)
s.limb((0, .44, .26), (0, .94, .26), .026, .026, OR, "metal", k=0).box((0, .96, .26), (.13, .065, .07), OR, "metal", r=.01)
P["statue"] = (s, dict(tris=1200, px=256, res=150, rough=.006, freq=10))
s = Sculpt()
for i in range(7): s.limb((-.28 + .19 * (i % 4) if i < 4 else -.19 + .19 * (i - 4), .10 + .16 * (i >= 4), -.40), (-.28 + .19 * (i % 4) if i < 4 else -.19 + .19 * (i - 4), .10 + .16 * (i >= 4), .40), .092, .088, BD if i % 2 else (.56, .40, .28), "bois", k=0)
P["tas_bois"] = (s, dict(tris=500, px=256, res=110))
s = Sculpt()
for i in range(11): a = i * 2.399; q = .34 * math.sqrt((i % 7) / 7); s.box((C(a) * q, .10 + .16 * (i >= 7), S_(a) * q), (.13, .10, .11), (G, GD, GC)[i % 3], "pierre", r=.03, R=rot("y", i * 37) @ rot("x", (i * 17) % 20 - 10))
P["tas_pierre"] = (s, dict(tris=520, px=256, res=110, rough=.006))
s = Sculpt()
for y in range(3):
    for i in range(6): s.box((-.21 + (i % 3) * .21, .055 + y * .11, -.11 + (i // 3) * .22), (.095, .050, .100), (.78, .40, .28) if (i + y) % 3 else (.70, .34, .26), "pierre", r=.01)
P["pile_briques"] = (s, dict(tris=520, px=256, res=110))

# --- Routes. Dallages 2 x 2 m posés au sol : dessus à ~3 cm, bords enterrés.
def route(cols, mat, n, r, h, seed, terre=None):
    rg = np.random.default_rng(seed); s = Sculpt()
    if terre: s.box((0, -.03, 0), (1.0, .045, 1.0), terre, "peau", r=.004)
    for i in range(n):
        for j in range(n):
            x = -1 + (i + .5 + (.25 if j % 2 else -.25) * (n > 4)) * 2 / n; z = -1 + (j + .5) * 2 / n; w = 1 / n
            if abs(x) + w * .8 > 1.02: x = math.copysign(1.0 - w * .82, x)
            if r: s.ball((x + rg.uniform(-.2, .2) * w, .0, z + rg.uniform(-.2, .2) * w), (w * rg.uniform(.62, .92), h, w * rg.uniform(.62, .92)), cols[rg.integers(len(cols))], mat, k=0)
            else: s.box((x, .0, z), (w * .93, h * rg.uniform(.8, 1.05), w * .93), cols[rg.integers(len(cols))], mat, r=.012, R=rot("y", rg.uniform(-2, 2)))
    return s
P["route_1"] = (route((G, GC, GD), "pierre", 7, 1, .034, 1, (.56, .44, .34)), dict(tris=460, px=512, res=170, ao=1)); P["route_2"] = (route((G, GC, GD, (.60, .52, .46)), "pierre", 5, 0, .036, 2, (.42, .36, .33)), dict(tris=500, px=512, res=170)); 
s = route((GC, (.80, .75, .66), (.76, .70, .62)), "pierre", 2, 0, .038, 3, (.50, .42, .38)); s.box((0, .032, 0), (.20, .012, .20), (.70, .36, .28), "pierre", r=.008, R=rot("y", 45)); P["route_3"] = (s, dict(tris=240, px=512, res=170))
# Porche de pierre au débouché d'une route
s = Sculpt()
for g in (-1, 1):
    for i in range(6): s.box((g * 1.06, .20 + i * .39, 0), (.20 + .03 * (i % 2), .195, .24), (GC, G)[i % 2], "pierre", r=.03)
for i in range(9): a = math.pi * i / 8; s.box((C(a) * 1.06, 2.36 + S_(a) * .62, 0), (.20, .17, .26 if i != 4 else .32), GC if i % 2 else G, "pierre", r=.03, R=rot("z", math.degrees(a)))
P["porche"] = (s, dict(tris=900, px=512, res=170, rough=.008, freq=8))
s = Sculpt()
for i in range(7): s.box((0, .10 + i * .20, .75 - i * .30), (.95, .10 + (i * .0), .17), (G, GC)[i % 2], "pierre", r=.02).box((0, i * .10, .75 - i * .30), (.93, .005 + i * .10, .165), GD, "pierre", r=.004)
P["marches"] = (s, dict(tris=420, px=256, res=130, rough=.006))
s = Sculpt().ball((0, .22, 0), (.52, .36, 1.35), BOIS, "bois", k=0).box((0, .62, 0), (.8, .30, 1.6), sub=True, r=0).ball((0, .30, 0), (.44, .30, 1.24), sub=True)
for z in (-.55, .30): s.box((0, .28, z), (.46, .02, .11), BC, "bois", r=.008)
s.limb((.30, .34, -.70), (.62, .42, .60), .020, .020, BC, "bois", k=0).ball((.66, .43, .78), (.03, .03, .20), BC, "bois", k=.02).box((-.05, .30, .75), (.18, .14, .16), BD, "bois", r=.01)
P["barque"] = (s, dict(tris=760, px=256, res=160))

if __name__ == "__main__": build_kit("atelier", P, 4096 if "--grand" in sys.argv else 3072)
