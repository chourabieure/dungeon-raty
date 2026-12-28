extends Node
## Bus de signaux global : les systèmes se parlent ici, jamais en direct.
@warning_ignore_start("unused_signal")

signal money_changed(value: int)
signal bag_changed
signal toast(text: String, color: Color)
signal prompt(text: String, action: String)
signal damage_dealt(pos: Vector3, amount: int, crit: bool)
signal player_hurt(amount: int, from: Vector3)
signal player_died
signal hit_confirm(strong: bool)
signal shake(amount: float)
signal hitstop(seconds: float)
signal mob_killed(id: String, pos: Vector3)
signal noise_made(pos: Vector3, radius: float)
signal stratum_entered(index: int)
signal upgraded(id: String)
signal request_scene(where: String, args: Dictionary)
signal open_menu(id: String, args: Dictionary)
signal device_changed(pad: bool)
signal settings_changed
## L'atelier a changé, chez tout le monde : voir Game.chantier_do.
signal chantier_changed(action: Dictionary)
## Le gobelin local fait un geste visible par les autres.
signal gesture(id: String, args: Array)
