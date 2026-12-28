#!/bin/sh
# Quatre joueurs, 80 à 110 ms de délai, 3 % de pertes, une coupure. Usage : tests/net4.sh   (moins d'une minute)
cd "$(dirname "$0")/.." || exit 1
D=$(mktemp -d); python3 tests/lent.py 80 30 3 & L=$!
jeu() { mkdir -p "$D/$1"; XDG_DATA_HOME="$D/$1" timeout 90 godot --headless --max-fps 60 --path . -s tests/run.gd -- net4 "$1" "--joueur=$1" > "$D/$1.txt" 2>&1; }
jeu hote & P=$!
sleep 2; jeu e2 & jeu e3 & jeu e4 &
sleep 6; jeu e5 &
wait $P; sleep 1; kill $L
cat "$D"/*.txt | grep -v "^Godot\|^$\|leaked\|cleanup (core\|still in use\|resource.cpp:8"
