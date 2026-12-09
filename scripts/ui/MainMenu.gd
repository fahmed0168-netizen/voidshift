extends Spatial

const UIKit = preload("res://scripts/ui/UIKit.gd")
const Layout = preload("res://scripts/ui/Layout.gd")
const DesignCanvas = preload("res://scripts/ui/DesignCanvas.gd")
const MeshBuilder = preload("res://scripts/world/MeshBuilder.gd")
const MaterialLibrary = preload("res://scripts/world/MaterialLibrary.gd")
# Title screen: a slow orbit around a derelict hull, with the menu over it.
# The interface is drawn in the design space (1280x720) and scaled as one image,
# so it sits the same at every render scale.

const VERSION := "v1.50.0"

var cam: Camera
var _t = 0.0
var root_ui: Control
var _ver: Label
var _hint: Label
var _fs_check: CheckBox
var _fs_guard := false
var settings_layer: Control
var menu_layer: Control
var coop_layer: Control
var coop_status: Label
var coop_ip_label: Label
var coop_start_btn: Button
var coop_lan_box: Control
var coop_join_field: LineEdit

func _ready():
	GameState.set_phase(GameState.Phase.MENU)
	_build_backdrop()
	_build_ui()
	AudioDirector.set_ambient("amb_tense", 4.0, -20.0)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	GameState.start_new_run()
	Net.connect("host_result", self, "_on_net_host_result")
	Net.connect("join_result", self, "_on_net_join_result")
	Net.connect("seed_received", self, "_on_net_seed")
	Net.connect("public_ip_found", self, "_on_net_public_ip")
	Net.connect("lan_updated", self, "_refresh_lan")
	Settings.connect("changed", self, "_sync_fullscreen")

func _build_backdrop() -> void:
	var materials = MaterialLibrary.new()
	WorldMaterials.set_library(materials)
	var mb = MeshBuilder.new()
	# A dead hull drifting in the dark: boxes only, no textures needed at range.
	mb.add_box(Vector3(0, 0, 0), Vector3(9, 2.6, 5.4), "ship_hull", 1.0, MeshBuilder.ALL_FACES, false)
	mb.add_box(Vector3(0, 1.5, 0), Vector3(7, 0.6, 4.2), "ship_hull", 1.0, MeshBuilder.ALL_FACES, false)
	mb.add_box(Vector3(-5.6, 0, 0), Vector3(2.4, 0.5, 1.2), "metal", 1.0, MeshBuilder.ALL_FACES, false)
	mb.add_box(Vector3(5.6, 0, 0), Vector3(2.4, 0.5, 1.2), "metal", 1.0, MeshBuilder.ALL_FACES, false)
	for i in range(26):
		var a = float(i) / 26.0 * TAU
		mb.add_box(Vector3(cos(a) * 34.0, rand_range(-8, 8), sin(a) * 34.0), Vector3(rand_range(0.4, 1.6), rand_range(0.4, 1.6), rand_range(0.4, 1.6)), "rock", 1.0, MeshBuilder.ALL_FACES, false)
	mb.commit(self, materials.mats)
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.015, 0.02)
	env.ambient_light_color = Color(0.2, 0.25, 0.3)
	env.ambient_light_energy = 0.25
	env.fog_enabled = true
	env.fog_color = Color(0.02, 0.03, 0.035)
	env.fog_depth_begin = 10.0
	env.fog_depth_end = 70.0
	var we = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var key = DirectionalLight.new()
	key.rotation_degrees = Vector3(-35, 40, 0)
	key.light_energy = 0.5
	key.light_color = Color(0.6, 0.7, 0.85)
	add_child(key)
	var rim = OmniLight.new()
	rim.translation = Vector3(-6, 2, 4)
	rim.light_color = Color(0.35, 0.85, 0.8)
	rim.light_energy = 1.2
	rim.omni_range = 14.0
	add_child(rim)
	cam = Camera.new()
	cam.translation = Vector3(0, 2.4, 13)
	cam.current = true
	cam.fov = 62.0
	add_child(cam)
	cam.look_at(Vector3(0, 0.4, 0), Vector3.UP)

func _process(delta):
	_t += delta
	if cam != null:
		var r = 13.5
		cam.translation = Vector3(sin(_t * 0.09) * r, 2.6 + sin(_t * 0.17) * 0.6, cos(_t * 0.09) * r)
		cam.look_at(Vector3(0, 0.3, 0), Vector3.UP)

func _build_ui() -> void:
	var layer = CanvasLayer.new()
	add_child(layer)
	root_ui = Control.new()
	root_ui.set_script(DesignCanvas)
	layer.add_child(root_ui)
	var vignette = ColorRect.new()
	vignette.color = Color(0, 0, 0, 0.35)
	Layout.at(vignette, 0, 0, DesignCanvas.DESIGN.x, DesignCanvas.DESIGN.y)
	root_ui.add_child(vignette)

	# Menu column at fixed design coordinates. Nothing here asks for a size.
	menu_layer = Control.new()
	Layout.at(menu_layer, 0, 0, DesignCanvas.DESIGN.x, DesignCanvas.DESIGN.y)
	root_ui.add_child(menu_layer)
	var col = Layout.new(menu_layer, 90, 12, 470, 10)
	col.add(UIKit.label("VOIDSHIFT", 72, UIKit.ACCENT, false, true), 96)
	col.add(UIKit.label("VOIDSHIFT SALVAGE - CONTRACT CREW", 20, UIKit.TEXT_DIM, true), 28)
	col.skip(14)
	var start = UIKit.button("START NEW RUN", 22)
	start.connect("pressed", self, "_on_start")
	col.add(start, Layout.button_h(22))
	var coop = UIKit.button("CO-OP", 20)
	coop.connect("pressed", self, "_on_coop")
	col.add(coop, Layout.button_h(20))
	var settings = UIKit.button("SETTINGS", 20)
	settings.connect("pressed", self, "_on_settings")
	col.add(settings, Layout.button_h(20))
	var quit = UIKit.button("QUIT", 20)
	quit.connect("pressed", self, "_on_quit")
	col.add(quit, Layout.button_h(20))
	col.skip(6)
	_fs_check = UIKit.checkbox("FULLSCREEN   (F11 or ALT+ENTER)", 17, Settings.fullscreen)
	_fs_check.connect("toggled", self, "_on_fullscreen")
	col.add(_fs_check, 30)
	col.skip(4)
	_hint = UIKit.label("WASD  SHIFT sprint  CTRL crouch  E interact  F light", 15, UIKit.TEXT_DIM, true)
	col.add(_hint, 22)

	_ver = UIKit.label(VERSION, 15, UIKit.TEXT_DIM, true)
	_ver.align = Label.ALIGN_RIGHT
	Layout.at(_ver, 1000, 686, 258, 22)
	root_ui.add_child(_ver)

	_build_settings()
	_build_coop()

func _build_settings() -> void:
	settings_layer = Control.new()
	Layout.at(settings_layer, 0, 0, DesignCanvas.DESIGN.x, DesignCanvas.DESIGN.y)
	settings_layer.visible = false
	root_ui.add_child(settings_layer)
	var bg = ColorRect.new()
	bg.color = Color(0.01, 0.015, 0.02, 0.95)
	Layout.at(bg, 0, 0, DesignCanvas.DESIGN.x, DesignCanvas.DESIGN.y)
	settings_layer.add_child(bg)
	var panel = UIKit.panel(Color(0.03, 0.05, 0.06, 0.99), UIKit.ACCENT_DIM)
	Layout.at(panel, 190, 80, 900, 560)
	settings_layer.add_child(panel)
	var title = UIKit.label("SETTINGS", 26, UIKit.ACCENT, false, true)
	Layout.at(title, 24, 20, 400, 34)
	panel.add_child(title)
	var sp = load("res://scripts/ui/SettingsPanel.gd").new()
	sp.build()
	Layout.at(sp, 24, 64, 852, 420)
	panel.add_child(sp)
	var back = UIKit.button("BACK", 18)
	back.connect("pressed", self, "_close_settings")
	Layout.at(back, 24, 500, 160, 38)
	panel.add_child(back)

func _build_coop() -> void:
	coop_layer = Control.new()
	Layout.at(coop_layer, 0, 0, DesignCanvas.DESIGN.x, DesignCanvas.DESIGN.y)
	coop_layer.visible = false
	root_ui.add_child(coop_layer)
	var bg = ColorRect.new()
	bg.color = Color(0.01, 0.015, 0.02, 0.96)
	Layout.at(bg, 0, 0, DesignCanvas.DESIGN.x, DesignCanvas.DESIGN.y)
	coop_layer.add_child(bg)
	var panel = UIKit.panel(Color(0.03, 0.05, 0.06, 0.99), UIKit.ACCENT_DIM)
	Layout.at(panel, 190, 80, 900, 560)
	coop_layer.add_child(panel)
	var title = UIKit.label("CREW LINK", 30, UIKit.ACCENT, false, true)
	Layout.at(title, 24, 20, 600, 42)
	panel.add_child(title)
	# Two lines broken by hand: an autowrap label reports its whole unwrapped line
	# as a minimum width, which is what pushed this panel sideways before.
	var blurb = UIKit.label("A crew is one host and up to three salvagers. No relay: the host's machine is the server.\nEarly build: hosting, joining and both players loading the same run work. Solo is the tested path.", 15, UIKit.TEXT_DIM, true)
	Layout.at(blurb, 24, 68, 852, 44)
	panel.add_child(blurb)
	var host_btn = UIKit.button("HOST A CREW", 20)
	host_btn.connect("pressed", self, "_on_host")
	Layout.at(host_btn, 24, 120, 220, Layout.button_h(20))
	panel.add_child(host_btn)
	coop_status = UIKit.label("Not hosting.", 15, UIKit.TEXT_DIM, true)
	Layout.at(coop_status, 24, 172, 500, 22)
	panel.add_child(coop_status)
	coop_ip_label = UIKit.label("", 15, UIKit.TEXT_DIM, true)
	Layout.at(coop_ip_label, 24, 196, 852, 44)
	panel.add_child(coop_ip_label)
	coop_start_btn = UIKit.button("START THE RUN", 20)
	coop_start_btn.connect("pressed", self, "_on_coop_start")
	coop_start_btn.visible = false
	Layout.at(coop_start_btn, 24, 244, 240, Layout.button_h(20))
	panel.add_child(coop_start_btn)
	var lan_head = UIKit.label("JOIN A CREW ON THIS NETWORK", 16, UIKit.ACCENT, false, true)
	Layout.at(lan_head, 24, 298, 600, 24)
	panel.add_child(lan_head)
	coop_lan_box = Control.new()
	Layout.at(coop_lan_box, 24, 326, 852, 102)
	panel.add_child(coop_lan_box)
	var addr_head = UIKit.label("OR TYPE THE HOST'S ADDRESS", 16, UIKit.ACCENT, false, true)
	Layout.at(addr_head, 24, 438, 600, 24)
	panel.add_child(addr_head)
	coop_join_field = UIKit.field("127.0.0.1", 300)
	coop_join_field.placeholder_text = "192.168.1.20"
	Layout.at(coop_join_field, 24, 468, 300, 32)
	panel.add_child(coop_join_field)
	var join_btn = UIKit.button("JOIN", 18)
	join_btn.connect("pressed", self, "_on_join")
	Layout.at(join_btn, 336, 466, 110, Layout.button_h(18))
	panel.add_child(join_btn)
	var back = UIKit.button("BACK", 18)
	back.connect("pressed", self, "_close_coop")
	Layout.at(back, 24, 508, 150, 38)
	panel.add_child(back)

func _on_coop() -> void:
	AudioDirector.play("ui_click", -6.0)
	coop_layer.visible = true
	Net.listen_for_lan()
	_refresh_lan()

func _close_coop() -> void:
	AudioDirector.play("ui_back", -6.0)
	coop_layer.visible = false

func _on_host() -> void:
	AudioDirector.play("ui_confirm", -4.0)
	Net.player_name = "CREW"
	GameState.start_new_run()
	Net.host_seed = GameState.seed_base
	Net.host_game(Net.GAME_PORT)

func _on_join() -> void:
	AudioDirector.play("ui_confirm", -4.0)
	Net.player_name = "CREW"
	Net.join_game(coop_join_field.text, Net.GAME_PORT)

func _on_coop_start() -> void:
	AudioDirector.play("ui_confirm", -4.0)
	SceneFlow.goto("res://scenes/World.tscn")

func _on_net_host_result(ok: bool, message: String) -> void:
	coop_status.text = message
	if not ok:
		return
	coop_start_btn.visible = true
	coop_ip_label.text = "UPnP: %s\nCrew join with %s port %d" % [Net.upnp_message, Net.public_ip if Net.public_ip != "" else "<your public IP>", Net.port]

func _on_net_join_result(ok: bool, message: String) -> void:
	coop_status.text = message
	if ok and message.begins_with("Connected"):
		Net.rpc_id(1, "request_seed")

func _on_net_seed(seed_value: int) -> void:
	if seed_value <= 0:
		return
	GameState.start_new_run(seed_value)
	SceneFlow.goto("res://scenes/World.tscn")

func _on_net_public_ip(ip: String) -> void:
	if coop_ip_label != null and Net.is_host:
		coop_ip_label.text = "UPnP: %s\nCrew join with %s port %d" % [Net.upnp_message, ip, Net.port]

func _refresh_lan() -> void:
	if coop_lan_box == null:
		return
	for c in coop_lan_box.get_children():
		c.queue_free()
	var hosts = Net.lan_list()
	if hosts.empty():
		var none = UIKit.label("No crews answering on this network yet", 15, UIKit.TEXT_DIM, true)
		Layout.at(none, 0, 0, 852, 22)
		coop_lan_box.add_child(none)
		return
	var shown = 0
	for h in hosts:
		if shown >= 3:
			break
		var b = UIKit.button("%s   %s:%d" % [String(h["name"]), String(h["address"]), int(h["port"])], 16)
		b.connect("pressed", self, "_on_lan_pick", [String(h["address"]), int(h["port"])])
		Layout.at(b, 0, shown * 34.0, 420, 32)
		coop_lan_box.add_child(b)
		shown += 1
	if hosts.size() > 3:
		var more = UIKit.label("%d more crews answering" % (hosts.size() - 3), 15, UIKit.TEXT_DIM, true)
		Layout.at(more, 0, shown * 34.0, 420, 22)
		coop_lan_box.add_child(more)

func _on_lan_pick(address: String, port: int) -> void:
	AudioDirector.play("ui_confirm", -4.0)
	Net.player_name = "CREW"
	Net.join_game(address, port)

func _on_fullscreen(on: bool) -> void:
	if _fs_guard:
		return
	Settings.fullscreen = on
	Settings.apply_display()
	Settings.save_settings()

func _sync_fullscreen() -> void:
	if _fs_check == null:
		return
	if _fs_check.pressed != Settings.fullscreen:
		_fs_guard = true
		_fs_check.pressed = Settings.fullscreen
		_fs_guard = false

func _on_start() -> void:
	AudioDirector.play("ui_confirm", -4.0)
	GameState.start_new_run()
	SceneFlow.goto("res://scenes/World.tscn")

func _on_settings() -> void:
	AudioDirector.play("ui_click", -6.0)
	settings_layer.visible = true

func _close_settings() -> void:
	AudioDirector.play("ui_back", -6.0)
	settings_layer.visible = false

func _on_quit() -> void:
	SceneFlow.quit_game()
