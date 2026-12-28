# Dungeon Raty

Un gobelin forgeron, une cave, et beaucoup trop de grotte en dessous. Godot 4.8, vue à la première personne, clavier/souris ou manette.

```
git clone https://github.com/chourabieure/dungeon-raty.git
cd dungeon-raty
godot --path . --import   # la première fois, et après un pull qui touche aux assets
godot --path .
```

Qualité au lancement : `godot --path . -- --quality=N` (0 Patate, 1 Moyen, 2 Haut, 3 Ultra), ou dans Réglages.

## Où est quoi

| Dossier | Contenu |
|---|---|
| `src/core` | état et sauvegarde, événements, commandes, réglages, sons |
| `src/data/db.gd` | métaux, recettes, créatures, strates, améliorations |
| `src/player`, `src/mobs` | gobelin et créatures |
| `src/cave` | génération, découpage en chunks, minage, camps |
| `src/hub`, `src/ui` | forge, boutique, menus, HUD |
| `src/fx`, `shaders` | effets, budget de lumières, rendu dessiné |
| `tools/blender` | scripts qui sculptent et cuisent les modèles |

## Tests

```
godot --headless --path . -s tests/check.gd
godot --headless --fixed-fps 60 --path . -s tests/run.gd -- loop
```
