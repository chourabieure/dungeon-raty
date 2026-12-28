class_name CaveDecor
extends RefCounted
## Matériau de roche par strate + semis d'objets décoratifs (MultiMesh par chunk).

## Par strate : [mesh du kit, densité par m² de sol, échelle min, échelle max, où]
const SCATTER := [
	[["caillou_a", 0.30, 0.4, 1.1, "sol"], ["caillou_b", 0.22, 0.4, 1.0, "sol"], ["stalagmite", 0.05, 0.5, 1.0, "sol"], ["stalactite", 0.12, 0.6, 1.9, "plafond"], ["champi_a", 0.05, 0.5, 1.2, "sol"]],
	[["caillou_a", 0.15, 0.4, 1.0, "sol"], ["champi_a", 0.35, 0.5, 1.9, "sol"], ["champi_b", 0.18, 0.6, 1.8, "sol"], ["stalactite", 0.06, 0.6, 1.6, "plafond"], ["fougere", 0.25, 0.7, 1.4, "sol"]],
	[["caillou_a", 0.22, 0.4, 1.0, "sol"], ["os", 0.14, 0.7, 1.2, "sol"], ["crane", 0.06, 0.8, 1.2, "sol"], ["stalagmite", 0.07, 0.5, 1.2, "sol"], ["stalactite", 0.10, 0.6, 1.8, "plafond"]],
	[["cristal", 0.16, 0.4, 1.6, "tout"], ["caillou_b", 0.20, 0.4, 1.0, "sol"], ["stalactite", 0.12, 0.6, 1.8, "plafond"]],
	[["caillou_a", 0.30, 0.4, 1.3, "sol"], ["caillou_b", 0.25, 0.4, 1.2, "sol"], ["stalagmite", 0.12, 0.5, 1.3, "sol"], ["stalactite", 0.08, 0.6, 1.4, "plafond"]],
]

static var _meshes := {}


static func rock_material(index: int) -> ShaderMaterial:
	var rock: String = Db.STRATA[index].rock
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/rock.gdshader")
	for part: String in ["mur", "sol"]:
		for t: String in ["a", "n"]:
			var path := "res://assets/textures/%s_%s_%s.webp" % [rock, part, t]
			if not ResourceLoader.exists(path):
				path = "res://assets/textures/humide_%s_%s.webp" % [part, t]
			if ResourceLoader.exists(path):
				m.set_shader_parameter("%s_%s" % [part, t], load(path))
	m.set_shader_parameter("glow", Db.STRATA[index].glow)
	return m


## À appeler sur le thread principal avant tout semis : les ressources ne se chargent pas depuis les threads de génération.
static func prepare(index: int) -> void:
	for s: Array in SCATTER[index]:
		_meshes[s[0]] = Assets.mesh("grotte", s[0])


## Positions seules : {nom du mesh: [Transform3D]}. Séparé de scatter() car MultiMesh ne stocke rien sans affichage.
static func place(layout: CaveLayout, key: Vector3i, m: Dictionary, scale: float, digs: Array) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	var base := hash(key) ^ layout.seed_value
	var idx: PackedInt32Array = m.indices
	var verts: PackedVector3Array = m.verts
	var normals: PackedVector3Array = m.normals
	var lists := {}
	var table: Array = SCATTER[layout.stratum]
	var org := Vector3(key) * CaveLayout.CHUNK
	for t in range(0, idx.size(), 6):
		var a := verts[idx[t]]
		var n := normals[idx[t]]
		# Un tirage par quad, d'après sa cellule : creuser ne redistribue pas le reste du chunk.
		rng.seed = hash([base, Vector3i((a * 2.0).floor()), Vector3i((verts[idx[t + 2]] * 2.0).floor())])
		var where := "sol" if n.y > 0.75 else ("plafond" if n.y < -0.6 else "mur")
		# Un quad de surface nets couvre ~0.25 m².
		for s: Array in table:
			if (s[4] != where and s[4] != "tout") or rng.randf() > s[1] * 0.25 * scale:
				continue
			var p := a.lerp(verts[idx[t + 2]], rng.randf())
			var dug := false
			for d: Vector4 in digs:
				if (org + p).distance_squared_to(Vector3(d.x, d.y, d.z)) < (d.w + 0.4) * (d.w + 0.4):
					dug = true
					break
			if dug:
				break
			var up := n if where == "mur" or s[4] == "tout" else (Vector3.UP if where == "sol" else Vector3.DOWN).lerp(n, 0.25).normalized()
			var side := up.cross(Vector3(0.31, 0.2, 0.93)).normalized()
			var b := Basis(side, up, side.cross(up)).rotated(up, rng.randf() * TAU)
			var k := rng.randf_range(s[2], s[3])
			if not lists.has(s[0]):
				lists[s[0]] = []
			lists[s[0]].append(Transform3D(b.scaled(Vector3.ONE * k), p - up * 0.05))
			break
	return lists


static func scatter(layout: CaveLayout, key: Vector3i, m: Dictionary, scale: float, digs: Array) -> Dictionary:
	var lists := place(layout, key, m, scale, digs)
	var out := {}
	for id: String in lists:
		var mesh: Mesh = _meshes.get(id)
		if mesh == null:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = lists[id].size()
		for i in lists[id].size():
			mm.set_instance_transform(i, lists[id][i])
		out[mesh] = mm
	return out
