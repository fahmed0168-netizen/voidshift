extends Node
func _ready():
	var r = Node.new()
	r.name = "SeamProbe2"
	r.set_script(load("res://tests/SeamProbe2.gd"))
	get_tree().root.call_deferred("add_child", r)
