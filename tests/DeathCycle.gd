extends Node
# Thin entry scene: the runner is parented to the tree root so a scene reload
# cannot free it mid-run.
func _ready():
	var r = Node.new()
	r.name = "DeathCycleRunner"
	r.set_script(load("res://tests/DeathCycleRunner.gd"))
	get_tree().root.call_deferred("add_child", r)
