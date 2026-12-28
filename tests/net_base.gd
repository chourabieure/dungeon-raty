extends Node
## Outils communs aux essais à plusieurs. Le rôle est le deuxième argument.
var G: Node
var N: Node
var S: Node
var main: Variant
var fails := 0
var role := ""

func ok(c: bool, what: String) -> void:
	print("  ok  " if c else "  KO  ", role, " : ", what)
	if not c: fails += 1
	if fails > 3:
		print("ÉCHECS ", role, " : abandon"); get_tree().quit(1)

func until(f: Callable, sec := 12.0) -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < sec * 1000:
		if f.call(): return true
		await get_tree().process_frame
	return f.call()

func wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func ready_in(where: String) -> bool:
	return await until(func() -> bool: return main.scene and not main._busy and N.place() == where and N.players[N.me()].pret, 25.0)

## Étape franchie par l'un, attendue par l'autre.
func mark(k: String) -> void: S.ask("etape", {"k": k})
func reached(k: String, sec := 25.0) -> bool: return await until(func() -> bool: return S.read("etapes").has(k) or N.mode == N.OFF, sec) and S.read("etapes").has(k)

func go(where: String) -> void:
	main._on_request("grotte" if where.begins_with("grotte") else "forge", {"stratum": where.get_slice(":", 1).to_int(), "alive": true})
	ok(await ready_in(where), "entre dans " + where)

func _ready() -> void:
	role = OS.get_cmdline_user_args()[1]
	var root := get_tree().root
	await get_tree().process_frame
	G = root.get_node("Game"); N = root.get_node("Net"); S = root.get_node("Shared")
	if OS.get_environment("RATY_PORT"): N.port = int(OS.get_environment("RATY_PORT"))
	S.declare("etapes", {}, false)
	S.declare("cible", [], false)
	S.on("cible", func(_w: int, a: Dictionary) -> bool: S.write("cible", a.v); return true)
	S.on("etape", func(_w: int, a: Dictionary) -> bool: S.patch("etapes", a.k, 1); return true)
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
	await until(func() -> bool: return main.menus.size() == 1)
	await play()
	print("ÉCHECS ", role, " : ", fails); get_tree().quit(1 if fails else 0)

func play() -> void: pass
