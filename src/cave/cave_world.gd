class_name CaveWorld
extends Node3D
## Streaming de la grotte. Rôle : générer, afficher, masquer et creuser les chunks autour du joueur.
##
## 1. Génération + maillage + décor sur WorkerThreadPool (le thread principal ne fait que brancher le résultat).
## 2. Visibilité par graphe de chunks : on parcourt l'air depuis la caméra, tout ce qui est derrière la roche
##    est masqué avant même le frustum culling : roche, semis, mais aussi filons, torches et étais de la scène.
## 3. Collisions seulement à proximité, préparées sur les threads et branchées une par une, les plus proches d'abord.
## 4. Budget en µs par image pour tout ce qui se branche sur le thread principal.

signal ready_around

const MAX_JOBS := 4
const APPLY_BUDGET_US := 2500
const COLLIDE_RANGE := 2
## Coins de la boîte qui contient n'importe quel monstre, ombre portée proche comprise.
const MOB_REACH: Array[Vector3] = [Vector3(-2, -1, -2), Vector3(2, -1, -2), Vector3(-2, -1, 2), Vector3(2, -1, 2), Vector3(-2, 3, -2), Vector3(2, 3, -2), Vector3(-2, 3, 2), Vector3(2, 3, 2)]

class Chunk:
	var key: Vector3i
	## Nombre de coups de pioche pris en compte dans ce maillage.
	var version := 0
	var density: PackedFloat32Array
	var conn: PackedByteArray
	var node: Node3D
	var mesh: MeshInstance3D
	var decor: Array[MultiMeshInstance3D] = []
	var body: StaticBody3D
	## Forme de collision prête à brancher ; null = rien de solide dans ce chunk.
	var shape: ConcavePolygonShape3D

class Job:
	var key: Vector3i
	var version: int
	var density: PackedFloat32Array
	var conn: PackedByteArray
	var mesh: ArrayMesh
	var shape: ConcavePolygonShape3D
	var decor := {}
	var gen_us := 0

var layout: CaveLayout
var chunks := {}
var focus := Vector3.ZERO
var material: Material
var flow := FlowField.new()
var stats := {"visible": 0, "loaded": 0, "gen_us": 0, "jobs": 0, "applied": 0}

var _digs := {}
## Chunks de roche pleine ouverts par le joueur. Gardés ici : `layout` est lu par les threads, on n'y écrit jamais.
var _opened := {}
var _versions := {}
var _pending := {}
var _tasks := {}
var _queue: Array[Vector3i] = []
var _done: Array[Job] = []
var _mutex := Mutex.new()
var _focus_chunk := Vector3i(9999, 0, 0)
var _vis_dirty := true
var _announced := false
var _view := 5
var _decor_scale := 1.0
var _flow_task := -1
var _flow_next: FlowField
var _flow_cd := 0.0
var _flow_cell := Vector3i(9999, 0, 0)
## Chunks à portée qui attendent leur corps physique.
var _bodies: Array[Vector3i] = []
## Accessoires fixes de la scène : [noeud, premier chunk touché, dernier chunk touché].
var _props: Array[Array] = []
var _props_found := false


func setup(index: int, seed_value: int) -> void:
	layout = CaveLayout.new(index, seed_value)
	focus = layout.start
	add_to_group("grotte_monde")
	material = CaveDecor.rock_material(index)
	CaveDecor.prepare(index)
	_read_settings()
	Events.settings_changed.connect(_read_settings)


func _read_settings() -> void:
	_view = Settings.preset().view
	_decor_scale = Settings.preset().decor
	_focus_chunk = Vector3i(9999, 0, 0)


func _exit_tree() -> void:
	for k: Vector3i in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[k])
	if _flow_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_flow_task)


func _process(delta: float) -> void:
	if layout == null:
		return
	var c := CaveLayout.chunk_of(focus)
	var t := Time.get_ticks_usec()
	if c != _focus_chunk:
		_focus_chunk = c
		_vis_dirty = true
		_restream()
	_pump_jobs()
	_apply_done(t)
	_attach_bodies(t)
	if _vis_dirty:
		_vis_dirty = false
		_update_visibility()
	_cull_mobs()
	_update_flow(delta)


func _restream() -> void:
	_queue.clear()
	var vy := mini(_view, 3)
	for k: Vector3i in layout.by_chunk.keys() + _opened.keys():
		var d := k - _focus_chunk
		if absi(d.x) <= _view and absi(d.z) <= _view and absi(d.y) <= vy and not chunks.has(k) and not _pending.has(k):
			_queue.append(k)
	var f := _focus_chunk
	_queue.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return (a - f).length_squared() > (b - f).length_squared())
	for k: Vector3i in chunks.keys():
		var d := k - _focus_chunk
		if absi(d.x) > _view + 1 or absi(d.z) > _view + 1 or absi(d.y) > vy + 1:
			chunks[k].node.queue_free()
			chunks.erase(k)
		else:
			_update_collision(chunks[k])
			# Creusé pendant qu'on regardait ailleurs : la file vient d'être vidée, on le remet dedans.
			if chunks[k].version != _versions.get(k, 0) and not _pending.has(k):
				_queue.append(k)


func _pump_jobs() -> void:
	for k: Vector3i in _tasks.keys():
		if WorkerThreadPool.is_task_completed(_tasks[k]):
			WorkerThreadPool.wait_for_task_completion(_tasks[k])
			_tasks.erase(k)
	while _tasks.size() < MAX_JOBS and not _queue.is_empty():
		var k: Vector3i = _queue.pop_back()
		if not _tasks.has(k):
			_start(k, false)
	stats.jobs = _tasks.size()


func _start(k: Vector3i, urgent: bool) -> void:
	_pending[k] = true
	var job := Job.new()
	job.key = k
	job.version = _versions.get(k, 0)
	var digs: Array = _digs.get(k, []).duplicate()
	_tasks[k] = WorkerThreadPool.add_task(_work.bind(job, digs), urgent, "chunk")


## Thread : ne touche qu'à `layout` (lecture seule) et à son propre `job`.
func _work(job: Job, digs: Array) -> void:
	var t := Time.get_ticks_usec()
	job.density = layout.density_block(job.key, layout.make_noise(), digs)
	var m := ChunkMesher.build(job.density)
	job.conn = ChunkMesher.connectivity(job.density)
	if not m.indices.is_empty():
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = m.verts
		arr[Mesh.ARRAY_NORMAL] = m.normals
		arr[Mesh.ARRAY_COLOR] = m.colors
		arr[Mesh.ARRAY_INDEX] = m.indices
		job.mesh = ArrayMesh.new()
		job.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	# Les gros accessoires se fondent dans la collision de la roche : aucun corps physique de plus.
	var faces: PackedVector3Array = m.faces
	faces.append_array(CaveDecor.solids(layout, job.key, digs))
	if not faces.is_empty():
		job.shape = ConcavePolygonShape3D.new()
		job.shape.set_faces(faces)
	job.decor = CaveDecor.scatter(layout, job.key, m, _decor_scale, digs)
	job.gen_us = Time.get_ticks_usec() - t
	_mutex.lock()
	_done.append(job)
	_mutex.unlock()


func _apply_done(t: int) -> void:
	while Time.get_ticks_usec() - t < APPLY_BUDGET_US:
		_mutex.lock()
		var job: Job = _done.pop_front() if not _done.is_empty() else null
		_mutex.unlock()
		if job == null:
			break
		_pending.erase(job.key)
		if job.version != _versions.get(job.key, 0):
			# Creusé pendant le calcul : résultat périmé.
			_queue.append(job.key)
			continue
		_apply(job)
	if not _announced and _queue.is_empty() and _pending.is_empty():
		_announced = true
		_vis_dirty = true
		ready_around.emit()


func _apply(job: Job) -> void:
	var ch: Chunk = chunks.get(job.key)
	if ch == null:
		ch = Chunk.new()
		ch.key = job.key
		ch.node = Node3D.new()
		ch.node.position = Vector3(job.key) * CaveLayout.CHUNK
		ch.node.visible = false
		add_child(ch.node)
		ch.mesh = MeshInstance3D.new()
		ch.mesh.material_override = material
		ch.mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		ch.node.add_child(ch.mesh)
		chunks[job.key] = ch
	ch.version = job.version
	ch.density = job.density
	ch.conn = job.conn
	ch.shape = job.shape
	ch.mesh.mesh = job.mesh
	for d in ch.decor:
		d.queue_free()
	ch.decor.clear()
	for mesh: Mesh in job.decor:
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = job.decor[mesh]
		var big := CaveDecor.is_big(mesh)
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if big else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = CaveDecor.reach(mesh)
		mmi.visibility_range_end_margin = 3.0
		ch.node.add_child(mmi)
		ch.decor.append(mmi)
	_update_collision(ch, true)
	stats.gen_us = lerpf(stats.gen_us, job.gen_us, 0.1) if stats.gen_us else job.gen_us
	stats.applied += 1
	_vis_dirty = true


func _update_collision(ch: Chunk, rebuild := false) -> void:
	var near := _collides(ch.key) and ch.shape != null
	if rebuild and ch.body and near:
		# Creusé sous les pieds du joueur : remplacement immédiat, jamais une image sans sol.
		_body(ch)
	elif ch.body and not near:
		ch.body.queue_free()
		ch.body = null
	elif near and ch.body == null and not _bodies.has(ch.key):
		_bodies.append(ch.key)


func _collides(k: Vector3i) -> bool:
	var d := k - _focus_chunk
	return maxi(absi(d.x), maxi(absi(d.y), absi(d.z))) <= COLLIDE_RANGE


## Un corps par image, davantage autour du joueur : franchir une frontière de chunk ne fait plus d'à-coup.
func _attach_bodies(t: int) -> void:
	if _bodies.is_empty():
		return
	var f := _focus_chunk
	_bodies.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return (a - f).length_squared() > (b - f).length_squared())
	while not _bodies.is_empty():
		var k: Vector3i = _bodies.pop_back()
		var ch: Chunk = chunks.get(k)
		if ch and ch.body == null and ch.shape and _collides(k):
			_body(ch)
			# Le voisinage immédiat est urgent ; plus loin, un seul par image suffit largement.
			if (k - f).length_squared() > 3 or Time.get_ticks_usec() - t > APPLY_BUDGET_US:
				break


func _body(ch: Chunk) -> void:
	if ch.body:
		ch.body.queue_free()
	var col := CollisionShape3D.new()
	col.shape = ch.shape
	ch.body = StaticBody3D.new()
	ch.body.collision_layer = 1
	ch.body.collision_mask = 0
	ch.body.add_to_group("roche")
	ch.body.add_child(col)
	ch.node.add_child(ch.body)


## Parcours du graphe des chunks depuis la caméra, sans jamais revenir en arrière.
## Un chunk peut être atteint par plusieurs faces : chacune ouvre d'autres sorties, donc on marque le couple chunk + face.
func _update_visibility() -> void:
	var seen := {_focus_chunk: 63}
	var keys: Array[Vector3i] = [_focus_chunk]
	var from := PackedInt32Array([-1])
	var ban := PackedInt32Array([0])
	var head := 0
	while head < keys.size():
		var k := keys[head]
		var ch: Chunk = chunks.get(k)
		var face := from[head]
		var banned := ban[head]
		head += 1
		if ch == null:
			continue
		var exits := (63 if face < 0 else int(ch.conn[face])) & ~banned
		if exits == 0:
			continue
		for f in 6:
			if exits & (1 << f) == 0:
				continue
			var n := k + ChunkMesher.DIRS[f]
			var bit := 1 << (f ^ 1)
			var had: int = seen.get(n, 0)
			if had & bit == 0:
				seen[n] = had | bit
				keys.append(n)
				from.append(f ^ 1)
				ban.append(banned | bit)
	var shown := 0
	for k: Vector3i in chunks:
		var ch: Chunk = chunks[k]
		var v := seen.has(k)
		if ch.node.visible != v:
			ch.node.visible = v
		if v and ch.mesh.mesh:
			shown += 1
	stats.visible = shown
	stats.loaded = chunks.size()
	_cull_props(seen)


## Les accessoires posés par la scène (filons, torches, étais, champignons lumineux) suivent la visibilité des chunks qu'ils touchent.
func _find_props() -> void:
	_props_found = true
	for n: Node in get_parent().get_children():
		if not n is Node3D or n is CaveWorld or not (n is MeshInstance3D or n.is_in_group("filon")):
			continue
		var box := AABB()
		var parts: Array[Node] = n.find_children("*", "VisualInstance3D", true, false)
		if n is VisualInstance3D:
			parts.append(n)
		for p: VisualInstance3D in parts:
			var b := p.global_transform * p.get_aabb()
			box = b if box.size == Vector3.ZERO else box.merge(b)
		box = box.grow(0.3)
		_props.append([n, CaveLayout.chunk_of(box.position), CaveLayout.chunk_of(box.end)])


func _cull_props(seen: Dictionary) -> void:
	if not _announced:
		return
	if not _props_found:
		_find_props()
	for i in range(_props.size() - 1, -1, -1):
		var e := _props[i]
		if not is_instance_valid(e[0]):
			_props.remove_at(i)
			continue
		var lo: Vector3i = e[1]
		var hi: Vector3i = e[2]
		var v := false
		for z in range(lo.z, hi.z + 1):
			for y in range(lo.y, hi.y + 1):
				for x in range(lo.x, hi.x + 1):
					v = v or seen.has(Vector3i(x, y, z))
		(e[0] as Node3D).visible = v


## Un monstre éveillé derrière la roche continue de vivre, mais n'est plus dessiné. Il réapparaît dès qu'il touche un chunk visible.
func _cull_mobs() -> void:
	if not _announced:
		return
	for m: Node3D in get_tree().get_nodes_in_group("monstre_actif"):
		var p := m.global_position
		var v := false
		for o: Vector3 in MOB_REACH:
			v = v or is_seen(p + o)
		if m.visible != v:
			m.visible = v


func is_seen(p: Vector3) -> bool:
	var ch: Chunk = chunks.get(CaveLayout.chunk_of(p))
	return ch != null and ch.node.visible


func is_loaded(p: Vector3) -> bool:
	var ch: Chunk = chunks.get(CaveLayout.chunk_of(p))
	return ch != null and (ch.body != null or ch.shape == null)


## Creuse une sphère. Seuls les chunks touchés et à portée sont recalculés : un autre joueur peut creuser très loin d'ici.
## Appliqué quand l'hôte l'annonce ; pour creuser depuis le jeu, passer par PlaceState.dig.
func dig(p: Vector3, r: float) -> void:
	for k: Vector3i in _note_dig(p, r):
		if _tasks.has(k) or _pending.has(k):
			continue
		var d := k - _focus_chunk
		if chunks.has(k) or (absi(d.x) <= _view and absi(d.z) <= _view and absi(d.y) <= mini(_view, 3)):
			_start(k, true)


## Trous déjà faits par d'autres, [[x, y, z, r…]…]. Juste après setup().
func preload_digs(list: Array) -> void:
	for d: Array in list:
		_note_dig(Vector3(d[0], d[1], d[2]), d[3])


func _note_dig(p: Vector3, r: float) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var lo := CaveLayout.chunk_of(p - Vector3.ONE * (r + 1.5))
	var hi := CaveLayout.chunk_of(p + Vector3.ONE * (r + 1.5))
	for z in range(lo.z, hi.z + 1):
		for y in range(lo.y, hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				var k := Vector3i(x, y, z)
				if not _digs.has(k):
					_digs[k] = []
				_digs[k].append(Vector4(p.x, p.y, p.z, r))
				_versions[k] = _versions.get(k, 0) + 1
				if not layout.by_chunk.has(k):
					_opened[k] = true
				out.append(k)
	return out


func _update_flow(delta: float) -> void:
	if _flow_task >= 0:
		if WorkerThreadPool.is_task_completed(_flow_task):
			WorkerThreadPool.wait_for_task_completion(_flow_task)
			_flow_task = -1
			flow = _flow_next
		return
	_flow_cd -= delta
	var cell := FlowField.cell_of(focus)
	if _flow_cd > 0.0 or cell == _flow_cell:
		return
	_flow_cd = 0.3
	_flow_cell = cell
	var snap := {}
	for k: Vector3i in chunks:
		var d := k - _focus_chunk
		if absi(d.x) <= 2 and absi(d.y) <= 1 and absi(d.z) <= 2:
			snap[k] = chunks[k].density
	var from := focus
	_flow_task = WorkerThreadPool.add_task(func() -> void: _flow_next = FlowField.compute(snap, from), false, "flow")
