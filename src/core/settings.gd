extends Node
## Réglages persistants + préréglages de qualité graphique.

const PATH := "user://settings.cfg"
const QUALITY_NAMES := ["Patate", "Moyen", "Haut", "Ultra"]
## Chaque ligne = un préréglage. `view` = distance d'affichage de la grotte en chunks.
const PRESETS := [
	{"scale": 0.67, "fsr2": false, "vfog": false, "vsize": 48, "ssao": false, "ssil": false, "glow": true, "shadows": 1, "lights": 6, "view": 3, "decor": 0.4, "atlas": 1024},
	{"scale": 0.77, "fsr2": true, "vfog": true, "vsize": 48, "ssao": true, "ssil": false, "glow": true, "shadows": 2, "lights": 10, "view": 4, "decor": 0.7, "atlas": 2048},
	{"scale": 1.0, "fsr2": true, "vfog": true, "vsize": 80, "ssao": true, "ssil": false, "glow": true, "shadows": 4, "lights": 16, "view": 5, "decor": 1.0, "atlas": 4096},
	{"scale": 1.0, "fsr2": true, "vfog": true, "vsize": 128, "ssao": true, "ssil": true, "glow": true, "shadows": 8, "lights": 24, "view": 6, "decor": 1.0, "atlas": 4096},
]

var quality := 2
var mouse_sens := 1.0
var stick_sens := 1.0
var invert_y := false
var fov := 85.0
var shake := 1.0
var rumble := true
var volume := 0.8
var music := 0.6
var fullscreen := false
var vsync := true
var aim_assist := true

const KEYS := ["quality", "mouse_sens", "stick_sens", "invert_y", "fov", "shake", "rumble", "volume", "music", "fullscreen", "vsync", "aim_assist"]


func _ready() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) == OK:
		for k: String in KEYS:
			set(k, c.get_value("s", k, get(k)))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quality="):
			quality = clampi(a.get_slice("=", 1).to_int(), 0, 3)
	apply.call_deferred()


func save() -> void:
	var c := ConfigFile.new()
	for k: String in KEYS:
		c.set_value("s", k, get(k))
	c.save(PATH)


func preset() -> Dictionary:
	return PRESETS[quality]


func apply() -> void:
	var p := preset()
	var vp := get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if p.fsr2 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = p.scale
	vp.positional_shadow_atlas_size = p.atlas
	RenderingServer.environment_set_volumetric_fog_volume_size(p.vsize, 64)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	Events.settings_changed.emit()


## Applique le préréglage courant à un Environment (forge ou grotte).
func tune(env: Environment) -> void:
	var p := preset()
	env.volumetric_fog_enabled = p.vfog
	env.fog_enabled = not p.vfog
	env.ssao_enabled = p.ssao
	env.ssil_enabled = p.ssil
	env.glow_enabled = p.glow
