"""Écrit les .import des textures (BC compressé + mipmaps) : Godot ne le fait seul que depuis l'éditeur."""
import glob, os
R = os.path.join(os.path.dirname(__file__), "..")
for f in sorted(glob.glob(R + "/assets/textures/*.webp")):
    n = os.path.basename(f)
    if os.path.exists(f + ".import"): continue
    normal = 1 if n.startswith("kit_") and n.endswith("_n.webp") else 2
    open(f + ".import", "w").write(f'''[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://assets/textures/{n}"

[params]

compress/mode=2
compress/high_quality=false
compress/normal_map={normal}
mipmaps/generate=true
detect_3d/compress_to=0
''')
