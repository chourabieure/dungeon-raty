import sys, os; sys.path.insert(0, os.path.dirname(__file__))
import math, numpy as np
from sculpt import Sculpt, build_kit, rot
VERT = (.62, .69, .40); VERT2 = (.55, .60, .34); ONGLE = (.88, .82, .64); CUIR = (.58, .40, .27); CUIR2 = (.42, .28, .21); BOIS = (.66, .47, .30); FER = (.58, .56, .57); LAITON = (.86, .68, .36)
P = {}


def poing(g):
    """Poing serré autour de l'axe Y. g = +1 main droite, -1 main gauche. Avant-bras vers +Z."""
    s = Sculpt(); q = lambda x, y, z: (g * x, y, z)
    s.ball(q(.036, 0, .028), (.034, .050, .040), VERT)
    for i, y in enumerate((-.036, .0, .037)):
        r = .0165 - .001 * abs(i - 1)
        s.path([q(.046, y, .000), q(.034, y + .001, -.036), q(-.004, y + .001, -.044), q(-.032, y, -.024), q(-.030, y, .002)], [r * 1.15, r * 1.12, r, r * .95, r * .85], VERT, k=.006)
        s.ball(q(.026, y, -.047), .0135, VERT2, k=.008); s.ball(q(-.026, y, .008), (.010, .010, .009), ONGLE, "os", k=.002)
    s.path([q(.034, .040, .040), q(.002, .062, .034), q(-.030, .056, .012)], [.020, .017, .013], VERT, k=.012); s.ball(q(-.036, .055, .002), (.010, .009, .011), ONGLE, "os", k=.002)
    s.path([q(.036, -.004, .05), q(.045, -.016, .12), q(.052, -.035, .22), q(.056, -.06, .36)], [.031, .027, .036, .044], VERT, k=.02)
    s.path([q(.046, -.020, .135), q(.053, -.042, .25)], [.038, .047], CUIR, "cuir", k=0)
    for t in (.0, .5, 1.0): c = np.array(q(.046, -.020, .135)) * (1 - t) + np.array(q(.053, -.042, .25)) * t; s.ring(c, .038 + .009 * t, .0045, CUIR2, "cuir", R=rot("x", 101))
    s.ball(q(.075, .012, .19), (.007, .010, .010), LAITON, "metal"); s.ball(q(.052, -.004, .30), .010, VERT2, k=.008); s.ball(q(.075, -.03, .32), .007, VERT2, k=.006)
    return s
P["poing_d"] = (poing(1), dict(tris=1500, px=512, res=170)); P["poing_g"] = (poing(-1), dict(tris=1500, px=512, res=170))

s = Sculpt().limb((0, -.10, 0), (0, .50, 0), .017, .021, BOIS, "bois", k=0).cyl((0, .515, 0), .036, .036, CUIR2, "cuir", r=.008)
s.box((0, .515, 0), (.030, .036, .055), (.9, .9, .9), "metal", r=.008)
s.path([(0, .52, -.04), (0, .515, -.17), (0, .478, -.29)], [.029, .022, .004], (.9, .9, .9), "metal", k=.006).path([(0, .52, .04), (0, .515, .15), (0, .492, .24)], [.029, .023, .012], (.9, .9, .9), "metal", k=.006)
for y in (-.08, .06): s.ring((0, y, 0), .019, .005, CUIR, "cuir")
P["pioche"] = (s, dict(tris=900, px=512, res=190))
s = Sculpt().limb((0, -.075, 0), (0, .055, 0), .017, .018, CUIR, "cuir", k=0).ball((0, -.095, 0), .025, LAITON, "metal", k=0).box((0, .068, 0), (.016, .014, .080), LAITON, "metal", r=.006)
s.box((0, .315, 0), (.0075, .245, .034), (.92, .92, .92), "metal", r=.004, taper=-.12).box((0, .30, 0), (.0095, .19, .008), (.62, .62, .64), "metal", r=.003).limb((0, .55, 0), (0, .62, -.004), .013, .002, (.92, .92, .92), "metal", k=.02)
P["arme"] = (s, dict(tris=700, px=512, res=200))
s = Sculpt().limb((0, -.10, 0), (0, .24, 0), .017, .019, BOIS, "bois", k=0).box((0, .27, -.01), (.042, .045, .085), (.72, .72, .75), "metal", r=.010).box((0, .27, .0), (.046, .049, .022), (.5, .5, .52), "metal", r=.006).ring((0, .216, 0), .021, .006, CUIR, "cuir")
P["marteau"] = (s, dict(tris=500, px=256, res=140))
s = Sculpt()
s.ring((0, 0, 0), .035, .006, FER, "fer", R=rot("x", 90)).cyl((0, -.055, 0), .050, .012, FER, "fer", taper=-.5).cyl((0, -.215, 0), .058, .014, FER, "fer").ball((0, -.14, 0), (.046, .062, .046), (1., .84, .48), "lueur", k=0)
for i in range(4): a = i * math.pi / 2 + .785; s.limb((math.cos(a) * .052, -.06, math.sin(a) * .052), (math.cos(a) * .054, -.21, math.sin(a) * .054), .0055, .0055, FER, "fer", k=0)
P["lanterne"] = (s, dict(tris=700, px=256, res=130))
s = Sculpt()
for g in (-1, 1): s.path([(g * .030, -.20, 0), (g * .010, .0, 0), (-g * .022, .12, 0), (-g * .008, .22, 0)], [.009, .010, .010, .008], (.42, .42, .45), "fer", k=.002)
P["pince"] = (s, dict(tris=360, px=128, res=130))
s = Sculpt().ball((0, 0, 0), .055, (.74, .30, .24), "tissu", k=0).cyl((0, .055, 0), .020, .014, CUIR2, "cuir").limb((0, .06, 0), (.02, .11, .01), .005, .004, (.8, .7, .5), "tissu", k=0).ring((0, 0, 0), .055, .006, LAITON, "metal")
P["bombe"] = (s, dict(tris=300, px=128, res=80))
s = Sculpt().ball((0, 0, 0), (.062, .042, .050), (.70, .46, .22), "peau", k=.01).ball((.02, .03, .0), (.035, .022, .03), (.86, .72, .34), "peau", k=.01)
P["ration"] = (s, dict(tris=160, px=128, rough=.006, freq=14, res=70))
s = Sculpt().ball((0, -.015, 0), (.040, .042, .040), (.80, .10, .12), "cristal", k=0).cyl((0, .040, 0), .014, .025, (.70, .25, .25), "cristal").cyl((0, .068, 0), .016, .010, (.6, .45, .28), "bois")
P["potion"] = (s, dict(tris=260, px=128, res=80))

if __name__ == "__main__": build_kit("gobelin", P, 1536)
