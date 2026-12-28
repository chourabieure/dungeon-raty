import sys, os; sys.path.insert(0, os.path.dirname(__file__))
import math, numpy as np
from sculpt import Sculpt, build_kit, rot
BOIS = (.46, .30, .17); BD = (.31, .20, .12); FER = (.34, .35, .38); M = (.92, .92, .92); CUIR = (.40, .25, .14); PEAU = (.86, .66, .52); BR = (.47, .29, .22)
P = {}
# --- objets forgés : métal gris clair, teinté en jeu par la couleur du métal
s = Sculpt().ball((0, .12, 0), (.155, .13, .155), M, "metal", k=0).cyl((0, .32, 0), .30, .12, sub=True).cyl((0, .19, 0), .130, .10, sub=True).ring((0, .20, 0), .142, .013, M, "metal")
for g in (-1, 1): s.ring((g * .165, .165, 0), .034, .009, M, "metal", R=rot("x", 90))
for a in (0, 120, 240): s.ball((math.cos(math.radians(a)) * .09, .01, math.sin(math.radians(a)) * .09), .022, M, "metal", k=.02)
P["marmite"] = (s, dict(tris=1500, px=256, res=130))


def lame(L, w, garde, poignee):
    s = Sculpt().limb((0, -poignee, 0), (0, .0, 0), .015, .016, CUIR, "cuir", k=0).ball((0, -poignee - .018, 0), .022, M, "metal", k=0).box((0, .012, 0), (.013, .012, garde), M, "metal", r=.005)
    return s.box((0, .02 + L / 2, 0), (.0075, L / 2, w), M, "metal", r=.004, taper=-.15).box((0, .02 + L * .42, 0), (.0092, L * .36, w * .22), (.62, .62, .62), "metal", r=.003).limb((0, L + .01, 0), (0, L + .07, 0), .012, .002, M, "metal", k=.02)
P["dague"] = (lame(.22, .024, .050, .09), dict(tris=420, px=256, res=160)); P["epee"] = (lame(.56, .032, .090, .13), dict(tris=460, px=256, res=210))
s = Sculpt().limb((0, -.30, 0), (0, .34, 0), .016, .019, BOIS, "bois", k=0).box((0, .26, -.02), (.024, .046, .045), M, "metal", r=.008).ball((0, .26, -.11), (.014, .135, .095), M, "metal", k=.02).ball((0, .26, .055), (.018, .035, .05), M, "metal", k=.02)
P["hache"] = (s, dict(tris=480, px=256, res=160))
s = Sculpt().ball((0, 0, .05), (.26, .30, .09), M, "metal", k=0).box((0, 0, .19), (.4, .4, .11), sub=True, r=.0).ball((0, 0, -.035), (.065, .065, .045), M, "metal", k=.008)
for i in range(8): a = i / 8 * math.tau; s.ball((math.cos(a) * .205, math.sin(a) * .238, .005), .014, (.7, .7, .7), "metal", k=0)
P["bouclier"] = (s, dict(tris=560, px=256, res=130))
s = Sculpt().ball((0, .11, 0), (.120, .145, .140), M, "metal", k=0).ball((0, .09, .005), (.103, .128, .122), sub=True).box((0, -.08, 0), (.2, .10, .2), sub=True, r=.0).cyl((0, .035, 0), .128, .014, M, "metal", hollow=.018).box((0, .075, -.135), (.013, .055, .010), M, "metal", r=.004).limb((0, .25, -.06), (0, .25, .08), .012, .012, M, "metal", k=.02)
for g in (-1, 1): s.limb((g * .115, .12, 0), (g * .20, .24, 0), .024, .004, (.80, .74, .60), "os", k=0)
P["casque"] = (s, dict(tris=700, px=256, res=140))
s = Sculpt().box((0, .03, 0), (.055, .028, .12), M, "metal", r=.010, taper=-.12); P["lingot"] = (s, dict(tris=90, px=128, res=70))
s = Sculpt().box((0, .018, 0), (.028, .016, .20), M, "metal", r=.008, taper=-.1); P["ebauche"] = (s, dict(tris=80, px=128, res=90))

# --- mobilier
s = Sculpt().cyl((0, .22, 0), .26, .22, BD, "bois", r=.02, taper=.04).ring((0, .10, 0), .262, .014, FER).ring((0, .36, 0), .272, .014, FER)
s.box((0, .475, 0), (.115, .035, .17), FER, "fer", r=.012, taper=-.15).box((0, .555, 0), (.065, .055, .10), FER, "fer", k=.03, r=.012).box((0, .655, .0), (.105, .055, .24), (.44, .45, .48), "fer", k=.03, r=.010).limb((0, .672, -.22), (0, .690, -.42), .066, .014, (.44, .45, .48), "fer", k=.03)
P["enclume"] = (s, dict(tris=900, px=512, res=150))
# Fourneau : 1.5 m de large, gueule vers +Z.
s = Sculpt().box((0, .45, 0), (.80, .45, .62), BR, "pierre", r=.04).box((0, 1.25, -.10), (.62, .50, .50), BR, "pierre", r=.05, taper=-.22, k=.05).box((0, 2.30, -.18), (.30, .75, .28), BR, "pierre", r=.03, k=.05)
s.box((0, .98, .30), (.40, .26, .52), sub=True, r=.12).box((0, .74, .32), (.44, .035, .34), (.36, .36, .38), "pierre", r=.015)
rg = np.random.default_rng(2)
for i in range(26): s.ball((rg.uniform(-.34, .34), .79 + rg.uniform(0, .05), rg.uniform(-.08, .42)), rg.uniform(.045, .075), (1., .38 + rg.uniform(0, .2), .10) if i % 3 else (.12, .09, .08), "lueur" if i % 3 else "pierre", k=0)
for i in range(9): a = math.pi * i / 8; s.box((math.cos(a) * .46, 1.00 + math.sin(a) * .30, .53), (.055, .085, .10), (.56, .53, .50), "pierre", r=.015, R=rot("z", math.degrees(a) - 90))
P["fourneau"] = (s, dict(tris=2200, px=512, res=190, rough=.014, freq=7))
s = Sculpt().box((0, .56, 0), (.18, .022, .36), BOIS, "bois", r=.012).box((0, .78, .02), (.18, .022, .36), BOIS, "bois", r=.012, R=rot("x", 10))
for i in range(4): s.box((0, .60 + i * .045, .02), (.165 - .012 * (i % 2), .020, .33 - .012 * (i % 2)), CUIR, "cuir", r=.018, k=.01, R=rot("x", 2.5 * i))
s.limb((0, .66, -.34), (0, .66, -.62), .05, .025, FER, "fer", k=0).limb((0, .82, .34), (0, .88, .62), .022, .018, BD, "bois", k=0)
for x in (-.15, .15):
    for z in (-.28, .28): s.box((x, .27, z), (.028, .28, .028), BD, "bois", r=.008)
P["soufflet"] = (s, dict(tris=900, px=256, res=150))
s = Sculpt().cyl((0, .32, 0), .32, .32, BOIS, "bois", r=.015, taper=.08).cyl((0, .42, 0), .285, .30, sub=True, taper=.08)
for y in (.12, .50): s.ring((0, y, 0), .315 + y * .03, .014, FER)
s.cyl((0, .50, 0), .30, .012, (.12, .22, .26), "cristal")
P["baquet"] = (s, dict(tris=1300, px=256, res=120))
s = Sculpt().cyl((0, .38, 0), .27, .38, BOIS, "bois", r=.02).ball((0, .38, 0), (.315, .52, .315), BOIS, "bois", k=.03).box((0, .90, 0), (.5, .14, .5), sub=True, r=0).box((0, -.14, 0), (.5, .14, .5), sub=True, r=0)
for y in (.12, .27, .50, .65): s.ring((0, y, 0), .315 * math.sqrt(1 - ((y - .38) / .52) ** 2) + .002, .013, FER)
P["tonneau"] = (s, dict(tris=560, px=256, res=110))
s = Sculpt().box((0, .25, 0), (.27, .25, .27), BOIS, "bois", r=.01).box((0, .25, 0), (.215, .215, .30), sub=True, r=.0).box((0, .25, 0), (.22, .22, .25), BD, "bois", r=.01).limb((-.2, .06, .252), (.2, .44, .252), .028, .028, BOIS, "bois", k=0)
P["caisse"] = (s, dict(tris=260, px=256))
s = Sculpt().box((0, .22, 0), (.42, .22, .27), BOIS, "bois", r=.015).cyl((0, .44, 0), .27, .42, BOIS, "bois", r=.015, R=rot("z", 90))
for x in (-.30, 0, .30): s.box((x, .22, 0), (.035, .228, .278), FER, "fer", r=.006).ring((x, .44, 0), .272, .010, FER, R=rot("z", 90))
s.box((0, .42, .29), (.06, .07, .02), (.80, .62, .28), "metal", r=.008)
P["coffre"] = (s, dict(tris=700, px=256, res=130))
# Présentoir de vitrine : hauteur 0.80, coussin
s = Sculpt().box((0, .74, 0), (.30, .035, .30), BOIS, "bois", r=.012).box((0, .38, 0), (.075, .34, .075), BD, "bois", r=.012).box((0, .04, 0), (.22, .04, .22), BD, "bois", r=.012).box((0, .79, 0), (.24, .030, .24), (.50, .14, .14), "tissu", r=.026)
P["presentoir"] = (s, dict(tris=300, px=256))
s = Sculpt().box((0, .86, 0), (1.10, .045, .32), BOIS, "bois", r=.015).box((0, .42, .02), (1.02, .42, .24), BD, "bois", r=.012)
for i in range(8): s.box((-.91 + i * .26, .42, .265), (.115, .38, .016), BOIS, "bois", r=.01)
P["comptoir"] = (s, dict(tris=560, px=512, res=170))
s = Sculpt().box((0, .74, 0), (.80, .04, .36), BOIS, "bois", r=.012)
for x in (-.70, .70):
    for z in (-.28, .28): s.box((x, .35, z), (.045, .36, .045), BD, "bois", r=.01)
s.box((0, .18, 0), (.70, .02, .30), BD, "bois", r=.01)
P["etabli"] = (s, dict(tris=420, px=256, res=130))
s = Sculpt().box((0, 0, 0), (.42, .26, .025), BOIS, "bois", r=.012)
s.box((0, -.04, .035), (.10, .022, .02), (.80, .62, .28), "metal", r=.006).box((0, .0, .035), (.045, .03, .02), (.80, .62, .28), "metal", r=.006).box((.0, .045, .035), (.12, .025, .02), (.80, .62, .28), "metal", r=.006).limb((.1, .05, .035), (.17, .058, .035), .02, .006, (.80, .62, .28), "metal", k=.01)
for x in (-.3, .3): s.limb((x, .24, 0), (x, .42, 0), .012, .012, FER, "fer", k=0)
P["enseigne"] = (s, dict(tris=380, px=256, res=130))

# --- clients : corps en cloche + têtes interchangeables, volontairement cartoons
def corps(robe, ceinture, mat="tissu"):
    s = Sculpt().limb((0, .06, 0), (0, .78, 0), .27, .15, robe, mat, k=0).ball((0, .92, 0), (.21, .19, .15), robe, mat, k=.08).box((0, -.12, 0), (.5, .14, .5), sub=True, r=0).cyl((0, .66, 0), .185, .025, ceinture, "cuir", r=.01).ball((0, .66, -.18), (.03, .028, .02), (.85, .65, .3), "metal", k=0)
    for g in (-1, 1): s.path([(g * .19, .98, 0), (g * .28, .78, -.02), (g * .20, .62, -.14)], [.075, .070, .065], robe, mat, k=.02).ball((g * .17, .60, -.17), .050, PEAU, k=.01); s.ball((g * .10, .03, -.16), (.08, .05, .13), (.24, .16, .10), "cuir", k=0)
    return s
P["client_a"] = (corps((.55, .22, .18), (.25, .16, .10)), dict(tris=620, px=256, rough=.010, freq=7)); P["client_b"] = (corps((.24, .30, .48), (.45, .33, .18)), dict(tris=620, px=256, rough=.010, freq=7, seed=4)); P["client_c"] = (corps((.36, .40, .24), (.22, .14, .09)), dict(tris=620, px=256, rough=.010, freq=7, seed=7))


def tete(peau, nez=1.0, yeux=.030):
    s = Sculpt().ball((0, .17, 0), (.145, .165, .145), peau).ball((0, .08, -.03), (.115, .09, .11), peau, k=.05).ball((0, .14, -.155), (.030 * nez, .036 * nez, .045 * nez), peau, k=.012)
    for g in (-1, 1): s.ball((g * .055, .20, -.122), yeux, (.97, .96, .92), "lisse", k=0).ball((g * .052, .198, -.124 - yeux * .72), yeux * .46, (.10, .07, .05), "lisse", k=0)
    s.ball((0, .065, -.128), (.045, .010, .014), (.45, .18, .16), k=.003); return s
s = tete(PEAU, 1.6); RX = (.66, .32, .13)
s.ball((0, .0, -.085), (.13, .16, .085), RX, "poil", k=.03).ball((0, -.13, -.09), (.075, .12, .055), RX, "poil", k=.05).ball((0, .30, .02), (.150, .07, .150), RX, "poil", k=.02)
for g in (-1, 1): s.ball((g * .055, .245, -.130), (.045, .014, .018), RX, "poil", k=0).ball((g * .045, .095, -.150), (.05, .02, .025), RX, "poil", k=.01)
P["tete_nain"] = (s, dict(tris=900, px=256, res=130))
s = tete((.92, .78, .66), .8); BL = (.86, .74, .42)
s.ball((0, .24, .035), (.160, .150, .150), BL, "poil", k=.01).ball((0, .02, .10), (.13, .24, .07), BL, "poil", k=.05)
for g in (-1, 1): s.limb((g * .13, .16, .0), (g * .29, .23, .05), .034, .006, (.92, .78, .66), k=.02)
P["tete_elfe"] = (s, dict(tris=900, px=256, res=130))
s = tete((.45, .56, .32), 1.2, .025)
for g in (-1, 1): s.limb((g * .058, .055, -.115), (g * .070, .125, -.150), .015, .004, (.92, .86, .66), "os", k=0).limb((g * .13, .17, .0), (g * .21, .19, .03), .035, .012, (.45, .56, .32), k=.02).ball((g * .055, .240, -.118), (.050, .018, .03), (.38, .48, .27), k=.01)
s.limb((0, .32, .0), (0, .42, .06), .05, .02, (.12, .09, .08), "poil", k=.01)
P["tete_orc"] = (s, dict(tris=900, px=256, res=130))
s = tete(PEAU, 1.3); MG = (.36, .24, .50)
s.cyl((0, .285, 0), .27, .012, MG, "tissu", r=.01).path([(0, .28, 0), (.02, .46, .02), (.10, .60, .06)], [.150, .085, .02], MG, "tissu", k=.02).ring((0, .30, 0), .148, .014, (.85, .65, .30), "metal").ball((0, -.03, -.09), (.10, .19, .06), (.88, .88, .86), "poil", k=.03)
for g in (-1, 1): s.ring((g * .055, .20, -.150), .038, .006, (.85, .65, .30), "metal", R=rot("x", 90))
P["tete_mage"] = (s, dict(tris=1000, px=256, res=140))

if __name__ == "__main__": build_kit("forge", P, 2048)
