extends Spatial

const UIKit = preload("res://scripts/ui/UIKit.gd")
const CanvasPanel = preload("res://scripts/ui/CanvasPanel.gd")
const MeshBuilder = preload("res://scripts/world/MeshBuilder.gd")
const MaterialLibrary = preload("res://scripts/world/MaterialLibrary.gd")
# Title screen: a slow orbit around a derelict hull, with the menu over it.

const VERSION := "v1.47.0"

var cam: Camera
var _t = 0.0
var root_ui: Control
var _gap_title: Control
var _gap_quit: Control
var _bias: Control
var _ver: Label
var _hint: Label
var settings_layer: Control
var menu_box: VBoxContainer
var coop_layer: Control
var coop_status: Label
var coop_ip_label: Label
var coop_start_btn: Button
var coop_lan_box: VBoxContainer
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

func _fit_menu() -> void:
	# A 50% canvas is 640x360 and the column does not fit at full spacing. Tighten
	# the gaps and drop the bias spacer there: no font shrinks, no row removed.
	var h = 360.0
	if is_inside_tree():
		h = get_viewport().get_visible_rect().size.y
	# 460 rather than 520: at a 432-tall canvas (60%) the full spacing still
	# overflows by 2px, which is enough to raise a scrollbar for nothing.
	var tight = h < 460.0
	if menu_box != null:
		menu_box.add_constant_override("separation", 4 if tight else 10)
	if _gap_title != null:
		_gap_title.rect_min_size = Vector2(0, 0 if tight else 14)
	if _gap_quit != null:
		_gap_quit.rect_min_size = Vector2(0, 2 if tight else 10)
	if _bias != null:
		# The block sits low on a tall canvas and rises as the canvas shrinks, so
		# it never overflows and never needs a scrollbar. Content without the bias
		# is 410px tall.
		_bias.rect_min_size = Vector2(0, 0 if tight else max(0.0, min(280.0, h - 440.0)))
	if _hint != null:
		# One wording at every size: the long form is wider than the menu column
		# and drew a horizontal scrollbar along the bottom of the screen.
		_hint.text = "WASD  SHIFT sprint  CTRL crouch  E interact  F light"
	if _ver != null:
		# On a 50% canvas the controls line runs along the bottom edge where the
		# version label sat, so it moves to the top right there.
		if tight:
			_ver.set_anchors_and_margins_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 22)
		else:
			_ver.set_anchors_and_margins_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 22)
		_ver.align = Label.ALIGN_RIGHT

func _build_ui() -> void:
	var layer = CanvasLayer.new()
	add_child(layer)
	root_ui = Control.new()
	root_ui.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	layer.add_child(root_ui)
	var vignette = ColorRect.new()
	vignette.color = Color(0, 0, 0, 0.35)
	vignette.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	root_ui.add_child(vignette)
	# The column is taller than a 50% canvas (640x360), which pushed QUIT and the
	# controls line off the bottom edge, so it scrolls when it does not fit. When
	# it does fit it sits where it always did: the trailing spacer keeps the block
	# the same distance above centre as the old -140 offset.
	var menu_scroll = ScrollContainer.new()
	menu_scroll.anchor_left = 0.0
	menu_scroll.anchor_right = 0.0
	menu_scroll.anchor_top = 0.0
	menu_scroll.anchor_bottom = 1.0
	menu_scroll.margin_left = 90
	menu_scroll.margin_right = 560
	menu_scroll.margin_top = 12
	menu_scroll.margin_bottom = -12
	root_ui.add_child(menu_scroll)
	menu_box = VBoxContainer.new()
	menu_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menu_box.rect_min_size = Vector2(460, 0)
	menu_box.add_constant_override("separation", 10)
	menu_scroll.add_child(menu_box)
	var title = UIKit.label("VOIDSHIFT", 72, UIKit.ACCENT, false, true)
	menu_box.add_child(title)
	menu_box.add_child(UIKit.label("VOIDSHIFT SALVAGE - CONTRACT CREW", 20, UIKit.TEXT_DIM, true))
	_gap_title = UIKit.spacer(14)
	menu_box.add_child(_gap_title)
	var start = UIKit.button("START NEW RUN", 22)
	start.connect("pressed", self, "_on_start")
	menu_box.add_child(start)
	var coop = UIKit.button("CO-OP", 20)
	coop.connect("pressed", self, "_on_coop")
	menu_box.add_child(coop)
	var settings = UIKit.button("SETTINGS", 20)
	settings.connect("pressed", self, "_on_settings")
	menu_box.add_child(settings)
	var quit = UIKit.button("QUIT", 20)
	quit.connect("pressed", self, "_on_quit")
	menu_box.add_child(quit)
	_gap_quit = UIKit.spacer(10)
	menu_box.add_child(_gap_quit)
	_hint = UIKit.label("WASD  SHIFT sprint  CTRL crouch  E interact  F light", 15, UIKit.TEXT_DIM, true)
	menu_box.add_child(_hint)
	_bias = UIKit.spacer(280)
	menu_box.add_child(_bias)
	_fit_menu()
	var ver = UIKit.label(VERSION, 15, UIKit.TEXT_DIM, true)
	_ver = ver
	ver.set_anchors_and_margins_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 22)
	ver.align = Label.ALIGN_RIGHT
	root_ui.add_child(ver)
	_fit_menu()
	# settings overlay
	settings_layer = Control.new()
	settings_layer.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	settings_layer.visible = false
	root_ui.add_child(settings_layer)
	var bg = ColorRect.new()
	bg.color = Color(0.01, 0.015, 0.02, 0.95)
	bg.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	settings_layer.add_child(bg)
	var panel = CanvasPanel.new()
	panel.add_stylebox_override("panel", UIKit.panel_style(Color(0.03, 0.05, 0.06, 0.99), UIKit.ACCENT_DIM, 1))
	panel.setup(Vector2(600, 640))
	settings_layer.add_child(panel)
	var scroll = ScrollContainer.new()
	scroll.set_anchors_and_margins_preset(Control.PRESET_WIDE, Control.PRESET_MODE_MINSIZE, 22)
	panel.add_child(scroll)
	var holder = VBoxContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.add_constant_override("separation", 8)
	scroll.add_child(holder)
	holder.add_child(UIKit.label("SETTINGS", 26, UIKit.ACCENT, false, true))
	var sp = load("res://scripts/ui/SettingsPanel.gd").new()
	sp.build()
	holder.add_child(sp)
	var back = UIKit.button("BACK", 18)
	back.connect("pressed", self, "_close_settings")
	holder.add_child(back)
	_build_coop()

func _build_coop() -> void:
	coop_layer = Control.new()
	coop_layer.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	coop_layer.visible = false
	root_ui.add_child(coop_layer)
	var bg = ColorRect.new()
	bg.color = Color(0.01, 0.015, 0.02, 0.96)
	bg.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	coop_layer.add_child(bg)
	var panel = CanvasPanel.new()
	panel.add_stylebox_override("panel", UIKit.panel_style(Color(0.03, 0.05, 0.06, 0.99), UIKit.ACCENT_DIM, 1))
	panel.setup(Vector2(760, 600))
	coop_layer.add_child(panel)
	var coop_scroll = ScrollContainer.new()
	coop_scroll.set_anchors_and_margins_preset(Control.PRESET_WIDE, Control.PRESET_MODE_MINSIZE, 4)
	panel.add_child(coop_scroll)
	var margin = MarginContainer.new()
	margin.set_anchors_and_margins_preset(Control.PRESET_WIDE)
	margin.add_constant_override("margin_left", 26)
	margin.add_constant_override("margin_right", 26)
	margin.add_constant_override("margin_top", 22)
	margin.add_constant_override("margin_bottom", 22)
	coop_scroll.add_child(margin)
	var box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_constant_override("separation", 10)
	margin.add_child(box)
	box.add_child(UIKit.label("CREW LINK", 30, UIKit.ACCENT, false, true))
	var blurb = UIKit.label("A crew is one host and up to three salvagers. No relay: the host's machine is the server.\nEarly build: hosting, joining and both players loading the same run work. Solo is the fully tested path.", 15, UIKit.TEXT_DIM, true)
	blurb.autowrap = true
	box.add_child(blurb)
	box.add_child(UIKit.spacer(6))
	var host_btn = UIKit.button("HOST A CREW", 20)
	host_btn.connect("pressed", self, "_on_host")
	box.add_child(host_btn)
	coop_status = UIKit.label("Not hosting.", 15, UIKit.TEXT_DIM, true)
	coop_status.autowrap = true
	box.add_child(coop_status)
	coop_ip_label = UIKit.label("", 15, UIKit.TEXT_DIM, true)
	coop_ip_label.autowrap = true
	box.add_child(coop_ip_label)
	coop_start_btn = UIKit.button("START THE RUN", 20)
	coop_start_btn.connect("pressed", self, "_on_coop_start")
	coop_start_btn.visible = false
	box.add_child(coop_start_btn)
	box.add_child(UIKit.spacer(8))
	box.add_child(UIKit.label("JOIN A CREW ON THIS NETWORK", 16, UIKit.ACCENT, false, true))
	coop_lan_box = VBoxContainer.new()
	coop_lan_box.add_constant_override("separation", 6)
	box.add_child(coop_lan_box)
	box.add_child(UIKit.spacer(6))
	box.add_child(UIKit.label("OR TYPE THE HOST'S ADDRESS", 16, UIKit.ACCENT, false, true))
	var row = HBoxContainer.new()
	row.add_constant_override("separation", 8)
	box.add_child(row)
	coop_join_field = LineEdit.new()
	coop_join_field.placeholder_text = "192.168.1.20"
	coop_join_field.text = "127.0.0.1"
	coop_join_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(coop_join_field)
	var join_btn = UIKit.button("JOIN", 18)
	join_btn.connect("pressed", self, "_on_join")
	row.add_child(join_btn)
	var back = UIKit.button("BACK", 18)
	back.connect("pressed", self, "_close_coop")
	box.add_child(back)

func _on_coop() -> void:
	if is_inside_tree():
		get_tree().call_group("canvas_panels", "refit")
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
		coop_lan_box.add_child(UIKit.label("No crews answering on this network yet", 15, UIKit.TEXT_DIM, true))
	else:
		for h in hosts:
			var b = UIKit.button("%s   %s:%d" % [String(h["name"]), String(h["address"]), int(h["port"])], 16)
			b.connect("pressed", self, "_on_lan_pick", [String(h["address"]), int(h["port"])])
			coop_lan_box.add_child(b)

func _on_lan_pick(address: String, port: int) -> void:
	AudioDirector.play("ui_confirm", -4.0)
	Net.player_name = "CREW"
	Net.join_game(address, port)

func _on_start() -> void:
	AudioDirector.play("ui_confirm", -4.0)
	GameState.start_new_run()
	SceneFlow.goto("res://scenes/World.tscn")

func _on_settings() -> void:
	if is_inside_tree():
		get_tree().call_group("canvas_panels", "refit")
	AudioDirector.play("ui_click", -6.0)
	settings_layer.visible = true

func _close_settings() -> void:
	AudioDirector.play("ui_back", -6.0)
	settings_layer.visible = false

func _on_quit() -> void:
	SceneFlow.quit_game()
