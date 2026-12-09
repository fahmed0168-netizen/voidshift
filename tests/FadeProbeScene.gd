extends Node
func _ready():
	var r = Node.new()
	r.name = "FadeProbe"
	r.set_script(load("res://tests/FadeProbe.gd"))
	get_tree().root.call_deferred("add_child", r)
