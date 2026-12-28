class_name CaveDecor
extends RefCounted
## Matériau de roche par strate + semis d'objets décoratifs (MultiMesh par chunk).

## Semis par strate : [pièce, densité par m², échelle min, échelle max, où, affinité]
## où : sol, mur, plafond, tout. affinité : "" partout, "pied" au pied des parois, "tache" par colonies, "recoin" dans les angles.
const SCATTER := [
	[["caillou_a", 0.35, 0.35, 1.0, "sol", "pied"], ["caillou_b", 0.28, 0.4, 1.0, "sol", "pied"], ["mousse", 0.30, 0.5, 1.3, "tout", "tache"], ["stalactite", 0.14, 0.6, 1.9, "plafond", ""], ["racines", 0.16, 0.7, 1.4, "plafond", "tache"], ["champi_a", 0.14, 0.5, 1.2, "sol", "tache"], ["stalagmite", 0.10, 0.5, 1.0, "sol", "pied"], ["toile", 0.30, 0.7, 1.3, "tout", "recoin"], ["fougere", 0.12, 0.6, 1.0, "sol", "pied"]],
	[["champi_a", 0.55, 0.5, 1.8, "sol", "tache"], ["mousse", 0.55, 0.6, 1.6, "tout", "tache"], ["fougere", 0.35, 0.7, 1.4, "sol", "pied"], ["polypores", 0.22, 0.6, 1.5, "mur", "tache"], ["champi_b", 0.22, 0.6, 1.6, "sol", "tache"], ["lianes", 0.13, 0.8, 1.6, "plafond", "tache"], ["caillou_a", 0.15, 0.4, 1.0, "sol", "pied"], ["vesses", 0.12, 0.5, 1.1, "sol", "pied"], ["racines", 0.12, 0.8, 1.5, "plafond", ""], ["stalactite", 0.05, 0.6, 1.6, "plafond", ""]],
	[["caillou_a", 0.28, 0.4, 1.0, "sol", "pied"], ["os", 0.22, 0.7, 1.2, "sol", "tache"], ["crane", 0.10, 0.8, 1.2, "sol", "tache"], ["stalactite", 0.12, 0.6, 1.8, "plafond", ""], ["toile", 0.45, 0.7, 1.5, "tout", "recoin"], ["stalagmite", 0.10, 0.5, 1.2, "sol", "pied"], ["racines", 0.10, 0.7, 1.3, "plafond", "tache"], ["bougies", 0.05, 0.7, 1.1, "sol", "pied"]],
	[["cristal", 0.26, 0.4, 1.6, "tout", "tache"], ["caillou_b", 0.25, 0.4, 1.0, "sol", "pied"], ["stalactite", 0.12, 0.6, 1.8, "plafond", ""], ["fleur_cristal", 0.12, 0.6, 1.2, "sol", "tache"], ["stalagmite", 0.08, 0.5, 1.2, "sol", "pied"], ["cristal", 0.10, 0.8, 1.9, "plafond", "tache"]],
	[["caillou_a", 0.35, 0.4, 1.3, "sol", "pied"], ["caillou_b", 0.28, 0.4, 1.2, "sol", "pied"], ["stalagmite", 0.14, 0.5, 1.3, "sol", "pied"], ["stalactite", 0.10, 0.6, 1.4, "plafond", ""], ["obsidienne", 0.10, 0.4, 1.0, "sol", "tache"], ["obsidienne", 0.06, 0.5, 1.1, "mur", "tache"], ["os", 0.06, 0.8, 1.2, "sol", "tache"]],
]
## Ce qui est en pierre prend la couleur de la roche de la strate. Valeurs linéaires : COLOR arrive brut dans le shader.
const STONE := ["caillou_a", "caillou_b", "stalagmite", "stalactite", "rocher", "eboulis", "stalagmite_geante", "geode", "tas_minerai"]
const STONE_TINT: Array[Color] = [Color(0.95, 0.90, 0.86), Color(0.80, 0.86, 0.66), Color(1.0, 0.86, 0.68), Color(0.50, 0.58, 0.95), Color(0.48, 0.34, 0.34)]
## Types de semis tirés par chunk : chaque type présent coûte un draw call.
const PER_CHUNK := 6

static var _meshes := {}
## Pièce -> boîtes de collision locales.
static var _boxes := {}
static var _solid_meshes := {}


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
	var ids := CavePlan.pieces(index)
	for s: Array in SCATTER[index]:
		if s[0] not in ids:
			ids.append(s[0])
	for id: String in ids:
		var kit := "grotte"
		for k: String in ["decor", "profondeurs"]:
			if Assets.has(k, id):
				kit = k
		var m := Assets.mesh(kit, id)
		_meshes[id] = m
		if id in CavePlan.SOLID:
			var b := m.get_aabb()
			_boxes[id] = [AABB(b.position + b.size * Vector3(0.09, 0, 0.09), b.size * Vector3(0.82, 0.94, 0.82))]
			_solid_meshes[m] = true
			if id == "etai":
				# Un portique : seuls les deux poteaux arrêtent, on passe dessous.
				_boxes[id] = [AABB(Vector3(-1.15, 0, -0.1), Vector3(0.2, 2.1, 0.2)), AABB(Vector3(0.95, 0, -0.1), Vector3(0.2, 2.1, 0.2))]


## Gros accessoire : porte une ombre et reste visible jusqu'au fond de la grotte.
static func is_big(m: Mesh) -> bool:
	return _solid_meshes.has(m)


## Distance d'affichage. Une toile est trop fine pour être dessinée de loin : elle scintillerait.
static func reach(m: Mesh) -> float:
	return 48.0 if is_big(m) else (13.0 if m == _meshes.get("toile") else 26.0)


static func _dug(p: Vector3, digs: Array) -> bool:
	for d: Vector4 in digs:
		if p.distance_squared_to(Vector3(d.x, d.y, d.z)) < (d.w + 0.4) * (d.w + 0.4):
			return true
	return false


## Boîtes de collision des gros accessoires d'un chunk, en triangles relatifs au chunk. Indépendant de la qualité graphique.
static func solids(layout: CaveLayout, key: Vector3i, digs: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	var org := Vector3(key) * CaveLayout.CHUNK
	for e: Array in CavePlan.of(layout).at(key):
		var t: Transform3D = e[1]
		if not _boxes.has(e[0]) or _dug(t.origin, digs):
			continue
		for b: AABB in _boxes[e[0]]:
			var c := PackedVector3Array()
			for i in 8:
				c.append(t * b.get_endpoint(i) - org)
			# Sens horaire vu de dehors, comme la roche. get_endpoint : bit 2 = x, bit 1 = y, bit 0 = z.
			for q: Array in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
				for j: int in [0, 2, 1, 0, 3, 2]:
					out.append(c[q[j]])
	return out


## Colonies : bruit lisse propre à chaque ligne du semis.
static func _patch(p: Vector3, i: int) -> float:
	return sin(p.x * 0.83 + i * 2.1 + sin(p.z * 0.61 + i)) * sin(p.z * 0.77 + i * 1.3 + sin(p.y * 0.9 + p.x * 0.35))


## Positions seules : {pièce: [Transform3D]}. Séparé de scatter() car MultiMesh ne stocke rien sans affichage.
static func place(layout: CaveLayout, key: Vector3i, m: Dictionary, scale: float, digs: Array) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	var base := hash(key) ^ layout.seed_value
	var idx: PackedInt32Array = m.indices
	var verts: PackedVector3Array = m.verts
	var normals: PackedVector3Array = m.normals
	var lists := {}
	var org := Vector3(key) * CaveLayout.CHUNK
	var plan := CavePlan.of(layout)
	for e: Array in plan.at(key):
		if not _dug(e[1].origin, digs):
			if not lists.has(e[0]):
				lists[e[0]] = []
			lists[e[0]].append(Transform3D(e[1].basis, e[1].origin - org))
	# Tirage des types présents dans ce chunk ; l'indice d'origine reste attaché à la ligne pour les colonies.
	var table := []
	for i in SCATTER[layout.stratum].size():
		table.append([i, SCATTER[layout.stratum][i]])
	rng.seed = hash([base, 17])
	while table.size() > PER_CHUNK:
		# Les deux premières lignes sont la base de la strate : toujours là.
		table.remove_at(rng.randi_range(2, table.size() - 1))
	for t in range(0, idx.size(), 6):
		var a := verts[idx[t]]
		var n := normals[idx[t]]
		# Un tirage par quad, d'après sa cellule : creuser ne redistribue pas le reste du chunk.
		rng.seed = hash([base, Vector3i((a * 2.0).floor()), Vector3i((verts[idx[t + 2]] * 2.0).floor())])
		var where := "sol" if n.y > 0.75 else ("plafond" if n.y < -0.6 else "mur")
		# Distance libre devant le quad, mesurée une seule fois et seulement si quelqu'un la demande.
		var room := -1.0
		# Un quad de surface nets couvre ~0.25 m².
		for row: Array in table:
			var s: Array = row[1]
			var dice := rng.randf()
			if s[4] != where and s[4] != "tout":
				continue
			var odds: float = s[1] * 0.25 * scale
			# Le facteur maximal des affinités est 3 : on écarte l'essentiel des quads sans rien calculer.
			if dice > odds * 3.0:
				continue
			var p := a.lerp(verts[idx[t + 2]], rng.randf())
			var w := org + p
			var big := 1.0
			if s[5] == "tache":
				odds *= 3.0 * smoothstep(0.12, 0.45, _patch(w, row[0]))
			elif s[5] != "":
				if room < 0.0:
					room = maxf(0.0, -layout.sample(w + n * 0.9))
				if s[5] == "pied":
					# Les pierres roulent et s'arrêtent contre la paroi : plus nombreuses et plus grosses au bord.
					odds *= lerpf(2.6, 0.45, smoothstep(0.25, 1.1, room))
					big = lerpf(1.35, 0.7, smoothstep(0.25, 1.1, room))
				else:
					odds *= 3.0 if room < 0.40 else 0.0
			if dice > odds:
				continue
			if _dug(w, digs) or plan.covers(w, 0.12):
				break
			var up := n if where == "mur" or s[4] == "tout" else (Vector3.UP if where == "sol" else Vector3.DOWN).lerp(n, 0.25).normalized()
			var side := up.cross(Vector3(0.31, 0.2, 0.93)).normalized()
			var b := Basis(side, up, side.cross(up))
			if where == "mur" and s[0] == "polypores":
				# Les étagères poussent à l'horizontale : +Z de la pièce pointe vers le haut.
				side = up.cross(Vector3.UP).normalized()
				b = Basis(side, up, side.cross(up))
			else:
				b = b.rotated(up, rng.randf() * TAU)
			var k := rng.randf_range(s[2], s[3]) * big
			if not lists.has(s[0]):
				lists[s[0]] = []
			lists[s[0]].append(Transform3D(b.scaled(Vector3.ONE * k), p - up * 0.05 * k))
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
		mm.use_colors = true
		mm.mesh = mesh
		var tint := STONE_TINT[layout.stratum] if id in STONE else Color.WHITE
		mm.instance_count = lists[id].size()
		for i in lists[id].size():
			var t: Transform3D = lists[id][i]
			mm.set_instance_transform(i, t)
			# Nuance propre à chaque exemplaire, tirée de sa position.
			var v := 0.88 + 0.16 * absf(sin(t.origin.x * 12.7 + t.origin.z * 31.1))
			var warm := 0.05 * sin(t.origin.z * 17.3 + t.origin.y * 9.1)
			mm.set_instance_color(i, Color(tint.r * v * (1.0 + warm), tint.g * v, tint.b * v * (1.0 - warm)))
		out[mesh] = mm
	return out
