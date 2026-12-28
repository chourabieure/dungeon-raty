"""Dessine assets/ui/*.webp, les illustrations du carnet. Python 3 + numpy, scipy, Pillow, fonttools, brotli.
  tools/shot.sh 320x180 --quality=2 pieces /tmp/p rat,chauve_souris,slime,squelette,zombie   # créatures, rendues par le jeu
  PIECES=/tmp/p python3 tools/illustrations.py [noms...]
"""
import os, sys
from multiprocessing import Pool
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "carnet"))
import decor
from encre import Dessin
from objets import OBJETS, FORGE, METAUX, minerai

S = os.path.join(decor.R, "assets", "ui")
BETES = ["rat", "chauve_souris", "slime", "squelette", "zombie"]
# Rendues par le jeu comme les créatures : ressources de chantier, gemmes, plans de l'atelier.
RENDUS = ["pierre", "argile", "charbon", "quartz", "resine", "sel", "soufre", "obsidienne", "cristal", "truffe", "brique", "bois", "planche", "fibre", "toile", "dalle", "verre", "miel", "grand_os",
          "rubis", "saphir", "emeraude", "diamant"] + ["plan_" + p for p in (
              "forge etabli coffre perso feu comptoir tonneau scierie taille four_briques metier cuisine verrerie sertissage etal vitrine provisions grande_enseigne lampadaire tente banc table tapis pot_champi statue route_1 route_2 route_3").split()]
SCENES = {"livre_cuir": decor.cuir, "livre_pages": decor.pages, "onglet": decor.onglet, "ruban": decor.ruban, "case": decor.case_,
          "case_choix": lambda: decor.case_(True), "pinceau": decor.pinceau, "titre": decor.titre,
          "jauge": decor.jauge, "etiquette": decor.etiquette, "cible": decor.cible}
IMPORT = '''[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://assets/ui/%s.webp"

[params]

compress/mode=0
mipmaps/generate=true
process/fix_alpha_border=true
detect_3d/compress_to=0
'''


def ecrit(nom, im, q=88):
    im.save("%s/%s.webp" % (S, nom), quality=q, method=6)
    if not os.path.exists("%s/%s.webp.import" % (S, nom)):
        open("%s/%s.webp.import" % (S, nom), "w").write(IMPORT % nom)


def tache(nom):
    g = sum(map(ord, nom))
    if nom in SCENES:
        ecrit(nom, SCENES[nom]())
    elif nom.startswith("strate_"):
        ecrit(nom, decor.strate(int(nom[-1])))
    elif nom in FORGE:
        for m in METAUX:
            d = Dessin(g)
            FORGE[nom](d, m)
            ecrit("%s_%s" % (nom, m), d.sortie())
        ecrit(nom + "_ombre", d.ombre())
    elif nom == "minerai":
        for m in METAUX:
            d = Dessin(g)
            minerai(d, m)
            ecrit(m, d.sortie())
            ecrit(m + "_ombre", d.ombre())
    else:
        if nom in BETES + RENDUS:
            d = decor.creature(nom)
        else:
            d = Dessin(g)
            OBJETS[nom](d)
        ecrit(nom, d.sortie(512 if nom in BETES + ["raty"] else 384))
        ecrit(nom + "_ombre", d.ombre())
    return nom


if __name__ == "__main__":
    os.makedirs(S, exist_ok=True)
    tout = list(SCENES) + ["strate_%d" % i for i in range(5)] + list(FORGE) + ["minerai"] + BETES + RENDUS + list(OBJETS)
    with Pool(4) as p:
        for n in p.imap_unordered(tache, sys.argv[1:] or tout):
            print(n, flush=True)
