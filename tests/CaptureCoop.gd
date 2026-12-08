extends Node
# Renders the co-op panel of the main menu for the release notes.

var menu = null

func _ready():
	menu = load("res://scenes/MainMenu.tscn").instance()
	add_child(menu)
	call_deferred("_run")

func _run():
	for i in range(4):
		yield(get_tree(), "idle_frame")
	menu._on_coop()
	for i in range(8):
		yield(get_tree(), "idle_frame")
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	var err = img.save_png("user://shot7_coop.png")
	print("saved shot7_coop.png err=", err)
	get_tree().quit(0)
