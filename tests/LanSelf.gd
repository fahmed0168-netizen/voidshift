extends Node
# One process: host (which broadcasts) and listen at the same time, so the
# discovery path is exercised without needing a second machine.

func _ready():
	Net.player_name = "SELF"
	Net.host_game(47899)
	Net.listen_for_lan()
	print("targets=", String(Net.broadcast_targets()))
	call_deferred("_run")

func _run():
	for i in range(120):
		yield(get_tree(), "idle_frame")
	print("SELF heard=", String(Net.lan_list()))
	get_tree().quit(0)
