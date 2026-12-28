#!/bin/sh
# Captures d'une partie à deux, sans carte graphique. Usage : tests/reseau_captures.sh <dossier> [atelier]
cd "$(dirname "$0")/.." || exit 1
S=reseau; [ "$2" = atelier ] && S=reseau_atelier
D=$(mktemp -d); mkdir -p "$1" "$D/a" "$D/b"
XDG_DATA_HOME="$D/a" tools/shot.sh 1600x900 --joueur=Raty $S "$1" hote > "$D/a.txt" 2>&1 &
XDG_DATA_HOME="$D/b" tools/shot.sh 1600x900 --joueur=Snik $S "$1" invite > "$D/b.txt" 2>&1
wait; grep -h "ERROR" "$D/a.txt" "$D/b.txt"; ls "$1"
