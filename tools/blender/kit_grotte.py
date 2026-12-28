import sys, os; sys.path.insert(0, os.path.dirname(__file__))
import math, numpy as np
from sculpt import Sculpt, build_kit, rot
G = (.62, .57, .52); GD = (.50, .45, .44); BOIS = (.62, .45, .30); BD = (.49, .34, .25); CORDE = (.78, .66, .46); OS = (.91, .85, .71)
P = {}
rng = np.random.default_rng(5)

s = Sculpt().ball((0, .06, 0), (.17, .12, .14), G, "pierre"); P["caillou_a"] = (s, dict(facet=.62, rough=.012, tris=90, px=128, res=70, seed=3))
s = Sculpt().ball((0, .05, 0), (.12, .09, .11), GD, "pierre").ball((.15, .03, .05), (.07, .06, .07), G, "pierre", k=0).ball((-.08, .03, .14), .05, G, "pierre", k=0)
P["caillou_b"] = (s, dict(rough=.014, tris=140, px=128, res=70, seed=8))
s = Sculpt().limb((0, -.05, 0), (.03, .62, .02), .17, .02, G, "pierre").limb((.16, -.05, .08), (.17, .30, .09), .09, .015, GD, "pierre", k=.06).limb((-.12, -.05, .12), (-.13, .18, .13), .07, .012, G, "pierre", k=.06)
P["stalagmite"] = (s, dict(rough=.02, freq=9, tris=260, px=256, seed=2))
s = Sculpt().limb((0, -.08, 0), (.02, .62, 0), .15, .014, G, "pierre").limb((.15, -.08, -.05), (.15, .36, -.04), .08, .01, GD, "pierre", k=.07).limb((-.1, -.08, -.1), (-.11, .24, -.11), .06, .01, G, "pierre", k=.07)
P["stalactite"] = (s, dict(rough=.02, freq=9, tris=240, px=256, seed=6))


def champi(s, x, z, h, r, cap, lean=0.0):
    s.ball((x + lean, h + r * .10, z), (r, r * .62, r), cap, "peau", k=0)
    for i in range(6): a = i * 2.4; q = .30 + .52 * (i % 3) / 2; s.ball((x + lean + math.cos(a) * r * q, h + r * .10 + r * .60 * math.sqrt(1 - q * q), z + math.sin(a) * r * q), (r * .13, r * .06, r * .13), (.97, .92, .78), "peau", k=0); s.ball((x + lean, h - r * .34, z), (r * .93, r * .45, r * .93), sub=True)
    s.limb((x, -.03, z), (x + lean, h, z), .16 * r + .012, .12 * r + .008, (.93, .87, .73), "peau", k=.01)
    s.ball((x + lean, h + r * .02, z), (r * .86, r * .14, r * .86), (1., .88, .58), "lueur", k=.004)
    return s
s = Sculpt(); champi(s, 0, 0, .20, .11, (.80, .45, .30), .02); champi(s, .13, .05, .11, .07, (.86, .53, .33), .02); champi(s, -.08, .10, .08, .05, (.74, .40, .30))
P["champi_a"] = (s, dict(tris=420, px=256))
s = Sculpt(); champi(s, 0, 0, .42, .20, (.85, .66, .32), -.03); champi(s, .20, .06, .22, .11, (.90, .73, .40), .03)
P["champi_b"] = (s, dict(tris=420, px=256))
s = Sculpt()
for i in range(7):
    a = i / 7 * math.tau + .3; c, d = math.cos(a), math.sin(a); L = .24 + .07 * (i % 3)
    pts = [(0, 0, 0), (c * L * .4, L * .75, d * L * .4), (c * L * .8, L * .9, d * L * .8), (c * L * 1.15, L * .62, d * L * 1.15)]
    s.path(pts, [.012, .026, .022, .005], (.50, .58, .30), "peau", k=.01)
P["fougere"] = (s, dict(tris=380, px=128))


def os_(s, a, b, r, k=.01):
    a, b = np.array(a, float), np.array(b, float); d = (b - a) / np.linalg.norm(b - a); q = np.cross(d, (0, 1, .1)); q /= np.linalg.norm(q)
    s.limb(a, b, r, r, OS, "os", k)
    for e in (a, b):
        for g in (-1, 1): s.ball(e + q * g * r * .9, r * 1.35, OS, "os", k)
s = Sculpt(); os_(s, (-.17, .03, 0), (.15, .03, .07), .020); os_(s, (-.05, .05, .15), (.08, .03, -.14), .016); os_(s, (.12, .02, -.1), (.22, .02, -.02), .012)
P["os"] = (s, dict(tris=300, px=128))


def crane(s, y=0.0, k=1.0, jaw=True):
    s.ball((0, y + .13 * k, .01 * k), (.105 * k, .10 * k, .12 * k), OS, "os").ball((0, y + .065 * k, -.075 * k), (.066 * k, .05 * k, .05 * k), OS, "os", k=.03 * k)
    for g in (-1, 1): s.ball((g * .042 * k, y + .115 * k, -.10 * k), (.030 * k, .032 * k, .04 * k), sub=True)
    s.ball((0, y + .075 * k, -.13 * k), (.013 * k, .02 * k, .03 * k), sub=True)
    for i in range(5): s.box(((i - 2) * .018 * k, y + .022 * k, -.108 * k + abs(i - 2) * .006 * k), (.007 * k, .012 * k, .006 * k), (.88, .82, .62), "os", r=.003 * k)
    return s
P["crane"] = (crane(Sculpt(), -.02), dict(tris=420, px=256))
s = Sculpt()
for a, b, r, c in (((0, -.06, 0), (.03, .50, .02), .075, (.45, .72, .95)), ((.08, -.05, .03), (.24, .30, .08), .05, (.55, .80, 1)), ((-.07, -.05, .02), (-.20, .33, -.05), .045, (.42, .62, .92)), ((0, -.05, -.07), (.03, .24, -.20), .04, (.6, .85, 1)), ((-.02, -.05, .08), (-.07, .20, .20), .035, (.5, .75, 1))):
    s.limb(a, b, r, .008, c, "cristal", k=0)
P["cristal"] = (s, dict(facet=.9, tris=260, px=256, res=90))

# Filon : socle rocheux posé contre la paroi (+Y = vers l'extérieur). Les pépites sont une pièce à part, teintée.
s = Sculpt().ball((0, .02, 0), (.42, .24, .38), G, "pierre").ball((.24, .02, .12), (.22, .20, .20), GD, "pierre", k=.08).ball((-.24, .03, -.10), (.24, .18, .22), G, "pierre", k=.08)
P["filon"] = (s, dict(facet=.80, rough=.03, freq=6, tris=420, px=256, seed=12))
s = Sculpt()
for i in range(13):
    a = i * 2.399; q = math.sqrt((i + .5) / 13); x, z = math.cos(a) * q * .36, math.sin(a) * q * .30; y = .02 + .24 * math.sqrt(max(0, 1 - q * q * .85)); r = .05 + .035 * ((i * 7) % 5) / 5
    s.box((x, y, z), (r, r * .9, r * .8), (.92, .92, .92), "metal", r=.012, R=rot("y", i * 47) @ rot("x", i * 31 % 70 - 35))
P["pepites"] = (s, dict(tris=620, px=256, res=130, rough=.004))
s = Sculpt().box((0, 0, 0), (.055, .045, .05), (.92, .92, .92), "metal", r=.014).box((.035, .03, .02), (.035, .035, .03), (.92, .92, .92), "metal", r=.01, R=rot("y", 35) @ rot("x", 20))
P["pepite"] = (s, dict(tris=120, px=64, res=60, rough=.004))

# Camp
s = Sculpt()
for i in range(9):
    a = i / 9 * math.tau; s.ball((math.cos(a) * .36, .05, math.sin(a) * .36), (.10, .08, .085), G if i % 2 else GD, "pierre", k=0)
for i in range(5):
    a = i / 5 * math.tau + .2; s.limb((math.cos(a) * .24, .04, math.sin(a) * .24), (-math.cos(a) * .04, .26, -math.sin(a) * .04), .038, .032, (.24, .15, .09), "bois", k=0)
P["foyer"] = (s, dict(tris=800, px=256, res=130, rough=.006, freq=12))
s = Sculpt()
s.ball((0, .50, 0), (.20, .17, .20), (.20, .20, .22), "fer", k=0).cyl((0, .72, 0), .30, .10, sub=True).cyl((0, .605, 0), .165, .10, sub=True)
for a in (30, 150, 270): c, d = math.cos(math.radians(a)), math.sin(math.radians(a)); s.limb((c * .48, 0, d * .48), (-c * .03, 1.02, -d * .03), .024, .018, BD, "bois", k=0)
s.limb((0, .98, 0), (0, .62, 0), .009, .009, CORDE, "tissu", k=0).ring((0, .615, 0), .175, .014, (.26, .26, .28), "fer").cyl((0, .585, 0), .16, .006, (.62, .34, .14), "lisse")
P["chaudron"] = (s, dict(tris=760, px=256, res=150))
s = Sculpt().box((0, .05, 0), (.34, .045, .78), (.50, .22, .16), "tissu", r=.04).box((0, .085, .10), (.355, .035, .52), (.30, .34, .22), "tissu", r=.03).ball((0, .13, -.62), (.22, .085, .13), (.78, .70, .54), "tissu", k=.01)
P["couchage"] = (s, dict(tris=360, px=256, rough=.012, freq=5))
s = Sculpt().limb((0, -.30, 0), (0, .16, 0), .022, .030, BD, "bois", k=0).cyl((0, .17, 0), .042, .05, (.55, .44, .28), "tissu", taper=.15).ring((0, .125, 0), .038, .008, (.3, .3, .32)).ring((0, .21, 0), .046, .008, (.3, .3, .32))
P["torche"] = (s, dict(tris=240, px=128))
# Puits : margelle de poutres + échelle qui dépasse, sert à descendre.
s = Sculpt()
for i in range(8):
    a = i / 8 * math.tau; s.box((math.cos(a) * .86, .06, math.sin(a) * .86), (.36, .09, .10), BOIS if i % 2 else BD, "bois", r=.02, R=rot("y", 90 - math.degrees(a)))
s.cyl((0, .02, 0), .78, .012, (.01, .01, .012), "pierre")
for x in (-.2, .2): s.limb((x, -.05, .62), (x, 1.25, .80), .035, .03, BOIS, "bois", k=0)
for i in range(4): s.limb((-.24, .22 + i * .28, .655 + i * .039), (.24, .22 + i * .28, .655 + i * .039), .022, .022, BD, "bois", k=0)
P["puits"] = (s, dict(tris=1100, px=512, res=170))
s = Sculpt().limb((0, 0, 0), (.02, 6.5, 0), .035, .035, CORDE, "tissu", k=0)
for i in range(7): s.ball((0, .5 + i * .85, 0), (.075, .06, .075), CORDE, "tissu", k=.02)
P["corde"] = (s, dict(tris=260, px=128, res=330))
s = Sculpt()
for x in (-1.05, 1.05): s.box((x, 1.1, 0), (.11, 1.15, .11), BOIS, "bois", r=.02)
s.box((0, 2.25, 0), (1.35, .12, .13), BD, "bois", r=.02).limb((-1.0, 1.75, 0), (-.55, 2.18, 0), .06, .06, BD, "bois", k=0).limb((1.0, 1.75, 0), (.55, 2.18, 0), .06, .06, BD, "bois", k=0)
P["etai"] = (s, dict(tris=340, px=256, res=150))

if __name__ == "__main__":
    for _, o in P.values(): o.setdefault("seul", True)
    build_kit("grotte", P, 2048)
