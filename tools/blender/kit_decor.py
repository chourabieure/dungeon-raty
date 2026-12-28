"""Kits « decor » (mine et roche, partout) et « profondeurs » (propre à une strate) : ce que les mineurs, les champignons, les morts et la roche ont laissé dans la grotte.

Repère : origine au sol, avant vers -Z. Exceptions, pendues par l'origine : lanterne_susp, banniere.
Pièces de paroi (polypores, racines, toile, cristal_mur...) : +Y = vers l'air, comme le filon et la stalactite.
Usage : python3 tools/blender/kit_decor.py [decor] [profondeurs]
"""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
import math, numpy as np
from sculpt import Sculpt, build_kit, rot
from kit_grotte import champi, os_
G = (.62, .57, .52); GD = (.50, .45, .44); BOIS = (.62, .45, .30); BD = (.49, .34, .25); BC = (.72, .56, .38); CORDE = (.78, .66, .46); OS = (.91, .85, .71)
FER = (.47, .44, .46); ROUILLE = (.60, .37, .24); SAC = (.74, .63, .46); ROUGE = (.66, .27, .22); OR = (.84, .66, .32); CIRE = (.94, .88, .70); FEU = (1., .74, .34); NOIR = (.27, .22, .26)
P = {}
C = lambda d: math.cos(math.radians(d)); Sn = lambda d: math.sin(math.radians(d))


def planche(s, c, half, col=BOIS, R=None): return s.box(c, half, col, "bois", r=.008, R=R)


def bougie(s, x, y, z, h, r=.022):
    s.limb((x, y, z), (x, y + h, z), r, r * .92, CIRE, "peau", k=0).ball((x, y + .004, z), (r * 1.9, .012, r * 1.7), CIRE, "peau", k=.008).ball((x + r * .8, y + h * .6, z), (r * .35, h * .25, r * .35), CIRE, "peau", k=.006)
    return s.limb((x, y + h, z), (x + .002, y + h + .034, z), .010, .002, FEU, "lueur", k=0)


# ------------------------------------------------------------ la mine
s = Sculpt().box((0, .56, 0), (.36, .24, .50), BOIS, "bois", r=.015, taper=.14).box((0, .66, 0), (.33, .26, .47), sub=True, r=.01, taper=.14)
for y in (.40, .56, .72): s.box((0, y, 0), (.372 + (y - .56) * .22, .012, .515 + (y - .56) * .30), BD, "bois", r=.004)
s.box((0, .60, 0), (.325, .20, .465), sub=True, r=.01, taper=.14)
for x in (-1, 1):
    for z in (-1, 1):
        s.box((x * .355, .56, z * .49), (.035, .255, .035), FER, "fer", r=.008, R=rot("z", -x * 11) @ rot("x", z * 11))
        s.cyl((x * .30, .165, z * .27), .125, .022, FER, "fer", r=.008, R=rot("z", 90)).cyl((x * .275, .165, z * .27), .145, .008, FER, "fer", r=.004, R=rot("z", 90)).ball((x * .33, .165, z * .27), .034, ROUILLE, "fer", k=0)
    s.box((x * .22, .29, 0), (.035, .035, .54), BD, "bois", r=.01)
s.ring((0, .32, -.585), .045, .012, FER, "fer", R=rot("z", 90))
P["wagonnet"] = (s, dict(tris=1500, px=512, res=170))
s = Sculpt()
for z in (-.33, 0, .33): s.box((.02 * (z > 0), .03, z), (.44, .035, .075), BD if z else BOIS, "bois", r=.014, R=rot("y", 4 * z * 3))
for x in (-.30, .30): s.box((x, .085, 0), (.022, .026, .505), FER, "fer", r=.006).box((x, .066, 0), (.040, .008, .505), ROUILLE, "fer", r=.003)
P["rail"] = (s, dict(tris=340, px=256, res=150))
s = Sculpt().box((0, .03, -.30), (.44, .035, .075), BOIS, "bois", r=.014, R=rot("y", -9)).box((-.12, .03, .12), (.30, .035, .07), BD, "bois", r=.014, R=rot("y", 24))
s.box((-.30, .085, -.06), (.022, .026, .42), FER, "fer", r=.006).path([(.30, .085, -.5), (.30, .09, -.1), (.36, .20, .20), (.47, .40, .36)], [.027, .027, .026, .022], FER, "fer", k=.01)
P["rail_casse"] = (s, dict(tris=340, px=256, res=140))
s = Sculpt()
for i in range(8): s.box((C(i * 45) * .085, -.36, Sn(i * 45) * .085), (.007, .115, .007), FER, "fer", r=.003, R=rot("y", -i * 45))
s.cyl((0, -.485, 0), .105, .014, FER, "fer", r=.006).cyl((0, -.245, 0), .108, .012, FER, "fer", r=.005).cyl((0, -.20, 0), .075, .04, FER, "fer", r=.006, taper=-.55).ball((0, -.37, 0), (.052, .078, .052), FEU, "lueur", k=0)
s.ring((0, -.135, 0), .026, .007, FER, "fer", R=rot("x", 90)).limb((0, -.115, 0), (0, .02, 0), .008, .008, ROUILLE, "fer", k=0)
P["lanterne_susp"] = (s, dict(tris=620, px=256, res=130))
s = Sculpt().limb((0, -.10, 0), (.02, 1.36, 0), .050, .040, BD, "bois", k=0)
s.box((.10, 1.16, -.055), (.30, .085, .018), BC, "bois", r=.008, R=rot("z", 5)).box((.42, 1.188, -.055), (.062, .062, .018), BC, "bois", r=.008, R=rot("z", 50)).box((-.07, .90, -.050), (.25, .072, .018), BOIS, "bois", r=.008, R=rot("z", -7)).box((-.335, .933, -.050), (.052, .052, .018), BOIS, "bois", r=.008, R=rot("z", 38))
for x, y, a in ((-.06, 1.155, 60), (.05, 1.16, -50), (.17, 1.17, 80)): s.box((x, y, -.076), (.045, .009, .006), NOIR, "bois", r=.002, R=rot("z", a))
for i in range(5): a = i * 72; s.ball((C(a) * .10, .02, Sn(a) * .10), (.07, .055, .065), G if i % 2 else GD, "pierre", k=.01)
P["panneau"] = (s, dict(tris=520, px=256, res=160))
s = Sculpt().limb((-.40, 0, 0), (.40, 0, 0), .020, .020, BD, "bois", k=0)
for x in (-1, 1): s.ball((x * .42, 0, 0), .034, OR, "metal", k=0)
s.box((0, -.42, -.012), (.31, .42, .012), ROUGE, "tissu", r=.008).box((0, -.42, -.014), (.27, .39, .012), (.74, .33, .25), "tissu", r=.006)
for x in (-.155, .155): s.box((x, -.86, -.012), (.11, .11, .012), ROUGE, "tissu", r=.008, R=rot("z", 45))
s.box((0, -.40, -.030), (.022, .16, .010), OR, "tissu", r=.004, R=rot("z", 38)).box((.075, -.29, -.030), (.075, .040, .010), OR, "tissu", r=.004, R=rot("z", 38)).box((0, -.40, -.032), (.020, .16, .010), CIRE, "tissu", r=.004, R=rot("z", -38)).box((-.095, -.27, -.032), (.055, .055, .010), CIRE, "tissu", r=.004, R=rot("z", 7))
P["banniere"] = (s, dict(tris=420, px=512, res=170))
s = Sculpt()
def sac(s, x, z, h, r, a, col=SAC):
    s.ball((x, h * .40, z), (r, h * .44, r * .82), col, "tissu", k=0).ball((x, h * .86, z), (r * .34, h * .12, r * .30), col, "tissu", k=.05).ring((x, h * .80, z), r * .30, .012, CORDE, "tissu")
    return s.ball((x + C(a) * r * .3, h * .97, z + Sn(a) * r * .3), (r * .30, h * .07, r * .26), col, "tissu", k=.03)
sac(s, 0, .06, .52, .23, 40); sac(s, .33, -.04, .42, .19, 160, (.66, .55, .42)); s.limb((-.42, .13, -.06), (-.14, .14, -.22), .135, .115, SAC, "tissu", k=0).ball((-.09, .13, -.25), (.05, .05, .05), SAC, "tissu", k=.03)
P["sacs"] = (s, dict(tris=620, px=256, res=130, rough=.008, freq=8))
s = Sculpt()
for x in (-1, 1):
    for y in (.09, .25, .41): planche(s, (x * .27, y, 0), (.016, .072, .27), BOIS if y != .25 else BC, R=rot("x", 2 * x))
    for z in (-1, 1): s.box((x * .245, .25, z * .245), (.030, .25, .030), BD, "bois", r=.008)
for y in (.09, .25, .41): planche(s, (0, y, .27), (.26, .072, .016), BC if y == .09 else BOIS)
planche(s, (0, .02, 0), (.26, .016, .26), BD); planche(s, (-.05, .09, -.27), (.21, .072, .016), BOIS, R=rot("z", 3)); planche(s, (.16, .10, -.46), (.24, .014, .065), BC, R=rot("y", 28) @ rot("x", 10)); planche(s, (-.30, .03, -.50), (.20, .014, .06), BOIS, R=rot("y", -40))
for i in range(7): a = i * 51; s.ball((C(a) * .13, .10 + .04 * (i % 3), Sn(a) * .12), (.075, .06, .07), ROUILLE if i % 3 else OR, "pierre", k=0)
P["caisse_eventree"] = (s, dict(tris=760, px=512, res=150))
s = Sculpt().limb((-.42, .035, .30), (.36, .055, -.12), .018, .018, BOIS, "bois", k=0).path([(.20, .045, -.38), (.34, .075, -.16), (.42, .050, .12)], [.012, .034, .012], FER, "fer", k=.01)
s.limb((-.30, .040, -.34), (.30, .040, .26), .017, .017, BC, "bois", k=0).box((-.40, .045, -.44), (.095, .012, .125), FER, "fer", r=.010, R=rot("y", 45)).limb((.27, .04, .29), (.35, .04, .21), .016, .016, BC, "bois", k=.01)
s.box((-.36, .055, .02), (.055, .050, .035), FER, "fer", r=.008, R=rot("y", 20)).limb((-.34, .045, .03), (-.12, .025, .13), .014, .014, BOIS, "bois", k=0)
P["outils"] = (s, dict(tris=560, px=256, res=170))
s = Sculpt().cyl((-.10, .016, .02), .105, .012, (.86, .80, .66), "lisse", r=.006, taper=.12).ball((-.10, .035, .02), (.055, .022, .035), (.70, .46, .28), "peau", k=0)
s.cyl((.13, .050, -.05), .046, .050, BOIS, "bois", r=.008).cyl((.13, .075, -.05), .036, .040, sub=True).ring((.183, .052, -.05), .025, .007, BOIS, "bois", R=rot("x", 90)).cyl((.13, .062, -.05), .036, .004, (.80, .56, .24), "lisse")
s.cyl((.06, .035, .15), .060, .034, (.70, .42, .30), "lisse", r=.008, taper=.25).cyl((.06, .055, .15), .048, .030, sub=True, taper=.2).limb((.05, .05, .16), (.13, .11, .19), .007, .010, BC, "bois", k=0).ball((-.06, .02, -.13), (.05, .022, .035), (.86, .66, .36), "peau", k=0)
P["vaisselle"] = (s, dict(tris=620, px=256, res=130))
s = Sculpt().cyl((0, .27, 0), .235, .36, BOIS, "bois", r=.02, R=rot("x", 90)).ball((0, .27, 0), (.275, .275, .50), BOIS, "bois", k=.03).box((0, .27, .49), (.5, .5, .13), sub=True, r=0).box((0, .27, -.49), (.5, .5, .13), sub=True, r=0).cyl((0, .27, -.40), .215, .09, sub=True, R=rot("x", 90))
for z in (-.27, -.10, .12, .27): s.ring((0, .27, z), .275 * math.sqrt(1 - (z / .50) ** 2) + .003, .012, ROUILLE, "fer", R=rot("x", 90))
for x in (-.27, .27): s.box((x, .035, .05), (.07, .035, .05), BD, "bois", r=.01, R=rot("z", -x * 90))
P["tonneau_couche"] = (s, dict(tris=620, px=256, res=120))
s = Sculpt(); rg = np.random.default_rng(3)
for i in range(7):
    l = i // 3; planche(s, (-.17 + .17 * (i % 3) + .06 * l + rg.uniform(-.02, .02), .024 + .046 * l, rg.uniform(-.05, .05)), (.075, .020, .62 - .05 * (i % 2)), (BOIS, BC, BD)[(i * 2) % 3], R=rot("y", rg.uniform(-5, 5)))
P["planches"] = (s, dict(tris=340, px=256, res=150))
s = Sculpt()
for i in range(4): s.ring((.008 * (i % 2), .026 + i * .042, .008 * (i % 3)), .185 - .010 * (i % 2), .027, CORDE if i % 2 else (.70, .58, .40), "tissu")
s.path([(.18, .15, 0), (.27, .05, .10), (.33, .02, .26), (.24, .02, .36)], [.025, .024, .023, .021], CORDE, "tissu", k=.01)
P["corde_lovee"] = (s, dict(tris=520, px=256, res=120))
s = Sculpt().cyl((0, .15, 0), .125, .15, BOIS, "bois", r=.01, taper=.18).cyl((0, .19, 0), .108, .14, sub=True, taper=.18)
for y in (.07, .23): s.ring((0, y, 0), .125 * (1 + .18 * (y - .15) / .15) + .003, .008, FER, "fer")
s.path([(-.145, .28, 0), (-.13, .38, -.05), (0, .43, -.09), (.13, .38, -.05), (.145, .28, 0)], [.007] * 5, FER, "fer", k=.004).cyl((0, .21, 0), .112, .006, (.30, .42, .44), "lisse")
P["seau"] = (s, dict(tris=520, px=256, res=110))
s = Sculpt().box((0, .34, .02), (.24, .14, .32), BOIS, "bois", r=.012, taper=.22).box((0, .42, .02), (.21, .17, .29), sub=True, r=.01, taper=.22)
s.cyl((0, .15, -.46), .150, .028, BD, "bois", r=.01, R=rot("z", 90)).ring((0, .15, -.46), .148, .016, ROUILLE, "fer", R=rot("z", 90)).ball((0, .15, -.46), (.055, .03, .03), FER, "fer", k=0)
for x in (-1, 1): s.limb((x * .06, .15, -.48), (x * .22, .27, .10), .020, .024, BD, "bois", k=0).limb((x * .22, .27, .10), (x * .26, .40, .78), .024, .018, BD, "bois", k=0).limb((x * .21, .28, .22), (x * .24, .0, .30), .020, .018, BD, "bois", k=0)
for i in range(9): a = i * 40; q = .14 * (i % 3) / 2; s.ball((C(a) * q, .42 + .05 * (2 - i % 3), Sn(a) * q * 1.5 + .02), (.085, .07, .08), G if i % 2 else GD, "pierre", k=0)
P["brouette"] = (s, dict(tris=980, px=512, res=160))
s = Sculpt()
for x in (-.19, .19): s.limb((x, -.05, 0), (x, 2.05, .0), .028, .024, BOIS, "bois", k=0)
for i in range(7): s.limb((-.21, .20 + i * .28, 0), (.21, .20 + i * .28 + (.03 if i == 4 else 0), 0), .019, .019, BD, "bois", k=0)
P["echelle"] = (s, dict(tris=420, px=256, res=210))
s = Sculpt()
for i in range(3): planche(s, (0, .62, -.19 + i * .19), (.50 + .02 * (i == 1), .024, .090), (BOIS, BC, BOIS)[i])
for x in (-.36, .36):
    for z in (-1, 1): s.limb((x, .60, z * .10), (x * 1.08, 0, z * .23), .030, .026, BD, "bois", k=0)
    s.box((x, .57, 0), (.03, .03, .24), BD, "bois", r=.008)
s.limb((-.36, .25, 0), (.36, .25, 0), .022, .022, BD, "bois", k=0); [s.limb((x, .25, -.17), (x, .25, .17), .020, .020, BD, "bois", k=0) for x in (-.38, .38)]
P["table"] = (s, dict(tris=560, px=256, res=140))
s = Sculpt().cyl((0, .33, 0), .155, .024, BC, "bois", r=.01)
for a in (30, 150, 270): s.limb((C(a) * .09, .32, Sn(a) * .09), (C(a) * .15, 0, Sn(a) * .15), .022, .018, BD, "bois", k=0)
P["tabouret"] = (s, dict(tris=260, px=128, res=110))
s = Sculpt(); bougie(s, 0, 0, 0, .15, .028); bougie(s, .085, 0, .035, .09, .024); bougie(s, -.06, 0, .07, .06, .026); bougie(s, .02, 0, -.09, .045, .024)
P["bougies"] = (s, dict(tris=520, px=256, res=130))
s = Sculpt(); rg = np.random.default_rng(8)
for i in range(26):
    q = math.sqrt(i / 26); a = i * 137.5; r = rg.uniform(.07, .12); s.ball((C(a) * q * .40, .30 * (1 - q) + .03, Sn(a) * q * .36), (r, r * .8, r * .9), (G, GD, ROUILLE, G)[i % 4], "pierre", k=0)
P["tas_minerai"] = (s, dict(tris=620, px=256, res=120, rough=.012, facet=.95, seed=4))
s = Sculpt().box((-.62, .50, 0), (.10, .52, .10), BOIS, "bois", r=.02, R=rot("z", 9)).box((.18, .30, .06), (.72, .10, .10), BD, "bois", r=.02, R=rot("z", -21) @ rot("y", 10))
for y, a in ((1.03, 15), (1.05, -20), (1.0, 40)): s.box((-.70 + a * .0016, y, .01 * (a % 7)), (.03, .10, .035), BC, "bois", r=.006, R=rot("z", a))
for i in range(6): s.ball((-.2 + i * .16, .07, .24 - .10 * (i % 3)), (.13, .10, .12), G if i % 2 else GD, "pierre", k=0)
P["etai_casse"] = (s, dict(tris=620, px=256, res=150, rough=.006))

# ------------------------------------------------------------ la roche
s = Sculpt().ball((0, .30, 0), (.52, .46, .44), G, "pierre").ball((.30, .18, .16), (.34, .30, .30), GD, "pierre", k=.08).ball((-.32, .12, .14), (.24, .20, .22), G, "pierre", k=.06)
P["rocher"] = (s, dict(tris=420, px=512, res=110, facet=.72, rough=.03, freq=4, seed=21))
s = Sculpt(); rg = np.random.default_rng(12)
for i in range(20):
    q = math.sqrt((i + .3) / 20); a = i * 137.5; r = (.30 - .20 * q) * rg.uniform(.8, 1.2); s.ball((C(a) * q * .82, r * .5 + .22 * (1 - q), Sn(a) * q * .52), (r * 1.15, r * .85, r), (G, GD, (.57, .52, .47))[i % 3], "pierre", k=0)
P["eboulis"] = (s, dict(tris=900, px=512, res=150, rough=.02, freq=6, facet=.97, seed=5))
s = Sculpt()
for x, z, h, r in ((0, 0, 1.55, .30), (.34, .12, .85, .19), (-.26, .20, .62, .16), (.10, -.30, .42, .13), (-.32, -.14, .34, .10)):
    s.limb((x, -.12, z), (x * .92, h, z * .92), r, r * .16, G if x >= 0 else GD, "pierre", k=.09)
    for k in range(3): y = h * (.22 + .24 * k); s.ring((x, y, z), r * (1 - .72 * y / h) * .92, .030, GD, "pierre", k=.03)
P["stalagmite_geante"] = (s, dict(tris=780, px=512, res=150, rough=.025, freq=7, seed=9))
s = Sculpt(); rg = np.random.default_rng(6)
for i in range(7):
    a = i * 52; x, z = C(a) * .16 * (i % 3) / 2 * 1.6, Sn(a) * .14 * (i % 3) / 2 * 1.6; L = .45 + .16 * (i % 4); pts = [(x, -.06, z)]; r = [.030 + .012 * (i % 2)]
    for k in range(1, 5): t = k / 4; pts.append((x + rg.uniform(-.07, .07) * t * 1.6, L * t, z + rg.uniform(-.07, .07) * t * 1.6)); r.append(r[0] * (1 - t * .86))
    s.path(pts, r, BD if i % 2 else (.56, .41, .31), "bois", k=.012)
P["racines"] = (s, dict(tris=620, px=256, res=140, rough=.004))
s = Sculpt(); W = (.88, .86, .82)
for i in range(7): a = -8 + i * 17.7; s.limb((-.42, .02, -.42), (-.42 + C(a) * .95, .03 + .05 * math.sin(i), -.42 + Sn(a) * .95), .0065, .005, W, "lisse", k=0)
for r in (.22, .38, .54, .70, .84):
    for i in range(6): a, b = -8 + i * 17.7, -8 + (i + 1) * 17.7; m = (a + b) / 2; s.path([(-.42 + C(a) * r, .025, -.42 + Sn(a) * r), (-.42 + C(m) * r * .93, .020, -.42 + Sn(m) * r * .93), (-.42 + C(b) * r, .025, -.42 + Sn(b) * r)], [.005] * 3, W, "lisse", k=0)
s.ball((.02, .04, .10), (.035, .030, .055), W, "tissu", k=0)
P["toile"] = (s, dict(tris=1100, px=256, res=210, ao=0))
s = Sculpt(); rg = np.random.default_rng(2)
for i in range(16): a = i * 137.5; q = math.sqrt(i / 16) * .24; r = rg.uniform(.05, .10); s.ball((C(a) * q, .0, Sn(a) * q), (r, r * .55 * (1.3 - q * 3), r), ((.50, .55, .30), (.58, .61, .34), (.43, .49, .29))[i % 3], "poil", k=.02)
P["mousse"] = (s, dict(tris=300, px=256, res=110, rough=.010, freq=16))
s = Sculpt(); rg = np.random.default_rng(14)
for i in range(46): a = rg.uniform(0, 360); q = rg.uniform(.16, .30); y = rg.uniform(.02, .10); b = a + rg.uniform(50, 110); s.limb((C(a) * q, y, Sn(a) * q), (C(b) * q, y + rg.uniform(-.03, .05), Sn(b) * q), .010, .007, (CORDE, BC, BOIS)[i % 3], "bois", k=0)
s.cyl((0, .02, 0), .24, .022, BD, "tissu", r=.01); os_(s, (-.10, .06, .02), (.09, .06, -.05), .012); s.ball((.03, .06, .09), (.035, .045, .035), (.93, .90, .80), "lisse", k=0).ball((-.05, .055, .10), (.032, .040, .032), (.90, .86, .76), "lisse", k=0)
P["nid"] = (s, dict(tris=900, px=256, res=130))

DECOR = P; P = {}  # second atlas : ce qui n'existe que dans une strate
# ------------------------------------------------------------ la champignonnière
s = Sculpt()
for i, (x, z, r, y) in enumerate(((0, -.10, .22, .0), (.16, .10, .16, .0), (-.17, .08, .15, .0), (.02, .20, .11, .0), (-.02, -.33, .12, .0))):
    s.ball((x, y, z), (r, r * .72, r * .30), (.84, .58, .34), "peau", k=0).ball((x, y, z + r * .10), (r * 1.03, r * .76, r * .13), (.95, .84, .62), "peau", k=.004).ball((x, y, z - r * .12), (r * .62, r * .48, r * .24), (.70, .42, .28), "peau", k=.01)
P["polypores"] = (s, dict(tris=560, px=256, res=130))
s = Sculpt(); champi(s, 0, 0, 1.45, .62, (.78, .38, .30), .06)
s.limb((0, -.05, 0), (.02, .40, 0), .17, .09, (.90, .83, .70), "peau", k=.05).cyl((.045, 1.02, 0), .15, .014, (.95, .89, .76), "peau", r=.01, taper=-.3)
champi(s, .42, .16, .50, .24, (.86, .50, .34), .04); champi(s, -.34, .22, .30, .17, (.82, .44, .32), -.03)
P["champi_geant"] = (s, dict(tris=1300, px=512, res=170))
s = Sculpt()
for x, z, r in ((0, 0, .15), (.19, .07, .10), (-.13, .13, .08), (.05, -.18, .07)): s.ball((x, r * .82, z), (r, r * .95, r), (.90, .85, .70), "peau", k=0).ball((x, r * 1.72, z), (r * .28, r * .14, r * .28), (.62, .46, .32), "peau", k=.01); [s.ball((x + C(a) * r * .72, r * 1.35, z + Sn(a) * r * .72), r * .10, (.74, .60, .42), "peau", k=0) for a in range(0, 360, 60)]
P["vesses"] = (s, dict(tris=520, px=256, res=120))
s = Sculpt(); rg = np.random.default_rng(4)
for i in range(9):
    a = i * 137.5; q = .05 + .16 * math.sqrt(i / 9); L = rg.uniform(.35, .95); x, z = C(a) * q, Sn(a) * q; s.path([(x, -.05, z), (x * 1.15, L * .5, z * 1.15), (x * 1.05, L, z * 1.05)], [.010, .007, .006], (.60, .62, .36), "peau", k=0)
    for t in (.45, .72, 1.): s.ball((x * 1.1, L * t, z * 1.1), (.018 + .008 * t, .026 + .010 * t, .018 + .008 * t), (.98, .93, .55), "lueur", k=.004)
P["lianes"] = (s, dict(tris=900, px=256, res=190))

# ------------------------------------------------------------ l'ossuaire
s = Sculpt(); s.path([(0, .12, -.42), (0, .30, -.15), (0, .33, .15), (0, .16, .46)], [.035, .040, .040, .026], OS, "os", k=.01)
for i in range(6):
    z = -.30 + i * .125; w = .27 - .03 * abs(i - 2); h = .31 - .05 * abs(i - 2.5) * .8
    for g in (-1, 1): s.path([(0, h, z), (g * w * .75, h * .98, z + .02), (g * w, h * .45, z + .03), (g * w * .72, -.02, z + .02)], [.018, .019, .017, .012], OS, "os", k=.008)
P["cage"] = (s, dict(tris=1300, px=512, res=150))
s = Sculpt()
# Une soustraction creuserait aussi les voisins : orbites peintes en noir plutôt que creusées.
for x, y, z, k, a in ((-.24, 0, .02, 1.1, 10), (.02, 0, -.06, 1.15, -8), (.27, 0, .03, 1.05, -25), (-.12, .19, .05, 1.05, 20), (.14, .19, .04, 1.1, -15), (.01, .37, .06, 1.0, 5)):
    R = rot("y", a); q = lambda v: tuple(np.array((x, y, z)) + R @ (np.array(v, float) * k))
    s.ball(q((0, .12, .01)), (.105 * k, .10 * k, .12 * k), OS, "os", k=0).ball(q((0, .055, -.06)), (.066 * k, .055 * k, .06 * k), OS, "os", k=.02)
    for g in (-1, 1): s.ball(q((g * .042, .105, -.098)), (.028 * k, .030 * k, .022 * k), (.22, .15, .15), "os", k=0)
    s.ball(q((0, .068, -.118)), (.012 * k, .018 * k, .012 * k), (.22, .15, .15), "os", k=0)
P["pile_cranes"] = (s, dict(tris=1100, px=512, res=150))
s = Sculpt().box((0, .42, 0), (.26, .46, .075), G, "pierre", r=.03).cyl((0, .86, 0), .26, .075, G, "pierre", r=.02, R=rot("x", 90)).box((0, .05, 0), (.34, .09, .16), GD, "pierre", r=.03)
s.box((0, .74, -.080), (.018, .13, .012), GD, "pierre", r=.004).box((0, .78, -.080), (.085, .018, .012), GD, "pierre", r=.004)
for y in (.46, .39, .32): s.box((.01, y, -.080), (.14 - .03 * (y < .35), .009, .010), GD, "pierre", r=.003)
P["stele"] = (s, dict(tris=420, px=256, res=130, rough=.014, freq=7, seed=3))
s = Sculpt().ball((0, .20, 0), (.17, .20, .17), (.72, .46, .34), "lisse", k=0).cyl((0, .025, 0), .10, .025, (.62, .38, .29), "lisse", r=.01).cyl((0, .39, 0), .085, .04, (.72, .46, .34), "lisse", r=.01, k=.03, taper=.2).cyl((0, .45, 0), .10, .015, (.62, .38, .29), "lisse", r=.008).ball((0, .47, 0), (.075, .05, .075), OS, "peau", k=0)
s.ring((0, .24, 0), .168, .010, OS, "peau").ring((0, .16, 0), .166, .008, OS, "peau")
P["urne"] = (s, dict(tris=420, px=256, res=110))
s = Sculpt().box((0, .24, 0), (.36, .24, .86), G, "pierre", r=.03).box((.10, .53, .06), (.40, .055, .90), GD, "pierre", r=.03, R=rot("y", 7)).box((.10, .60, .06), (.26, .03, .72), G, "pierre", r=.025, R=rot("y", 7))
for z in (-.55, 0, .55): s.box((-.365, .24, z), (.012, .15, .19), GD, "pierre", r=.006)
P["sarcophage"] = (s, dict(tris=620, px=512, res=150, rough=.010, freq=6))
s = Sculpt().ball((-.16, .10, .04), (.15, .15, .17), ROUILLE, "fer", k=0).cyl((-.16, .035, .04), .20, .012, FER, "fer", r=.005).limb((-.42, .03, -.28), (.46, .05, .16), .017, .017, BOIS, "bois", k=0).ball((.46, .05, .16), (.10, .03, .05), FER, "fer", k=.01).box((.24, .05, -.16), (.17, .014, .17), ROUILLE, "fer", r=.05, R=rot("y", 20) @ rot("x", 8)).ball((.24, .07, -.16), (.05, .035, .05), FER, "fer", k=.005)
P["equipement"] = (s, dict(tris=620, px=256, res=140))

# ------------------------------------------------------------ le lac de cristal
def gerbe(s, liste, cols):
    for i, (x, z, dx, dz, h, r) in enumerate(liste): s.limb((x, -.08, z), (x + dx, h, z + dz), r, r * .62, cols[i % len(cols)], "cristal", k=0).limb((x + dx, h, z + dz), (x + dx * 1.18, h + r * 1.9, z + dz * 1.18), r * .62, .006, cols[i % len(cols)], "cristal", k=0)
    return s
CR = ((.45, .72, .95), (.58, .82, 1.), (.40, .58, .90), (.68, .74, .98))
s = gerbe(Sculpt(), ((0, 0, .06, .02, 1.25, .17), (.22, .06, .28, .06, .75, .12), (-.20, .08, -.24, .10, .82, .11), (.02, -.22, .02, -.20, .52, .10), (-.12, .26, -.08, .22, .40, .08), (.30, -.14, .22, -.16, .34, .07)), CR)
for i in range(6): a = i * 60; s.ball((C(a) * .36, .02, Sn(a) * .32), (.15, .10, .13), GD, "pierre", k=.02)
P["cristal_grand"] = (s, dict(tris=700, px=512, res=150, facet=.97, seed=2))
# Coque creuse en une seule primitive : sinon les cristaux, dans le volume de la roche, prendraient sa couleur.
s = Sculpt(); plein = Sculpt().ball((0, .26, 0), (.46, .38, .40)).p[0]; vide = Sculpt().ball((0, .38, -.26), (.34, .29, .30)).p[0]
s._add(lambda Q: np.maximum(plein[0](Q), -vide[0](Q)), plein[1], plein[2], GD, "pierre", 0, False)
for i in range(16): a = i * 137.5; q = math.sqrt(i / 16) * .25; x, y = C(a) * q, .33 + Sn(a) * q * .8; s.limb((x, y, .06 - q * .35), (x * .72, .35 + (y - .35) * .72, -.13 - q * .30 + .04 * (i % 3)), .048, .008, CR[i % 4], "cristal", k=0)
P["geode"] = (s, dict(ao=0, tris=900, px=512, res=140, rough=.014, freq=6))
s = Sculpt()
for i in range(8): a = i * 45; t = 35 + 12 * (i % 2); L = .20 + .05 * (i % 2); s.limb((0, .10, 0), (C(a) * L * C(t), .10 + L * Sn(t), Sn(a) * L * C(t)), .030, .006, CR[(i % 2) * 3], "cristal", k=0)
s.limb((0, -.03, 0), (0, .12, 0), .016, .022, (.56, .66, .72), "lisse", k=.01).ball((0, .15, 0), .040, (1., .95, .80), "lueur", k=0)
P["fleur_cristal"] = (s, dict(tris=380, px=256, res=120))

# ------------------------------------------------------------ la gueule de braise
s = Sculpt(); rg = np.random.default_rng(9)
for i, (x, z) in enumerate(((0, 0), (.27, 0), (-.27, 0), (.135, .234), (-.135, .234), (.135, -.234), (-.135, -.234), (.405, .234), (-.405, .234))):
    h = (1.15, .82, .95, .60, .48, .70, .36, .30, .24)[i] / 2
    # Prisme hexagonal : trois boîtes tournées de 60°.
    for k in range(3): s.box((x, h - .06, z), (.076, h + .06, .132), NOIR if i % 2 else (.36, .29, .33), "pierre", r=.006, R=rot("y", k * 60))
P["basalte"] = (s, dict(tris=620, px=512, res=150, rough=.004))
s = Sculpt().cyl((0, .13, 0), .40, .16, NOIR, "pierre", r=.03, taper=-.45).ball((0, .30, 0), (.15, .14, .15), sub=True).ball((0, .20, 0), (.16, .08, .16), (1., .52, .18), "lueur", k=0)
for i in range(5): a = i * 72 + 20; s.path([(C(a) * .20, .285, Sn(a) * .20), (C(a + 10) * .36, .16, Sn(a + 10) * .36), (C(a) * .53, .01, Sn(a) * .53)], [.032, .034, .026], (1., .45, .14), "lueur", k=0)
P["bouche"] = (s, dict(tris=560, px=256, res=120, rough=.018, freq=7))
s = Sculpt()
for a, L, h, r in ((20, .30, .60, .10), (100, .24, .42, .09), (190, .34, .50, .09), (275, .28, .34, .08), (330, .16, .80, .11)): s.limb((C(a) * .08, -.06, Sn(a) * .08), (C(a) * L, h, Sn(a) * L), r, .012, (.30, .22, .30), "lisse", k=0)
P["obsidienne"] = (s, dict(tris=420, px=256, res=120, facet=.88, seed=7))
s = Sculpt().ball((0, -.02, 0), (.50, .045, .36), (1., .50, .16), "lueur", k=0)
for i in range(15): a = i * 24; q = 1 + .08 * (i % 3); s.ball((C(a) * .48 * q, .0, Sn(a) * .35 * q), (.10, .06, .085), NOIR, "pierre", k=.015)
for x, z, r in ((.12, .05, .12), (-.17, -.08, .10), (-.05, .17, .07), (.25, -.13, .07)): s.ball((x, .015, z), (r, .022, r * .8), NOIR, "pierre", k=0)
P["mare_braise"] = (s, dict(tris=480, px=256, res=130, rough=.010, freq=9))

if __name__ == "__main__":
    for kit, pieces in (("decor", DECOR), ("profondeurs", P)):
        for _, o in pieces.values(): o.setdefault("seul", True)
        if len(sys.argv) < 2 or kit in sys.argv[1:]: build_kit(kit, pieces, 2048)
