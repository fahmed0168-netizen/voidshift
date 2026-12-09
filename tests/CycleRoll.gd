extends Node
func _ready():
	var r = Node.new()
	r.name = "CycleRunner"
	r.set_script(load("res://tests/CycleRunner.gd"))
	get_tree().root.call_deferred("add_child", r)
