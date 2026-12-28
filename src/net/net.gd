extends Node
## Connexion entre joueurs : héberger, rejoindre, qui est là et dans quel lieu. Hors ligne, on est l'hôte d'une partie à un joueur,
## donc le reste du jeu ne fait jamais la différence.
##
## Répartition : l'hôte tient le monde (Shared) et le sauvegarde. Chacun simule son propre gobelin et les monstres les plus proches de lui.
## Un « lieu » est une scène : "forge", "grotte:0"… Les messages de mouvement ne circulent qu'entre joueurs du même lieu.

signal roster_changed
signal joined
## Fin subie de la partie en ligne, avec la raison à afficher.
signal ended(reason: String)
signal player_arrived(id: int)
signal player_left(id: int, who: Dictionary)
## Message d'un joueur du même lieu.
signal told(kind: String, from: int, args: Array)
## Personne n'est dans ce lieu et quelqu'un y entre. Chez l'hôte seulement, avant le chargement.
signal place_opened(place: String)

const PORT := 24680
const LAN_PORT := 24681
const MAX_PLAYERS := 4
const PROFILE := "user://joueur.cfg"
const JOIN_TIMEOUT := 8.0
const NAMES := ["Grub", "Snik", "Morfal", "Zigue", "Croc", "Fourbi", "Nabot", "Pustule", "Grignote", "Tibia"]
## Couleur du foulard, dans l'ordre d'arrivée.
const COLORS := [Color(0.80, 0.25, 0.18), Color(0.24, 0.50, 0.72), Color(0.88, 0.66, 0.18), Color(0.45, 0.62, 0.26)]

enum { OFF, HOST, CLIENT }

var mode := OFF
## id réseau -> {nom, couleur, lieu, pret}. L'hôte a toujours l'id 1.
var players := {}
var uid := ""
var nick := ""
var last_address := ""
var joining := false
var port := PORT
## Parties vues sur le réseau local : "ip:port" -> {nom, joueurs, t}
var lan := {}
## Adresse publique une fois la box ouverte, ou message d'erreur.
var public_address := ""
var upnp_busy := false

## Chez l'hôte : id réseau -> uid.
var _uids := {}
var _join_t := 0.0
var _beacon: PacketPeerUDP
var _listener: PacketPeerUDP
var _beacon_t := 0.0
var _upnp: UPNP
var _upnp_thread: Thread
var _version := ""


func _init() -> void:
	players = {1: {"nom": "", "couleur": 0, "lieu": "", "pret": false}}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_profile()
	_alone()
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_fail.bind("Personne ne répond à cette adresse."))
	multiplayer.server_disconnected.connect(_fail.bind("La partie de l'hôte s'est arrêtée."))
	multiplayer.peer_disconnected.connect(_on_gone)
	Shared.on("entrer", _host_enter)
	Shared.on("pret", _host_ready)
	PlaceState.register()


func _load_profile() -> void:
	var c := ConfigFile.new()
	c.load(PROFILE)
	uid = c.get_value("j", "uid", "")
	nick = c.get_value("j", "nom", "")
	last_address = c.get_value("j", "adresse", "")
	if uid == "":
		uid = Crypto.new().generate_random_bytes(12).hex_encode()
		nick = NAMES.pick_random()
		save_profile()
	# Deux fenêtres sur le même ordinateur : --joueur=Snik donne une identité à part.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--joueur="):
			nick = clean_name(a.get_slice("=", 1))
			uid = "local-" + nick.to_lower()


func save_profile() -> void:
	if uid.begins_with("local-"):
		return
	var c := ConfigFile.new()
	c.set_value("j", "uid", uid)
	c.set_value("j", "nom", nick)
	c.set_value("j", "adresse", last_address)
	c.save(PROFILE)


static func clean_name(s: String) -> String:
	var out := ""
	for ch in s.strip_edges().left(14):
		if ch.unicode_at(0) >= 32:
			out += ch
	return out if out else "Gobelin"


func _alone() -> void:
	mode = OFF
	joining = false
	_uids.clear()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	players = {1: {"nom": nick, "couleur": 0, "lieu": "", "pret": false}}


# --- Qui, où ----------------------------------------------------------------------------------------------------------

func me() -> int:
	return multiplayer.get_unique_id() if mode != OFF else 1


func is_host() -> bool:
	return mode != CLIENT


## Une partie à plusieurs est ouverte : plus de pause ni de ralenti.
func active() -> bool:
	return mode != OFF


## Tous les autres joueurs, partout.
func others() -> Array:
	return players.keys().filter(func(i: int) -> bool: return i != me()) if mode != OFF else []


func place() -> String:
	return players.get(me(), {}).get("lieu", "")


func in_place(where: String) -> Array:
	return players.keys().filter(func(i: int) -> bool: return players[i].lieu == where)


## Les autres joueurs du même lieu, une fois leur scène chargée.
func here() -> Array:
	var p := place()
	return others().filter(func(i: int) -> bool: return players[i].lieu == p and players[i].pret)


## À qui envoyer : une connexion qui vient de tomber peut rester un instant dans la liste des joueurs.
func _reachable() -> Array:
	var up := multiplayer.get_peers()
	return here().filter(func(i: int) -> bool: return i in up)


## Un joueur par lieu tranche ce qui doit l'être une seule fois (clients, répartition des monstres).
func is_master() -> bool:
	for i: int in here():
		if i < me():
			return false
	return true


func player_name(id: int) -> String:
	return players.get(id, {}).get("nom", "Quelqu'un")


func color(id: int) -> Color:
	return COLORS[int(players.get(id, {}).get("couleur", 0)) % COLORS.size()]


## À attendre avant de charger une scène : l'hôte prépare le lieu et l'état est à jour au retour.
func enter(where: String) -> void:
	var done := [false]
	Shared.ask("entrer", {"lieu": where}, func(_r: Variant) -> void: done[0] = true)
	var was := mode
	while not done[0] and mode == was:
		await get_tree().process_frame


## La scène est chargée : on peut recevoir les autres.
func arrived() -> void:
	Shared.ask("pret")


func _host_enter(who: int, a: Dictionary) -> bool:
	var where := str(a.get("lieu", ""))
	players[who].lieu = where
	players[who].pret = false
	if in_place(where).size() == 1:
		place_opened.emit(where)
	_send_roster()
	return true


func _host_ready(who: int, _a: Dictionary) -> bool:
	players[who].pret = true
	_send_roster()
	return true


func _send_roster() -> void:
	for i: int in others():
		_roster.rpc_id(i, players)
	roster_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _roster(p: Dictionary) -> void:
	var old := players
	players = p
	for i: int in p:
		if not old.has(i) and i != me():
			player_arrived.emit(i)
	for i: int in old:
		if not p.has(i):
			player_left.emit(i, old[i])
	roster_changed.emit()


# --- Messages entre joueurs du même lieu ------------------------------------------------------------------------------

func tell(kind: String, args := []) -> void:
	for i: int in _reachable():
		_tell.rpc_id(i, place(), kind, args)


func tell_to(id: int, kind: String, args := []) -> void:
	if id == me():
		told.emit(kind, id, args)
	elif players.has(id) and id in multiplayer.get_peers():
		_tell.rpc_id(id, place(), kind, args)


## Flux continu : une position perdue est remplacée par la suivante.
func stream(kind: String, args: Array) -> void:
	for i: int in _reachable():
		if kind == "gobelin":
			_stream_player.rpc_id(i, place(), args)
		else:
			_stream.rpc_id(i, place(), kind, args)


func _receive(where: String, kind: String, args: Array) -> void:
	var from := multiplayer.get_remote_sender_id()
	if players.has(from) and where == place():
		told.emit(kind, from, args)


@rpc("any_peer", "call_remote", "reliable")
func _tell(where: String, kind: String, args: Array) -> void:
	_receive(where, kind, args)


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _stream_player(where: String, args: Array) -> void:
	_receive(where, "gobelin", args)


@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func _stream(where: String, kind: String, args: Array) -> void:
	_receive(where, kind, args)


# --- Héberger ---------------------------------------------------------------------------------------------------------

## Ouvre la partie en cours aux autres. Renvoie "" ou l'erreur à afficher.
func host() -> String:
	if mode == HOST:
		return ""
	var peer := ENetMultiplayerPeer.new()
	# Deux places de plus que nécessaire, pour pouvoir répondre « complet » au lieu de laisser sonner.
	var err := FAILED
	for p in [port, PORT + 10, PORT + 20]:
		err = peer.create_server(p, MAX_PLAYERS + 1)
		if err == OK:
			port = p
			break
	if err != OK:
		return "Impossible d'ouvrir le port %d." % port
	multiplayer.multiplayer_peer = peer
	mode = HOST
	_beacon = PacketPeerUDP.new()
	_beacon.set_broadcast_enabled(true)
	_beacon.set_dest_address("255.255.255.255", LAN_PORT)
	roster_changed.emit()
	return ""


## Adresses à donner aux amis du même réseau, les plus probables d'abord.
func local_addresses() -> Array:
	var out := []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			out.append(a)
	out.sort_custom(func(a: String, b: String) -> bool: return int(a.begins_with("192.168.")) > int(b.begins_with("192.168.")))
	return out


func with_port(address: String) -> String:
	return address if port == PORT else "%s:%d" % [address, port]


## Demande à la box de laisser entrer les joueurs d'Internet. Seulement sur demande du joueur.
func open_router() -> void:
	if upnp_busy or mode != HOST:
		return
	upnp_busy = true
	public_address = ""
	_upnp_thread = Thread.new()
	_upnp_thread.start(func() -> void:
		var u := UPNP.new()
		var found := u.discover(2500)
		var ip := ""
		if found == UPNP.UPNP_RESULT_SUCCESS and u.get_gateway() and u.get_gateway().is_valid_gateway():
			if u.add_port_mapping(port, port, "Dungeon Raty", "UDP", 0) == UPNP.UPNP_RESULT_SUCCESS:
				ip = u.query_external_address()
		_router_done.call_deferred(u, ip))


func _router_done(u: UPNP, ip: String) -> void:
	_upnp_thread.wait_to_finish()
	_upnp_thread = null
	upnp_busy = false
	if ip:
		_upnp = u
		public_address = with_port(ip)
	else:
		public_address = "refus"
	roster_changed.emit()


func _hello_ok(who: int, id: String, name_: String) -> String:
	if players.size() >= MAX_PLAYERS and not id in _uids.values():
		return "La partie est complète (%d joueurs)." % MAX_PLAYERS
	# Même joueur déjà là : l'ancienne connexion est morte, la nouvelle la remplace.
	for old: int in _uids.keys():
		if _uids[old] == id and old != who:
			multiplayer.multiplayer_peer.disconnect_peer(old, true)
			_on_gone(old)
	var used := players.values().map(func(p: Dictionary) -> int: return p.couleur)
	var c := 0
	while c in used:
		c += 1
	_uids[who] = id
	players[who] = {"nom": clean_name(name_), "couleur": c, "lieu": "", "pret": false}
	return ""


@rpc("any_peer", "call_remote", "reliable")
func _hello(version: String, id: String, name_: String) -> void:
	var who := multiplayer.get_remote_sender_id()
	if mode != HOST or players.has(who):
		return
	id = id.left(64)
	# Deuxième fenêtre sur l'ordinateur de l'hôte : un personnage à part.
	if id == uid:
		id += "-2"
	var no := "Vous n'avez pas la même version du jeu. Faites un git pull des deux côtés." if version != game_version() else _hello_ok(who, id, name_)
	if no:
		_refused.rpc_id(who, no)
		await get_tree().create_timer(1.0).timeout
		if mode == HOST and who in multiplayer.get_peers():
			multiplayer.multiplayer_peer.disconnect_peer(who)
		return
	_patience(who)
	_welcome.rpc_id(who, players, Shared.data, Game.perso_of(id), Game.world_name)
	for i: int in others():
		if i != who:
			_roster.rpc_id(i, players)
	player_arrived.emit(who)
	roster_changed.emit()


func _on_gone(id: int) -> void:
	if mode != HOST or not players.has(id):
		return
	var p: Dictionary = players[id]
	players.erase(id)
	_uids.erase(id)
	Game.save_game()
	_send_roster()
	player_left.emit(id, p)


func kick(id: int) -> void:
	if mode != HOST or not players.has(id):
		return
	_refused.rpc_id(id, "L'hôte t'a renvoyé dans ta grotte.")
	await get_tree().create_timer(0.5).timeout
	if mode == HOST and id in multiplayer.get_peers():
		multiplayer.multiplayer_peer.disconnect_peer(id)


# --- Rejoindre --------------------------------------------------------------------------------------------------------

func join(address: String) -> String:
	leave()
	address = address.strip_edges()
	if address == "":
		return "Il faut une adresse."
	var ip := address
	var p := PORT
	if address.count(":") == 1:
		ip = address.get_slice(":", 0)
		p = address.get_slice(":", 1).to_int()
	var peer := ENetMultiplayerPeer.new()
	if p <= 0 or p > 65535 or peer.create_client(ip, p) != OK:
		return "Cette adresse ne ressemble à rien."
	last_address = address
	save_profile()
	multiplayer.multiplayer_peer = peer
	mode = CLIENT
	joining = true
	_join_t = 0.0
	return ""


## Une connexion morte est abandonnée après 6 à 15 s, au lieu de 30 : la place et les monstres du disparu se libèrent.
func _patience(id: int) -> void:
	var p: ENetPacketPeer = (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(id)
	if p:
		p.set_timeout(32, 6000, 15000)


func _on_connected() -> void:
	_patience(1)
	_hello.rpc_id(1, game_version(), uid, nick)


@rpc("authority", "call_remote", "reliable")
func _welcome(p: Dictionary, world: Dictionary, perso: Dictionary, world_name: String) -> void:
	joining = false
	players = p
	Shared.from_save(world)
	Game.join_world(perso, world_name)
	roster_changed.emit()
	joined.emit()


@rpc("authority", "call_remote", "reliable")
func _refused(reason: String) -> void:
	_fail(reason)


func _fail(reason: String) -> void:
	if mode != CLIENT:
		return
	leave()
	ended.emit(reason)


## Quitte ou ferme la partie en ligne. Le monde de l'hôte reste chargé ; un invité retrouve le sien.
func leave() -> void:
	if mode == OFF:
		return
	var was := mode
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var live := peer != null and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED
	var here_: Dictionary = players.get(1, {})
	if was == HOST:
		for i: int in others():
			_refused.rpc_id(i, "L'hôte a fermé la partie.")
	elif live and not joining:
		Game.push_perso()
		_bye.rpc_id(1)
	if live:
		peer.host.flush()
	_alone()
	if was == HOST:
		players[1].merge({"lieu": here_.get("lieu", ""), "pret": here_.get("pret", false)}, true)
	if _upnp:
		_upnp.delete_port_mapping(port, "UDP")
		_upnp = null
	public_address = ""
	_beacon = null
	if peer:
		peer.close()
	if was == CLIENT:
		Game.back_home()
	roster_changed.emit()


## Un invité part proprement : sa place se libère tout de suite.
@rpc("any_peer", "call_remote", "reliable")
func _bye() -> void:
	_on_gone(multiplayer.get_remote_sender_id())


## Envoi de la sauvegarde personnelle vers l'hôte.
func send_perso(d: Dictionary) -> void:
	if mode == CLIENT and not joining:
		_perso.rpc_id(1, d)


@rpc("any_peer", "call_remote", "reliable")
func _perso(d: Dictionary) -> void:
	var who := multiplayer.get_remote_sender_id()
	if mode == HOST and _uids.has(who):
		Game.keep_perso(_uids[who], players[who].nom, d)


# --- Réseau local -----------------------------------------------------------------------------------------------------

func listen(on: bool) -> void:
	lan.clear()
	if not on:
		_listener = null
		return
	_listener = PacketPeerUDP.new()
	if _listener.bind(LAN_PORT) != OK:
		_listener = null


func _process(delta: float) -> void:
	if joining:
		_join_t += delta
		if _join_t > JOIN_TIMEOUT:
			_fail("Personne ne répond à cette adresse.")
	if mode == HOST and _beacon:
		_beacon_t -= delta
		if _beacon_t <= 0.0:
			_beacon_t = 1.5
			_beacon.put_packet(JSON.stringify({"raty": port, "nom": "%s, jour %d" % [Game.world_name, Game.day], "joueurs": players.size()}).to_utf8_buffer())
	if _listener:
		while _listener.get_available_packet_count() > 0:
			var raw := _listener.get_packet()
			var ip := _listener.get_packet_ip()
			if raw.size() > 400 or lan.size() > 12:
				continue
			var d: Variant = JSON.parse_string(raw.get_string_from_utf8())
			if d is Dictionary and d.get("raty") is float and d.get("nom") is String:
				var p := int(d.raty)
				lan[ip if p == PORT else "%s:%d" % [ip, p]] = {"nom": d.nom.left(40), "joueurs": int(d.get("joueurs", 1)), "t": Time.get_ticks_msec()}
		for k: String in lan.keys():
			if Time.get_ticks_msec() - lan[k].t > 5000:
				lan.erase(k)


## Empreinte du code : deux versions différentes ne généreraient pas la même grotte.
func game_version() -> String:
	if _version == "":
		var h := HashingContext.new()
		h.start(HashingContext.HASH_MD5)
		for d in ["cave", "core", "data", "hub", "mobs", "net", "player"]:
			var files := Array(DirAccess.get_files_at("res://src/" + d))
			files.sort()
			for f: String in files:
				if f.get_extension() == "gd" or f.get_extension() == "gdc":
					# Windows peut convertir les fins de ligne.
					h.update((f + FileAccess.get_file_as_string("res://src/%s/%s" % [d, f]).replace("\r", "")).to_utf8_buffer() if f.ends_with(".gd") else FileAccess.get_file_as_bytes("res://src/%s/%s" % [d, f]))
		_version = h.finish().hex_encode()
	return _version


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and mode != OFF:
		Game.save_game()
		leave()
