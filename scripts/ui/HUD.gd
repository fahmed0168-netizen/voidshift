extends CanvasLayer
const UIKit = preload("res://scripts/ui/UIKit.gd")
const Layout = preload("res://scripts/ui/Layout.gd")
const DesignCanvas = preload("res://scripts/ui/DesignCanvas.gd")
# In-game heads-up display: vitals, quota, location, interaction prompt and
# transient notifications. Reads the player's signals, never its internals.
# Drawn at fixed design coordinates, so it sits the same at every render scale.

var root: Control
var health_bar: ProgressBar
var stamina_bar: ProgressBar
var battery_bar: ProgressBar
var health_label: Label
var stamina_label: Label
var battery_label: Label
var quota_label: Label
var credits_label: Label
var days_label: Label
var location_label: Label
var moon_label: Label
var prompt_label: Label
var held_label: Label
var fps_label: Label
var voice_label: Label
var radar_label: Label
var _voice_t := 0.0
var notice_box: Control
var vignette: ColorRect
var world = null
var player = null

func bind(player_ref, world_ref) -> void:
	player = player_ref
	world = world_ref
	_build()
	player.connect("health_changed", self, "_on_health")
	player.connect("stamina_changed", self, "_on_stamina")
	player.connect("battery_changed", self, "_on_battery")
	player.connect("prompt_changed", self, "_on_prompt")
	player.connect("held_changed", self, "_on_held")
	GameState.connect("quota_changed", self, "_refresh_economy")
	GameState.connect("credits_changed", self, "_refresh_economy")
	GameState.connect("days_changed", self, "_refresh_economy")
	GameState.connect("scrap_changed", self, "_refresh_economy")
	_refresh_economy()

func _build() -> void:
	root = Control.new()
	root.set_script(DesignCanvas)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	vignette = ColorRect.new()
	vignette.color = Color(0.6, 0.05, 0.05, 0.0)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Layout.at(vignette, 0, 0, DesignCanvas.DESIGN.x, DesignCanvas.DESIGN.y)
	root.add_child(vignette)

	location_label = UIKit.label("SHIP", 20, UIKit.ACCENT, true)
	Layout.at(location_label, 22, 18, 500, 28)
	root.add_child(location_label)
	moon_label = UIKit.label("MOON: -", 16, UIKit.TEXT_DIM, true)
	Layout.at(moon_label, 22, 48, 500, 22)
	root.add_child(moon_label)
	quota_label = UIKit.label("QUOTA 0 / 0", 18, UIKit.TEXT, true)
	Layout.at(quota_label, 22, 72, 400, 25)
	root.add_child(quota_label)
	credits_label = UIKit.label("CREDITS 0", 18, UIKit.WARN, true)
	Layout.at(credits_label, 22, 98, 400, 25)
	root.add_child(credits_label)
	days_label = UIKit.label("DAYS 3", 18, UIKit.TEXT, true)
	Layout.at(days_label, 22, 124, 400, 25)
	root.add_child(days_label)

	health_bar = UIKit.bar(Color(0.85, 0.25, 0.22), 12)
	stamina_bar = UIKit.bar(Color(0.35, 0.8, 0.55), 8)
	battery_bar = UIKit.bar(Color(0.95, 0.8, 0.35), 8)
	health_label = UIKit.label("HEALTH 100", 14, UIKit.TEXT_DIM, true)
	stamina_label = UIKit.label("STAMINA 100", 14, UIKit.TEXT_DIM, true)
	battery_label = UIKit.label("BATTERY 100%", 14, UIKit.TEXT_DIM, true)
	Layout.at(health_label, 22, 566, 220, 20)
	Layout.at(health_bar, 22, 586, 220, 12)
	Layout.at(stamina_label, 22, 600, 220, 20)
	Layout.at(stamina_bar, 22, 620, 220, 8)
	Layout.at(battery_label, 22, 630, 220, 20)
	Layout.at(battery_bar, 22, 652, 220, 8)
	root.add_child(health_label)
	root.add_child(health_bar)
	root.add_child(stamina_label)
	root.add_child(stamina_bar)
	root.add_child(battery_label)
	root.add_child(battery_bar)

	prompt_label = UIKit.label("", 20, UIKit.ACCENT, false, true)
	prompt_label.align = Label.ALIGN_CENTER
	Layout.at(prompt_label, 440, 556, 400, 30)
	root.add_child(prompt_label)

	held_label = UIKit.label("", 16, UIKit.TEXT_DIM, true)
	held_label.align = Label.ALIGN_RIGHT
	Layout.at(held_label, 900, 686, 358, 22)
	root.add_child(held_label)

	fps_label = UIKit.label("", 14, UIKit.TEXT_DIM, true)
	fps_label.align = Label.ALIGN_RIGHT
	Layout.at(fps_label, 1000, 18, 258, 20)
	root.add_child(fps_label)

	radar_label = UIKit.label("", 15, UIKit.ACCENT, true)
	radar_label.visible = false
	Layout.at(radar_label, 22, 664, 520, 22)
	root.add_child(radar_label)

	voice_label = UIKit.label("VOICE  OFFLINE", 15, UIKit.TEXT_DIM, true)
	Layout.at(voice_label, 22, 688, 400, 22)
	root.add_child(voice_label)

	notice_box = Control.new()
	notice_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Layout.at(notice_box, 420, 90, 440, 110)
	root.add_child(notice_box)

func _on_health(hp: float, max_hp: float) -> void:
	health_bar.value = hp / max_hp * 100.0
	health_label.text = "HEALTH %d" % int(hp)
	health_label.add_color_override("font_color", UIKit.DANGER if hp < 35 else UIKit.TEXT_DIM)
	if hp < 35:
		var t = Tween.new()
		add_child(t)
		t.interpolate_property(vignette, "color", Color(0.6, 0.05, 0.05, 0.35), Color(0.6, 0.05, 0.05, 0.0), 0.6)
		t.start()
		yield(t, "tween_all_completed")
		t.queue_free()

func _on_stamina(value: float) -> void:
	stamina_bar.value = value
	stamina_label.text = "STAMINA %d" % int(value)

func _on_battery(value: float) -> void:
	battery_bar.value = value
	battery_label.text = "BATTERY %d%%" % int(value)
	battery_label.add_color_override("font_color", UIKit.DANGER if value < 20.0 else UIKit.TEXT_DIM)

func _on_prompt(text: String) -> void:
	prompt_label.text = ("[E] " + text) if text != "" else ""

func _on_held(item) -> void:
	if item == null:
		held_label.text = ""
	else:
		held_label.text = "CARRYING %s  %d cr  %.1f kg" % [String(item.display_name).to_upper(), int(item.value), float(item.mass_kg)]

func _refresh_economy() -> void:
	quota_label.text = "QUOTA %d / %d" % [GameState.sold_this_cycle, GameState.quota]
	credits_label.text = "CREDITS %d" % GameState.credits
	days_label.text = "DAYS LEFT %d" % GameState.days_left

# Which way a monster is, relative to where you are looking. Public so the
# tests can check the readout without a live monster.
static func radar_bearing(rel: Vector3) -> String:
	if abs(rel.x) > abs(rel.z):
		return "RIGHT" if rel.x > 0.0 else "LEFT"
	return "AHEAD" if rel.z < 0.0 else "BEHIND"

func _update_radar() -> void:
	if radar_label == null:
		return
	if GameState.equipment_count("radar") <= 0 or world == null or world.player == null or world.monsters == null:
		radar_label.visible = false
		return
	var origin: Vector3 = world.player.global_transform.origin
	var best = null
	var best_d := 1e9
	var count := 0
	for m in world.monsters:
		if not is_instance_valid(m):
			continue
		var d: float = m.global_transform.origin.distance_to(origin)
		if d > 30.0:
			continue
		count += 1
		if d < best_d:
			best_d = d
			best = m
	radar_label.visible = true
	if best == null:
		radar_label.text = "RADAR  CLEAR"
		return
	var rel: Vector3 = world.player.global_transform.xform_inv(best.global_transform.origin)
	radar_label.text = "RADAR  %.1f m %s  %d IN RANGE" % [best_d, radar_bearing(rel), count]

# Voice status: mic state plus the level of the loudest crewmate frame heard
# in the last moment, so a player can tell a dead mic from a quiet crewmate.
func _process(delta: float) -> void:
	_voice_t += delta
	if _voice_t < 0.2:
		return
	_voice_t = 0.0
	_update_radar()
	if voice_label == null or world == null:
		return
	var v = world.get_node_or_null("Voice")
	if v == null:
		voice_label.text = "VOICE  OFFLINE"
		return
	if not v.capture_ok:
		voice_label.text = "VOICE  NO MIC"
		voice_label.add_color_override("font_color", UIKit.TEXT_DIM)
		return
	if v.frames_received > 0:
		voice_label.text = "VOICE  MIC LIVE  HEARD %.1f dB" % v.last_volume_db
		voice_label.add_color_override("font_color", UIKit.ACCENT)
	else:
		voice_label.text = "VOICE  MIC LIVE  HOLD V TO TALK"
		voice_label.add_color_override("font_color", UIKit.TEXT_DIM)

func set_location(text: String) -> void:
	location_label.text = text

func set_moon(text: String) -> void:
	moon_label.text = "MOON: " + text

func set_fps(value: int) -> void:
	fps_label.text = "%d FPS" % value

func notify(text: String) -> void:
	var l = UIKit.label(text, 18, UIKit.ACCENT, true)
	l.align = Label.ALIGN_CENTER
	Layout.at(l, 0, notice_box.get_child_count() * 26.0, 440, 24)
	notice_box.add_child(l)
	var t = Tween.new()
	add_child(t)
	t.interpolate_property(l, "modulate", Color(1, 1, 1, 1), Color(1, 1, 1, 0), 1.2, Tween.TRANS_SINE, Tween.EASE_IN, 2.6)
	t.start()
	yield(t, "tween_all_completed")
	l.queue_free()
	t.queue_free()
