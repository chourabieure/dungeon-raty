#!/bin/sh
# Capture sans écran ni GPU (lavapipe). Usage : tools/shot.sh <LxH> <args de tests/shot.gd>
cd "$(dirname "$0")/.." || exit 1
R=$1; shift
exec xvfb-run -a -s "-screen 0 1920x1080x24" timeout "${T:-110}" godot --path . --resolution "$R" --audio-driver Dummy -s tests/shot.gd -- "$@"
