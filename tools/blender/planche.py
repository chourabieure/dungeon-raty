"""Planche contact d'un kit : python3 tools/blender/planche.py <kit> <sortie.png>"""
import sys, os, math; sys.path.insert(0, os.path.dirname(__file__))
import bpy
from sculpt import reset, ROOT
kit, out = sys.argv[1:3]
sc = reset(); bpy.ops.import_scene.gltf(filepath=f"{ROOT}/assets/models/{kit}.glb")
m = bpy.data.materials.new("k"); m.use_nodes = True; nt = m.node_tree; b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
def tex(s, nc=True):
    p = f"{ROOT}/assets/textures/kit_{kit}_{s}.webp"
    if not os.path.exists(p): return None
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(p); t.image.colorspace_settings.name = "Non-Color" if nc else "sRGB"; return t
nt.links.new(tex("a", False).outputs[0], b.inputs["Base Color"]); o = tex("orm"); sp = nt.nodes.new("ShaderNodeSeparateColor"); nt.links.new(o.outputs[0], sp.inputs[0]); nt.links.new(sp.outputs[1], b.inputs["Roughness"]); nt.links.new(sp.outputs[2], b.inputs["Metallic"])
n = tex("n"); nm = nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(n.outputs[0], nm.inputs["Color"]); nt.links.new(nm.outputs[0], b.inputs["Normal"])
e = tex("e", False)
if e: nt.links.new(e.outputs[0], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = 1.5
obs = [o for o in bpy.data.objects if o.type == "MESH"]; cols = math.ceil(math.sqrt(len(obs) * 1.7)); rows = math.ceil(len(obs) / cols)
for i, ob in enumerate(sorted(obs, key=lambda o: o.name)):
    ob.data.materials.clear(); ob.data.materials.append(m); d = max(ob.dimensions); k = .85 / d
    bb = [ob.matrix_world @ __import__("mathutils").Vector(c) for c in ob.bound_box]; c = sum(bb, __import__("mathutils").Vector()) / 8
    ob.rotation_mode = "XYZ"; piv = bpy.data.objects.new("p", None); bpy.context.collection.objects.link(piv)
    ob.location = -c; ob.parent = piv; piv.scale = (k,) * 3; piv.rotation_euler = (math.radians(18), 0, math.radians(180 + 30)); piv.location = (i % cols, 0, -(i // cols)); print(i, ob.name)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); bpy.context.collection.objects.link(cam); cam.data.type = "ORTHO"; cam.data.ortho_scale = cols; cam.location = ((cols - 1) / 2, -10, -(rows - 1) / 2); cam.rotation_euler = (math.pi / 2, 0, 0); sc.camera = cam
for r, en in (((50, 0, 30), 3.5), ((70, 0, -60), 1.2)):
    l = bpy.data.objects.new("l", bpy.data.lights.new("l", "SUN")); l.data.energy = en; l.rotation_euler = [math.radians(x) for x in r]; bpy.context.collection.objects.link(l)
sc.world.use_nodes = True; sc.world.node_tree.nodes["Background"].inputs[0].default_value = (.25, .27, .32, 1); sc.world.node_tree.nodes["Background"].inputs[1].default_value = .8
sc.view_settings.view_transform = "Standard"; sc.cycles.samples = 12; sc.render.resolution_x = 190 * cols; sc.render.resolution_y = 190 * rows; sc.render.filepath = out; bpy.ops.render.render(write_still=True)
