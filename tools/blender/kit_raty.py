import sys, os; sys.path.insert(0, os.path.dirname(__file__))
import math, numpy as np
from sculpt import Sculpt, build_kit, rot
# Raty vu de l'extérieur (parties à plusieurs). Regarde vers -Z, pivot = articulation. Mêmes couleurs que les mains du kit gobelin.
VERT = (.62, .69, .40); VERT2 = (.55, .60, .34); ROSE = (.86, .60, .50); ONGLE = (.88, .82, .64); CUIR = (.58, .40, .27); CUIR2 = (.42, .28, .21)
LAITON = (.86, .68, .36); VERRE = (.55, .82, .86); BLANC = (.98, .95, .87); NOIR = (.13, .08, .08); LIN = (.80, .70, .54); DENT = (.97, .91, .72); PANT = (.47, .42, .44)
P = {}

# Tête : large, menton pointu, grand nez, casque d'aviateur et lunettes relevées sur le front. Pivot = cou.
s = Sculpt().ball((0, .150, 0), (.165, .140, .140), VERT, "peau").ball((0, .075, -.035), (.120, .075, .105), VERT, "peau", k=.05).ball((0, .020, -.075), (.042, .030, .038), VERT, "peau", k=.03)
s.limb((0, .130, -.130), (0, .100, -.235), .030, .024, VERT, "peau", k=.02).ball((0, .097, -.238), (.036, .032, .034), VERT2, "peau", k=.012)
for g in (-1, 1):
    s.ball((g * .085, .085, -.105), (.045, .035, .030), VERT, "peau", k=.03)
    c = (g * .066, .165, -.118); s.ball(c, .046 if g > 0 else .041, BLANC, "lisse", k=0)
    d = np.array((g * .10, -.05, -1.0)); d /= np.linalg.norm(d); q = np.array(c) + d * .036; s.ball(q, .017, NOIR, "lisse", k=0)
    s.path([(g * .025, .205, -.150), (g * .070, .222, -.152), (g * .112, .205, -.125)], [.010, .013, .008], VERT2, "peau", k=.008)
# Sourire de travers, une dent qui dépasse
s.path([(-.075, .058, -.108), (-.02, .040, -.135), (.045, .046, -.130), (.085, .072, -.100)], [.007, .009, .009, .006], NOIR, "lisse", k=0)
s.box((.030, .058, -.139), (.009, .015, .006), DENT, "os", r=.003).box((-.028, .050, -.140), (.008, .010, .006), DENT, "os", r=.003)
s.ball((-.105, .110, -.095), .009, VERT2, k=.006).ball((.055, .098, -.128), .006, VERT2, k=.004)
# Casque
s.ball((0, .200, .020), (.178, .125, .155), CUIR, "cuir", k=0).cyl((0, .185, .012), .176, .012, CUIR2, "cuir", r=.008)
s.path([(0, .245, -.125), (0, .328, .02), (0, .245, .165)], [.010, .011, .010], CUIR2, "cuir", k=.004)
for g in (-1, 1):
    s.ball((g * .160, .120, .030), (.022, .055, .040), CUIR, "cuir", k=.02); s.limb((g * .160, .075, .025), (g * .085, .012, -.020), .010, .009, CUIR2, "cuir", k=.004)
    R = rot("x", 68); s.cyl((g * .062, .268, -.108), .050, .018, LAITON, "metal", R=R, r=.008); s.ball((g * .062, .276, -.120), (.037, .030, .024), VERRE, "cristal", k=0)
s.box((0, .268, -.112), (.018, .008, .012), CUIR2, "cuir", r=.004)
P["raty_tete"] = (s, dict(tris=1900, px=512, res=170))

# Oreille : longue, tombante, trouée. Pivot = attache, côté droit (+X).
s = Sculpt().path([(0, 0, 0), (.11, .035, .02), (.24, .045, .045), (.36, .010, .07)], [.034, .045, .030, .006], VERT, "peau", k=.02)
s.ball((.12, .020, .024), (.105, .058, .014), VERT, "peau", k=.02).ball((.13, .024, .006), (.080, .034, .010), ROSE, "peau", k=.006)
s.ball((.215, -.018, .03), (.020, .020, .05), sub=True).ring((.075, -.034, .018), .018, .005, LAITON, "metal")
P["raty_oreille"] = (s, dict(tris=420, px=256, res=130))

# Corps : petite bedaine, chemise de lin, tablier de cuir, ceinture à outils. Pivot = bassin.
s = Sculpt().ball((0, .130, .005), (.145, .150, .118), LIN, "tissu").ball((0, .275, .008), (.128, .105, .092), LIN, "tissu", k=.06).limb((0, .33, 0), (0, .44, -.005), .055, .045, VERT, "peau", k=.02)
s.ball((0, .015, .005), (.128, .070, .108), PANT, "tissu", k=.03)
s.box((0, .130, -.112), (.098, .165, .012), CUIR, "cuir", k=.012, r=.012).box((0, .275, -.090), (.066, .060, .012), CUIR, "cuir", k=.012, r=.010).box((0, .105, -.129), (.050, .038, .007), CUIR2, "cuir", r=.006)
for g in (-1, 1): s.path([(g * .055, .325, -.088), (g * .070, .372, 0), (g * .050, .300, .100)], [.012, .012, .012], CUIR2, "cuir", k=.003)
s.cyl((0, .050, .004), .146, .017, CUIR2, "cuir", r=.008).box((0, .050, -.140), (.024, .021, .010), LAITON, "metal", r=.005)
s.box((.140, .020, .02), (.024, .038, .040), CUIR, "cuir", r=.010).box((.140, .046, .02), (.027, .014, .043), CUIR2, "cuir", r=.006)
# Sac à dos et couverture roulée
s.box((0, .205, .148), (.100, .120, .058), CUIR, "tissu", r=.030).box((0, .275, .155), (.104, .048, .062), CUIR2, "cuir", r=.022).limb((-.125, .350, .140), (.125, .350, .140), .038, .038, (.62, .36, .28), "tissu", k=0)
for x in (-.07, .07): s.ring((x, .350, .140), .039, .007, CUIR2, "cuir", R=rot("z", 90))
s.box((0, .215, .212), (.020, .022, .010), LAITON, "metal", r=.004)
P["raty_corps"] = (s, dict(tris=1700, px=512, res=170))

# Foulard : gris clair « métal », seule matière que la teinte par joueur colore.
s = Sculpt().ball((0, -.004, -.004), (.108, .040, .094), (.95, .94, .92), "metal", k=0).ball((0, -.040, -.082), (.060, .050, .024), (.95, .94, .92), "metal", k=.02).ball((0, .030, 0), (.075, .034, .068), sub=True)
s.ball((.030, -.010, .098), (.026, .022, .020), (.86, .85, .84), "metal", k=.008).limb((.035, -.02, .105), (.070, -.105, .115), .016, .024, (.95, .94, .92), "metal", k=.008).limb((.022, -.02, .108), (.010, -.120, .122), .015, .022, (.90, .89, .88), "metal", k=.008)
P["raty_foulard"] = (s, dict(tris=420, px=256, res=130))

# Bras : manche retroussée, avant-bras vert, brassard de cuir, gros poing. Pivot = épaule, pend vers -Y.
s = Sculpt().limb((0, 0, 0), (.015, -.130, .005), .050, .046, LIN, "tissu").ring((.016, -.135, .005), .040, .013, (.70, .60, .45), "tissu")
s.limb((.015, -.135, .005), (0, -.300, -.020), .032, .029, VERT, "peau", k=.01).limb((.007, -.215, -.008), (.001, -.290, -.018), .038, .035, CUIR, "cuir", k=0)
s.ball((0, -.345, -.026), (.042, .046, .044), VERT, "peau", k=.014)
for i, z in enumerate((-.056, -.030, -.004)): s.path([(.026, -.355, z), (.004, -.388, z), (-.026, -.366, z)], [.014, .015, .013], VERT, "peau", k=.006)
s.path([(-.030, -.325, -.030), (-.040, -.350, -.058)], [.015, .012], VERT, "peau", k=.008)
P["raty_bras"] = (s, dict(tris=620, px=256, res=140))

# Jambe courte, grosse botte. Pivot = hanche.
s = Sculpt().limb((0, 0, 0), (0, -.170, -.004), .062, .050, PANT, "tissu").limb((0, -.175, 0), (0, -.285, .004), .050, .050, CUIR2, "cuir", k=0).ring((0, -.175, 0), .046, .012, CUIR, "cuir")
s.ball((0, -.300, -.040), (.056, .040, .098), CUIR2, "cuir", k=.025).ball((0, -.290, -.118), (.040, .036, .036), CUIR2, "cuir", k=.02).box((0, -.332, -.035), (.052, .010, .100), (.30, .20, .16), "cuir", r=.008).box((0, -.235, -.050), (.022, .012, .010), LAITON, "metal", r=.004)
P["raty_jambe"] = (s, dict(tris=460, px=256, res=130))

if __name__ == "__main__": build_kit("raty", P, 1024)
