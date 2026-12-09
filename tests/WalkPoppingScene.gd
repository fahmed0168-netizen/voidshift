extends Node
func _ready():
	var r = Node.new()
	r.name = "WalkPopping"
	r.set_script(load("res://tests/WalkPopping.gd"))
	get_tree().root.call_deferred("add_child", r)
