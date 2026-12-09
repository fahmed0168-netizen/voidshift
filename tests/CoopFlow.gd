extends Node
# Bootstrap: puts a watcher under the tree root so it survives the scene change
# into the world, then does nothing else. The watcher drives the panel's calls.

func _ready():
	call_deferred("_spawn")

func _spawn():
	var w = Node.new()
	w.name = "CoopWatcher"
	w.set_script(load("res://tests/CoopWatcher.gd"))
	get_tree().get_root().add_child(w)
