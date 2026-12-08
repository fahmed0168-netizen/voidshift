extends Node
# Listens for crew broadcasts on the discovery port and prints what it heard.

func _ready():
	Net.player_name = "PROBE"
	Net.listen_for_lan()
	call_deferred("_run")

func _run():
	for i in range(300):
		yield(get_tree(), "idle_frame")
		if i % 30 == 0:
			print("PROBE t=%d heard=%s" % [i, String(Net.lan_list())])
	print("PROBE FINAL %s" % String(Net.lan_list()))
	get_tree().quit(0)
