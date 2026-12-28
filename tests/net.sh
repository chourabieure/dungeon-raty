#!/bin/sh
# Partie à deux sur cette machine, sans écran. Usage : tests/net.sh   (environ 40 s)
cd "$(dirname "$0")/.." || exit 1
D=$(mktemp -d); mkdir -p "$D/a" "$D/b"
jeu() { XDG_DATA_HOME="$D/$1" timeout 90 godot --headless --max-fps 60 --path . -s tests/run.gd -- net "$2" "--joueur=$3"; }
jeu a hote Hote > "$D/hote.txt" 2>&1 & H=$!
sleep 1; jeu b invite Invite > "$D/invite.txt" 2>&1; I=$?
jeu b retour Invite > "$D/retour.txt" 2>&1; R=$?
wait $H; H=$?
cat "$D/hote.txt" "$D/invite.txt" "$D/retour.txt" | grep -v "^Godot\|^$\|leaked\|cleanup (core\|still in use\|resource.cpp:8"
echo "hôte $H, invité $I, retour $R"; [ "$H$I$R" = 000 ]
