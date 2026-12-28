# Dungeon Raty

Un gobelin forgeron, un camp dans la roche, et beaucoup trop de grotte en dessous. Godot 4.8, vue à la première personne, clavier/souris ou manette.

```
git clone https://github.com/chourabieure/dungeon-raty.git
cd dungeon-raty
godot --path . --import   # la première fois, et après un pull qui touche aux assets
godot --path .
```

Qualité au lancement : `godot --path . -- --quality=N` (0 Patate, 1 Moyen, 2 Haut, 3 Ultra), ou dans Réglages.

## Jouer à plusieurs

Écran titre, **Jouer à plusieurs**. Quatre gobelins au plus, même version du jeu pour tous (`git pull` des deux côtés).

- **Héberger** : choisis un monde, il est sauvegardé sur ton ordinateur. On peut aussi ouvrir une partie déjà lancée : Pause, « Inviter des amis ».
- **Rejoindre** : sur le même réseau, la partie apparaît toute seule dans la liste. Sinon, tape l'adresse IP de l'hôte.
- **Par Internet** : l'hôte choisit « Ouvrir à Internet » (sa box doit accepter l'UPnP) ou redirige lui-même le port **UDP 24680**.

En commun : l'atelier, la caisse, la réserve, la vitrine, la grotte. À chacun : sac, provisions, équipement, carnet et coffre personnel, retrouvés en revenant.

Pour essayer seul avec deux fenêtres : `godot --path . -- --joueur=Snik` pour la deuxième, puis rejoindre `127.0.0.1`.

## Agrandir l'atelier

Tout part d'un camp dans une petite caverne. **À la pioche**, on ouvre la roche case par case ; les veines qui affleurent disent où creuser. **R** (ou la touche « objet » de la manette) ouvre le carnet de chantier : plans à bâtir, routes à tracer, déplacer, améliorer, démonter.

- Trois routes mènent à la surface, une seule est ouverte au départ. Un bon sol et des lanternes amènent plus d'aventuriers, plus vite.
- Les postes transforment les matériaux de la grotte : scierie, taille de pierre, four à briques, métier à tisser, verrerie, sertissage, cuisine.
- La boutique s'ouvre au comptoir. Chaque étal ajoute deux places.

## Où est quoi

| Dossier | Contenu |
|---|---|
| `src/core` | état et sauvegarde, événements, commandes, réglages, sons |
| `src/net` | parties à plusieurs : connexion (`net.gd`), état du monde partagé (`shared.gd`) |
| `src/data/db.gd` | métaux, recettes, créatures, strates, améliorations, gisements, plans de l'atelier |
| `src/player`, `src/mobs` | gobelin et créatures |
| `src/cave` | génération, découpage en chunks, minage, camps |
| `src/hub` | atelier : règles du chantier (`chantier.gd`, sans scène), roche, meubles, construction, boutique |
| `src/ui` | menus, HUD |
| `src/fx`, `shaders` | effets, budget de lumières, rendu dessiné |
| `tools/blender` | scripts qui sculptent et cuisent les modèles |
| `tools/carnet` | dessin des menus et vignettes, lancé par `tools/illustrations.py` vers `assets/ui` |

## Tests

```
godot --headless --path . -s tests/check.gd
godot --headless --fixed-fps 60 --path . -s tests/run.gd -- loop
godot --headless --fixed-fps 60 --path . -s tests/run.gd -- menus
tests/net.sh    # deux jeux reliés entre eux : hôte, invité, puis retour de l'invité
tests/net.sh atelier   # creuser, bâtir et tenir la boutique à deux, un joueur part en pleine journée
tests/net4.sh   # quatre joueurs sur une connexion lente, avec une coupure
godot --headless --fixed-fps 60 --path . -s tests/run.gd -- plan     # décors : posés au sol, grotte toujours traversable
godot --path . -s tests/shot.gd -- scintille 0 /un/dossier 6            # surfaces confondues et objets qui surgissent, strate 0
godot --headless --path . -s tests/run.gd -- chantier                    # règles de l'atelier
```

## Performances

**F3** en jeu affiche images par seconde, temps GPU, draw calls et chunks. Pour un relevé complet et comparable (environ une minute, ne pas toucher à la fenêtre) :

```
godot --path . -s tests/perf.gd
```

Le rapport est copié dans le presse-papiers. Il rejoue toujours le même trajet, compare les 4 qualités, puis coupe chaque effet un par un pour montrer ce qu'il coûte.
