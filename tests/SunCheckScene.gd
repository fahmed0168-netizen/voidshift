extends Node
func _ready():
	var r = Node.new()
	r.name = "SunCheck"
	r.set_script(load("res://tests/SunCheck.gd"))
	get_tree().root.call_deferred("add_child", r)
