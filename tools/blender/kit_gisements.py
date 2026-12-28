"""Ressources à récolter, hors minerai. Origine au contact de la paroi ou du sol, +Y vers l'extérieur (comme `filon`)."""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
import math, numpy as np
from sculpt import Sculpt, build_kit, rot
G = (.62, .57, .52); GD = (.50, .45, .44); BOIS = (.62, .45, .30); BD = (.49, .34, .25); COEUR = (.86, .68, .45); OS = (.91, .85, .71); FER = (.50, .48, .50)
P = {}
C, S_ = lambda a: math.cos(a), lambda a: math.sin(a)

# Bloc fendu, prêt à débiter
s = Sculpt().box((0, .26, 0), (.40, .30, .32), G, "pierre", r=.05, R=rot("y", 18) @ rot("z", 5)).box((.34, .12, .24), (.20, .17, .18), GD, "pierre", r=.04, R=rot("y", 50)).box((-.36, .09, .18), (.17, .13, .15), G, "pierre", r=.03, R=rot("y", -25))
s.box((.05, .50, 0), (.015, .16, .40), sub=True, r=0, R=rot("z", 14))
P["bloc"] = (s, dict(facet=.86, rough=.022, freq=6, tris=420, px=256, seed=21))
# Souche et racines
s = Sculpt().cyl((0, .28, 0), .27, .26, BD, "bois", r=.03, taper=-.14).cyl((0, .545, 0), .215, .02, COEUR, "lisse", r=.008)
for r in (.15, .09): s.ring((0, .562, 0), r, .008, (.66, .46, .28), "lisse")
for i in range(6): a = i / 6 * math.tau + .3; L = .46 + .12 * (i % 3); s.path([(C(a) * .16, .22, S_(a) * .16), (C(a) * .34, .10, S_(a) * .34), (C(a + .25) * L, -.03, S_(a + .25) * L)], [.10, .07, .03], BD, "bois", k=.05)
s.limb((.18, .36, -.12), (.36, .60, -.20), .05, .028, BD, "bois", k=.03)
P["souche"] = (s, dict(rough=.012, freq=8, tris=560, px=256, seed=4))
# Banc d'argile : coulures lisses
s = Sculpt().ball((0, .05, 0), (.52, .24, .40), (.74, .45, .33), "peau").ball((.26, .13, .10), (.26, .20, .24), (.80, .52, .38), "peau", k=.10).ball((-.26, .12, -.08), (.28, .17, .24), (.68, .39, .29), "peau", k=.10).ball((-.05, .24, .02), (.18, .11, .16), (.83, .56, .42), "peau", k=.08)
for i in range(4): s.limb((-.30 + i * .19, .30 - .05 * (i % 2), .34), (-.28 + i * .19, .10, .44), .012, .008, sub=True)
P["argile_banc"] = (s, dict(rough=.02, freq=4, tris=380, px=256, seed=9))
# Veine de charbon : plaquettes noires dans leur gangue
s = Sculpt().ball((0, .0, 0), (.48, .17, .38), GD, "pierre")
rg = np.random.default_rng(3)
for i in range(11): a = i * 2.399; q = math.sqrt((i + .5) / 11); s.box((C(a) * q * .36, .12 + .06 * (1 - q), S_(a) * q * .27), (.10, .09, .08), (.17, .15, .19), "lisse", r=.012, R=rot("y", rg.uniform(0, 180)) @ rot("x", rg.uniform(-30, 30)) @ rot("z", rg.uniform(-30, 30)))
P["charbon_veine"] = (s, dict(rough=.006, tris=620, px=256, res=120))
# Racines pendantes (plafond) : +Y va vers le bas une fois posées
s = Sculpt()
for i in range(9): a = i * 2.4; q = .05 + .16 * (i % 3) / 2; L = .55 + .35 * ((i * 5) % 7) / 7; s.path([(C(a) * q, -.10, S_(a) * q), (C(a) * (q + .05), L * .4, S_(a) * (q + .04)), (C(a + .5) * (q + .02), L * .75, S_(a + .5) * q), (C(a + .9) * (q + .07), L, S_(a + .9) * (q + .07))], [.032, .024, .017, .006], (.70, .54, .36) if i % 2 else (.58, .42, .28), "bois", k=.01)
P["racines"] = (s, dict(tris=700, px=256, res=130))
# Géode de quartz : coque ouverte, pointes roses et blanches
s = Sculpt().ball((0, .10, 0), (.36, .30, .34), GD, "pierre").ball((.03, .34, .05), (.25, .22, .24), sub=True)
for i in range(13): a = i * 2.399; q = .17 * math.sqrt((i + .5) / 13); s.limb((C(a) * q + .02, .08, S_(a) * q + .04), (C(a) * q * 1.6 + .02, .36 + .12 * ((i * 3) % 4) / 4, S_(a) * q * 1.6 + .04), .058, .010, ((.96, .86, .90), (.98, .95, .94), (.90, .72, .80))[i % 3], "cristal", k=0)
P["geode"] = (s, dict(rough=.010, tris=700, px=256, res=125))
# Résine : gouttes d'ambre sur un nœud de bois
s = Sculpt().limb((-.34, .02, -.06), (.34, .03, .06), .11, .09, BD, "bois")
for x, y, r in ((-.16, .13, .085), (.02, .15, .115), (.17, .12, .075), (.07, .22, .06)): s.ball((x, y, .03 + x * .2), (r, r * .9, r * 1.15), (1., .66, .20), "cristal", k=.03)
for i in range(3): s.limb((-.12 + i * .13, .14, .10), (-.12 + i * .13, .07, .24 + .06 * (i % 2)), .035, .018, (.98, .58, .16), "cristal", k=.03)
P["resine_noeud"] = (s, dict(tris=480, px=256, res=110))
# Sel gemme : cubes imbriqués
s = Sculpt()
for i in range(12): a = i * 2.399; q = .30 * math.sqrt(i / 12); r = .15 - .008 * i; s.box((C(a) * q, r * .7, S_(a) * q), (r * .8, r, r * .75), (.98, .90, .87) if i % 3 else (.96, .76, .72), "lisse", r=.010, R=rot("y", i * 33) @ rot("x", (i * 29) % 40 - 20))
P["sel_cubes"] = (s, dict(tris=520, px=256, res=110))
# Soufre : cheminée croûteuse
s = Sculpt().limb((0, -.05, 0), (.02, .34, 0), .26, .10, (.62, .52, .36), "pierre").ball((.02, .38, 0), .065, sub=True)
for i in range(12): a = i * 2.399; h = .02 + .028 * i; q = .27 - h * .42; s.ball((C(a) * q, h, S_(a) * q), (.075, .055, .075), (.97, .86, .26) if i % 4 else (.88, .66, .18), "peau", k=.02)
P["soufre_event"] = (s, dict(rough=.012, freq=14, tris=560, px=256))
# Obsidienne : lames noires
s = Sculpt().ball((0, -.02, 0), (.34, .10, .30), GD, "pierre")
for i, (x, z, h, t) in enumerate(((0, 0, .60, 6), (.14, .06, .44, 24), (-.14, .04, .40, -26), (.04, -.14, .36, 10), (-.06, .16, .28, -12), (.20, -.10, .26, 34))): s.box((x + math.sin(math.radians(t)) * -h * -.4, h * .42, z), (.075, h * .55, .035), (.20, .15, .27) if i % 2 else (.28, .20, .36), "lisse", r=.006, R=rot("y", i * 50) @ rot("z", -t), taper=-.55)
P["obsidienne_lames"] = (s, dict(tris=420, px=256, res=120))
# Grande grappe de cristal
s = Sculpt().ball((0, -.03, 0), (.36, .12, .32), GD, "pierre")
for i, (x, z, h, r) in enumerate(((0, 0, .85, .10), (.20, .04, .55, .075), (-.19, .06, .62, .08), (.04, -.20, .46, .065), (-.06, .22, .36, .06), (.26, -.16, .30, .05), (-.28, -.12, .34, .05))): s.limb((x * .5, -.02, z * .5), (x * 1.7, h * .86, z * 1.7), r, r * .9, ((.48, .74, .96), (.62, .86, 1), (.42, .60, .92))[i % 3], "cristal", k=0).limb((x * 1.7, h * .86, z * 1.7), (x * 1.95, h, z * 1.95), r * .9, .005, (.85, .96, 1), "cristal", k=0)
P["cristal_grappe"] = (s, dict(facet=.95, tris=520, px=256, res=120))
# Cage thoracique de géant
s = Sculpt().path([(0, .10, -.62), (0, .50, -.30), (0, .58, .10), (0, .34, .58)], [.05, .07, .075, .05], OS, "os")
for i in range(5):
    z = -.36 + i * .20; h = .52 + .05 * math.sin(i); w = .34 + .08 * math.sin(i / 4 * math.pi)
    for g in (-1, 1): s.path([(0, h, z), (g * w * .8, h * .98, z + .02), (g * w * 1.15, h * .5, z + .03), (g * w * .9, -.04, z + .05)], [.045, .042, .034, .020], OS, "os", k=.02)
P["carcasse"] = (s, dict(rough=.006, tris=900, px=256, res=140))
# Champignon géant : on le bûcheronne
s = Sculpt().ball((-.02, 1.18, 0), (.62, .34, .60), (.78, .40, .33), "peau", k=0).ball((-.02, 1.00, 0), (.58, .20, .56), sub=True).path([(0, -.05, 0), (.03, .55, .02), (-.02, 1.14, 0)], [.17, .12, .14], (.93, .87, .73), "peau").ball((-.02, 1.115, 0), (.55, .06, .53), (1., .86, .58), "lueur", k=0)
for i in range(9): a = i * 2.399; q = .16 + .36 * (i % 4) / 3; s.ball((C(a) * q - .02, 1.18 + .33 * math.sqrt(max(.02, 1 - (q / .60) ** 2)), S_(a) * q), (.08, .03, .08), (.97, .92, .78), "peau", k=0)
s.ring((.01, .80, .0), .15, .035, (.96, .90, .78), "peau", k=.03)
P["champi_geant"] = (s, dict(tris=760, px=512, res=140))
# Motte à truffes
s = Sculpt().ball((0, -.02, 0), (.32, .12, .28), (.40, .29, .24), "peau")
for x, z, r in ((0, 0, .10), (.14, .07, .075), (-.13, .05, .08), (.03, -.13, .065)): s.ball((x, .085, z), (r, r * .85, r), (.27, .19, .19), "peau", k=.008)
for i in range(5): a = i * 1.3; s.limb((C(a) * .24, .02, S_(a) * .22), (C(a) * .32, .17, S_(a) * .30), .010, .003, (.50, .58, .30), k=0)
P["truffes"] = (s, dict(rough=.012, freq=18, tris=420, px=256))
# Rayon de miel collé à la paroi
s = Sculpt().ball((0, .08, 0), (.30, .20, .36), (.90, .62, .24), "peau")
for i in range(7):
    a = i / 6 * math.tau; q = .16 if i < 6 else 0; s.ball((C(a) * q, .29, S_(a) * q), .07, sub=True).ball((C(a) * q, .22, S_(a) * q), (.05, .035, .05), (1., .74, .20), "lueur", k=0)
s.limb((.10, .16, .28), (.12, .12, .46), .035, .014, (1., .70, .18), "cristal", k=.03).limb((-.08, .16, .28), (-.09, .13, .40), .028, .012, (1., .70, .18), "cristal", k=.03)
P["ruche"] = (s, dict(tris=900, px=256, res=150))
# Gemmes dans leur gangue : la pierre et, à part, les gemmes teintées en jeu (métal = zone teintable)
s = Sculpt().ball((0, .0, 0), (.40, .20, .34), (.46, .42, .50), "pierre").ball((.0, .22, .02), (.20, .12, .16), sub=True)
P["gangue"] = (s, dict(facet=.8, rough=.02, tris=300, px=256, seed=31))
s = Sculpt()
for i, (x, z, r, h) in enumerate(((0, 0, .075, .22), (.12, .04, .055, .17), (-.12, .03, .06, .18), (.03, -.10, .045, .14), (-.03, .12, .045, .14))): s.box((x, h * .75, z), (r, h * .5, r), (.95, .95, .95), "metal", r=.008, R=rot("y", 20 + i * 40) @ rot("z", (i % 3 - 1) * 16), taper=-.35)
P["gemmes"] = (s, dict(tris=220, px=128, res=90))
s = Sculpt().ball((0, 0, 0), (.085, .095, .085), (.95, .95, .95), "metal")
s.box((0, .055 + .2, 0), (.3, .2, .3), sub=True, r=0)  # la table
for i in range(6):
    for haut, dist in ((52, .062), (-42, .052)):
        R = rot("y", i * 60 + (0 if haut > 0 else 30)) @ rot("z", haut)
        n = R @ np.array([1., 0, 0])
        s.box(tuple(n * (dist + .2)), (.2, .3, .3), R=R, sub=True, r=0)
P["gemme"] = (s, dict(tris=70, px=64, res=70))
# Malle d'un mineur qui ne reviendra pas
s = Sculpt().box((0, .17, 0), (.34, .17, .22), BD, "bois", r=.015).box((0, .40, -.17), (.34, .05, .20), BD, "bois", r=.02, R=rot("x", -58)).box((0, .30, 0), (.29, .10, .17), sub=True, r=0)
for x in (-.26, .26): s.box((x, .17, 0), (.03, .176, .228), FER, "fer", r=.006)
for i in range(9): a = i * 2.4; q = .05 + .02 * i; s.ball((C(a) * q, .23 + .015 * (i % 3), S_(a) * q * .6), (.035, .016, .035), (.95, .74, .28), "metal", k=0)
P["malle"] = (s, dict(tris=560, px=256, res=120))

# --- Petits tas : butin au sol et réserves empilées
def tas(col, mat, r=.05, n=6, plat=.8, g=False):
    s = Sculpt()
    for i in range(n): a = i * 2.399; q = r * 1.5 * math.sqrt(i / n); c = (C(a) * q, r * .7 + (r * .5 if i == 0 else 0), S_(a) * q); s.box(c, (r * .8, r * plat * .75, r * .7), col, mat, r=r * .22, R=rot("y", i * 51) @ rot("x", (i * 23) % 30 - 15)) if g else s.ball(c, (r, r * plat, r), col, mat, k=.004)
    return s
for nom, args in {"pierre": (G, "pierre", .055, 5, .8, True), "argile": ((.78, .49, .36), "peau"), "charbon": ((.19, .17, .21), "lisse", .05, 6, .9, True), "quartz": ((.97, .87, .90), "cristal", .045, 6, 1.3, True), "resine": ((1., .64, .20), "cristal", .05, 4), "sel": ((.98, .90, .87), "lisse", .045, 6, 1., True), "soufre": ((.97, .85, .26), "peau", .045, 6), "obsidienne": ((.26, .19, .33), "lisse", .055, 4, 1.4, True), "cristal": ((.55, .80, 1.), "cristal", .045, 5, 1.6, True), "truffe": ((.27, .19, .19), "peau", .055, 3, .85), "brique": ((.76, .38, .27), "pierre", .06, 6, .6, True)}.items(): P[nom] = (tas(*args), dict(tris=150, px=128, res=70, rough=.003))
s = Sculpt()
for i in range(3): s.limb((-.16, .04 + .06 * (i == 2), (i % 2) * .09 - .04 + .02 * (i == 2)), (.16, .05 + .06 * (i == 2), (i % 2) * .09 - .03), .040, .036, BD, "bois", k=0).ball((.165, .05 + .06 * (i == 2), (i % 2) * .09 - .03), (.012, .030, .030), COEUR, "lisse", k=0)
P["bois"] = (s, dict(tris=200, px=128, res=80))
s = Sculpt()
for i in range(3): s.box((0, .025 + i * .048, 0), (.20, .022, .055), (.80, .60, .38), "bois", r=.006, R=rot("y", (i - 1) * 14))
P["planche"] = (s, dict(tris=380, px=128, res=110))
s = Sculpt().ring((0, .035, 0), .085, .030, (.74, .58, .38), "tissu").ring((0, .075, 0), .070, .026, (.70, .53, .34), "tissu"); P["fibre"] = (s, dict(tris=260, px=128, res=70))
s = Sculpt().cyl((0, .05, 0), .05, .16, (.90, .84, .70), "tissu", r=.01, R=rot("z", 90)).ring((.05, .05, 0), .052, .008, (.72, .34, .26), "tissu", R=rot("z", 90)).ring((-.05, .05, 0), .052, .008, (.72, .34, .26), "tissu", R=rot("z", 90)); P["toile"] = (s, dict(tris=180, px=128, res=80))
s = Sculpt()
for i in range(2): s.box((0, .025 + i * .05, 0), (.13, .02, .13), (.70, .66, .60), "pierre", r=.006, R=rot("y", i * 17))
P["dalle"] = (s, dict(tris=100, px=128, res=70))
s = Sculpt().cyl((0, .08, 0), .05, .08, (.66, .86, .82), "cristal", r=.015).cyl((0, .19, 0), .020, .035, (.66, .86, .82), "cristal").cyl((0, .235, 0), .018, .014, BOIS, "bois"); P["verre"] = (s, dict(tris=200, px=128, res=80))
s = Sculpt().cyl((0, .07, 0), .065, .07, (.98, .72, .22), "cristal", r=.02).cyl((0, .15, 0), .070, .014, (.93, .87, .73), "tissu").ring((0, .135, 0), .062, .007, (.70, .53, .34), "tissu"); P["miel"] = (s, dict(tris=220, px=128, res=80))
s = Sculpt().limb((-.17, .04, 0), (.17, .04, .03), .032, .032, OS, "os")
for g in (-1, 1):
    for q in (-1, 1): s.ball((g * .18, .045, q * .035 + .015), .045, OS, "os")
P["grand_os"] = (s, dict(tris=240, px=128, res=80))

if __name__ == "__main__": build_kit("gisements", P, 2048)
