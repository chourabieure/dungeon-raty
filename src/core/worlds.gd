class_name Worlds
extends RefCounted
## Fichiers des mondes : user://mondes/<id>.json = {version, nom, quand, monde: {…}, joueurs: {uid: {nom, perso}}}.

const DIR := "user://mondes"
const OLD := "user://save.json"
const VERSION := 2


static func path(id: String) -> String:
	return "%s/%s.json" % [DIR, id]


static func new_id() -> String:
	return "monde_%x_%04x" % [int(Time.get_unix_time_from_system()), randi() % 0x10000]


## Du plus récent au plus ancien : [{id, nom, quand, jour, joueurs}].
static func list() -> Array:
	var out := []
	if not DirAccess.dir_exists_absolute(DIR):
		return out
	for f in DirAccess.get_files_at(DIR):
		if not f.ends_with(".json"):
			continue
		var d := read(f.get_basename())
		if d:
			out.append({"id": f.get_basename(), "nom": d.get("nom", "?"), "quand": d.get("quand", 0), "jour": int(d.monde.get("day", 1)), "joueurs": d.joueurs.size()})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.quand > b.quand)
	return out


static func read(id: String) -> Dictionary:
	if not FileAccess.file_exists(path(id)):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path(id)))
	if d is Dictionary and d.get("monde") is Dictionary and d.get("joueurs") is Dictionary:
		return ints(d)
	push_warning("Monde illisible, ignoré : " + id)
	return {}


## Écriture atomique : un crash ne corrompt jamais la sauvegarde.
static func write(id: String, d: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	d.version = VERSION
	d.quand = int(Time.get_unix_time_from_system())
	var f := FileAccess.open(path(id) + ".tmp", FileAccess.WRITE)
	if f == null:
		push_error("Sauvegarde impossible : %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify(d))
	f.close()
	DirAccess.rename_absolute(path(id) + ".tmp", path(id))


## La partie unique d'avant le multijoueur, tant qu'aucun monde n'existe. Le vieux fichier reste en place.
static func old_save() -> Dictionary:
	if DirAccess.dir_exists_absolute(DIR) or not FileAccess.file_exists(OLD):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(OLD))
	return ints(d) if d is Dictionary else {}


## JSON ne connaît que les flottants : on remet les entiers en entiers.
static func ints(v: Variant) -> Variant:
	if v is float and v == floorf(v) and absf(v) < 9e15:
		return int(v)
	if v is Dictionary:
		for k: Variant in v:
			v[k] = ints(v[k])
	elif v is Array:
		for i in v.size():
			v[i] = ints(v[i])
	return v
