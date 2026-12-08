extends Node
# Does a UDP packet actually make it from one socket to another inside this
# container? Isolates the framework from my discovery code.

func _ready():
	var rx = PacketPeerUDP.new()
	var err = rx.listen(47812, "*")
	print("listen err=", err)
	var tx = PacketPeerUDP.new()
	tx.set_broadcast_enabled(true)
	tx.set_dest_address("127.0.0.1", 47812)
	print("put 127 err=", tx.put_packet("hello-loop".to_utf8()))
	var tx2 = PacketPeerUDP.new()
	tx2.set_broadcast_enabled(true)
	tx2.set_dest_address("255.255.255.255", 47812)
	print("put bcast err=", tx2.put_packet("hello-bcast".to_utf8()))
	call_deferred("_check", rx)

func _check(rx):
	for i in range(30):
		yield(get_tree(), "idle_frame")
	print("packets=", rx.get_available_packet_count())
	while rx.get_available_packet_count() > 0:
		print("  got ", rx.get_packet().get_string_from_utf8(), " from ", rx.get_packet_ip())
	get_tree().quit(0)
