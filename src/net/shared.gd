extends Node
## État du monde partagé : une seule vérité, chez l'hôte. En solo on est son propre hôte et tout est synchrone.
##
##   Shared.declare("atelier", {"salles": {}})              état par défaut, sauvegardé avec le monde
##   Shared.read("atelier")                                 copie locale, toujours à jour. Ne jamais la modifier.
##   Shared.changed.connect(func(key, path): …)             redessiner ici, jamais au moment du clic
##   Shared.on("batir", func(who: int, a: Dictionary): …)   chez l'hôte seulement : vérifier, écrire, répondre
##   Shared.ask("batir", {"id": "four"}, func(res): …)      depuis n'importe quel joueur
##
## Écritures, réservées à l'hôte : write (toute la clé), patch (un chemin), append (fin de tableau), add (compteur).
## Uniquement des types JSON : clés texte, nombres, booléens, tableaux, dictionnaires. Pas de Vector3 ni d'objets.
## Un `ask` vient d'un autre ordinateur : un gestionnaire ne fait jamais confiance à ses arguments.

signal changed(key: String, path: Array)
## Tout l'état a été remplacé : partie chargée ou rejointe.
signal replaced

var data := {}
var _defaults := {}
var _saved := {}
var _actions := {}
var _waiting := {}
var _seq := 0


func declare(key: String, default: Variant, saved := true) -> void:
	_defaults[key] = default
	_saved[key] = saved
	if not data.has(key):
		data[key] = _copy(default)


static func _copy(v: Variant) -> Variant:
	return v.duplicate(true) if v is Dictionary or v is Array else v


func read(key: String) -> Variant:
	return data.get(key)


## Valeur au bout d'un chemin, ou `default`.
func at(key: String, path: Array, default: Variant = null) -> Variant:
	var v: Variant = data.get(key)
	for k: Variant in path:
		if v is Dictionary and v.has(k):
			v = v[k]
		elif v is Array and k is int and k >= 0 and k < v.size():
			v = v[k]
		else:
			return default
	return v


# --- Actions ----------------------------------------------------------------------------------------------------------

func on(action: String, handler: Callable) -> void:
	_actions[action] = handler


## `then` reçoit la réponse de l'hôte, une fois l'état local à jour. Appelé tout de suite en solo et chez l'hôte.
func ask(action: String, args := {}, then := Callable()) -> void:
	if Net.is_host():
		var r: Variant = _run(1, action, args)
		if then.is_valid():
			then.call(r)
		return
	_seq += 1
	if then.is_valid():
		_waiting[_seq] = then
	_ask.rpc_id(1, _seq, action, args)


func _run(who: int, action: String, args: Dictionary) -> Variant:
	if not _actions.has(action):
		push_warning("Action inconnue : " + action)
		return null
	return _actions[action].call(who, args)


@rpc("any_peer", "call_remote", "reliable")
func _ask(seq: int, action: String, args: Dictionary) -> void:
	var who := multiplayer.get_remote_sender_id()
	if not Net.is_host() or not Net.players.has(who):
		return
	_answer.rpc_id(who, seq, _run(who, action, args))


@rpc("authority", "call_remote", "reliable")
func _answer(seq: int, res: Variant) -> void:
	var then: Callable = _waiting.get(seq, Callable())
	_waiting.erase(seq)
	# L'objet qui attendait a pu disparaître avec sa scène.
	if then.is_valid():
		then.call(res)


# --- Écritures de l'hôte ----------------------------------------------------------------------------------------------

func write(key: String, value: Variant) -> void:
	_push(key, [], "=", value)


## Chemin : une clé, ou un tableau de clés. Dans un dictionnaire, `null` efface la clé. Les dictionnaires manquants sont créés.
func patch(key: String, path: Variant, value: Variant) -> void:
	_push(key, path if path is Array else [path], "=", value)


func append(key: String, path: Variant, value: Variant) -> void:
	_push(key, path if path is Array else [path], "+", value)


## Ajoute n à un compteur, jamais sous zéro ; à zéro la clé disparaît. Renvoie la nouvelle valeur.
func add(key: String, path: Variant, n: int) -> int:
	var p: Array = path if path is Array else [path]
	var v := maxi(0, int(at(key, p, 0)) + n)
	_push(key, p, "=", v if v > 0 or p.is_empty() else null)
	return v


func _push(key: String, path: Array, op: String, value: Variant) -> void:
	if not Net.is_host():
		push_error("Shared.%s : seul l'hôte écrit l'état, passe par ask()" % key)
		return
	_apply(key, path, op, value)
	for id: int in Net.others():
		_op.rpc_id(id, key, path, op, value)


@rpc("authority", "call_remote", "reliable")
func _op(key: String, path: Array, op: String, value: Variant) -> void:
	_apply(key, path, op, value)


func _apply(key: String, path: Array, op: String, value: Variant) -> void:
	if path.is_empty():
		if op == "+":
			data[key].append(value)
		else:
			data[key] = value
	else:
		var box: Variant = data[key]
		for i in path.size() - 1:
			if box is Dictionary and not box.has(path[i]):
				if value == null:
					return
				box[path[i]] = {}
			box = box[path[i]]
		var last: Variant = path[-1]
		if op == "+":
			if box is Dictionary and not box.has(last):
				box[last] = []
			box[last].append(value)
		elif value == null and box is Dictionary:
			box.erase(last)
		else:
			box[last] = value
	changed.emit(key, path)


# --- Sauvegarde et arrivée d'un joueur --------------------------------------------------------------------------------

func reset() -> void:
	data = {}
	for k: String in _defaults:
		data[k] = _copy(_defaults[k])
	replaced.emit()


func to_save() -> Dictionary:
	var out := {}
	for k: String in data:
		if _saved.get(k, true):
			out[k] = data[k]
	return out


## Les clés d'un module pas encore chargé sont gardées telles quelles.
func from_save(d: Dictionary) -> void:
	data = {}
	for k: String in _defaults:
		data[k] = _copy(_defaults[k])
	for k: String in d:
		data[k] = d[k]
	replaced.emit()
