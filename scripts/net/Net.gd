extends Node
# Co-op transport. ENet carries the game, UDP broadcast carries LAN discovery,
# UPnP asks the router for a port mapping, and when that fails the host's public
# IP and port are handed back so the crew can forward it by hand. There is no
# relay: a host is either reachable or it is not.

signal roster_changed
signal peer_joined(id, name)
signal peer_left(id)
signal host_result(ok, message)
signal join_result(ok, message)
signal public_ip_found(ip)
signal lan_updated
signal state_received(id, pos, yaw, crouch, held)
signal scrap_taken(id)
signal voice_frame(id, data)
signal seed_received(value)

const GAME_PORT := 47811
const DISCOVERY_PORT := 47812
const MAGIC := "VOIDSHIFT1"
const MAX_PLAYERS := 4

var is_host := false
var is_client := false
var port := GAME_PORT
var player_name := "CREW"
var my_id := 0
var public_ip := ""
var upnp_ok := false
var upnp_message := "not tried"
var names := {}
var lan_hosts := {}
var host_seed := 0
var relayed := 0

var _disc: PacketPeerUDP = null
var _bcast: PacketPeerUDP = null
var _timer := 0.0
var _http: HTTPRequest = null

func _ready():
	set_process(true)
	_http = HTTPRequest.new()
	add_child(_http)
	_http.connect("request_completed", self, "_on_http_done")

func active() -> bool:
	return is_host or is_client

func peer_count() -> int:
	return names.size()

func host_game(p: int = GAME_PORT) -> void:
	var peer = NetworkedMultiplayerENet.new()
	var err = peer.create_server(p, MAX_PLAYERS - 1)
	if err != OK:
		emit_signal("host_result", false, "Could not open UDP port %d - another program may have it" % p)
		return
	get_tree().set_network_peer(peer)
	get_tree().connect("network_peer_connected", self, "_on_peer_connected")
	get_tree().connect("network_peer_disconnected", self, "_on_peer_disconnected")
	is_host = true
	is_client = false
	port = p
	my_id = 1
	names = {1: player_name}
	_attempt_upnp()
	_open_broadcast()
	emit_signal("roster_changed")
	emit_signal("host_result", true, "Hosting on UDP %d" % p)

func join_game(address: String, p: int = GAME_PORT) -> void:
	if address.strip_edges() == "":
		emit_signal("join_result", false, "Enter the host's IP first")
		return
	var peer = NetworkedMultiplayerENet.new()
	var err = peer.create_client(address.strip_edges(), p)
	if err != OK:
		emit_signal("join_result", false, "Could not start a client to %s:%d" % [address, p])
		return
	get_tree().set_network_peer(peer)
	get_tree().connect("connected_to_server", self, "_on_connected")
	get_tree().connect("connection_failed", self, "_on_connection_failed")
	get_tree().connect("server_disconnected", self, "_on_server_disconnected")
	get_tree().connect("network_peer_connected", self, "_on_peer_connected")
	get_tree().connect("network_peer_disconnected", self, "_on_peer_disconnected")
	is_client = true
	is_host = false
	port = p
	emit_signal("join_result", true, "Connecting to %s:%d" % [address, p])

func leave() -> void:
	if get_tree().has_network_peer():
		get_tree().set_network_peer(null)
	is_host = false
	is_client = false
	names = {}
	my_id = 0
	emit_signal("roster_changed")

func _on_connected() -> void:
	my_id = get_tree().get_network_unique_id()
	rpc_id(1, "register_name", player_name)
	emit_signal("join_result", true, "Connected to the host")
	emit_signal("roster_changed")

func _on_connection_failed() -> void:
	is_client = false
	emit_signal("join_result", false, "No host answered on that address")

func _on_server_disconnected() -> void:
	is_client = false
	names = {}
	emit_signal("join_result", false, "Lost the host")
	emit_signal("roster_changed")

func _on_peer_connected(id: int) -> void:
	emit_signal("peer_joined", id, String(names.get(id, "CREW")))

func _on_peer_disconnected(id: int) -> void:
	names.erase(id)
	emit_signal("peer_left", id)
	if is_host:
		rpc("net_roster", names)
	emit_signal("roster_changed")

remote func register_name(name_text: String) -> void:
	var id = get_tree().get_rpc_sender_id()
	names[id] = name_text.strip_edges().to_upper()
	if names[id] == "":
		names[id] = "CREW"
	rpc("net_roster", names)
	# Hand the newcomer the run seed straight away; do not make them ask.
	if is_host:
		rpc_id(id, "net_seed", host_seed)
	emit_signal("peer_joined", id, String(names[id]))
	emit_signal("roster_changed")

remote func request_seed() -> void:
	rpc_id(get_tree().get_rpc_sender_id(), "net_seed", host_seed)

remote func net_seed(s: int) -> void:
	host_seed = s
	emit_signal("seed_received", s)

remote func net_roster(d: Dictionary) -> void:
	names = d
	emit_signal("roster_changed")

# Movement: clients send to the host, the host fans it out to everyone.
remote func net_state(id: int, pos: Vector3, yaw: float, crouch: bool, held: String) -> void:
	if is_host:
		relayed += 1
		rpc("net_state", id, pos, yaw, crouch, held)
		# rpc() does not loop back to the server, so apply the crewmate's own
		# position here as well or the host never sees them move.
		emit_signal("state_received", id, pos, yaw, crouch, held)
	else:
		emit_signal("state_received", id, pos, yaw, crouch, held)

func broadcast_state(pos: Vector3, yaw: float, crouch: bool = false, held: String = "") -> void:
	if not active() or my_id == 0:
		return
	if is_host:
		rpc_unreliable("net_state", my_id, pos, yaw, crouch, held)
	else:
		rpc_unreliable_id(1, "net_state", my_id, pos, yaw, crouch, held)

# --- Proximity voice ---------------------------------------------------------

func send_voice(data: PoolByteArray) -> void:
	if not active() or my_id == 0 or data.size() == 0:
		return
	if is_host:
		rpc_unreliable("net_voice", my_id, data)
	else:
		rpc_unreliable_id(1, "net_voice", my_id, data)

remote func net_voice(id: int, data: PoolByteArray) -> void:
	if is_host:
		rpc_unreliable("net_voice", id, data)
	emit_signal("voice_frame", id, data)

# --- Shared loot --------------------------------------------------------------

func announce_scrap_taken(id: int) -> void:
	if is_host:
		rpc("net_scrap_taken", id)

remote func net_scrap_taken(id: int) -> void:
	if is_host:
		rpc("net_scrap_taken", id)
	emit_signal("scrap_taken", id)

# --- Shared ship hold ---------------------------------------------------------

func broadcast_ship_scrap(list: Array) -> void:
	if is_host:
		rpc("net_ship_scrap", list)

func broadcast_econ() -> void:
	if is_host:
		rpc("net_econ", GameState.credits, GameState.quota, GameState.sold_this_cycle, GameState.days_left, GameState.cycle)

remote func net_ship_scrap(list: Array) -> void:
	if not is_host:
		GameState.apply_ship_scrap(list)

remote func net_econ(c: int, q: int, sold: int, days: int, cyc: int) -> void:
	if not is_host:
		GameState.apply_econ(c, q, sold, days, cyc)

remote func net_deposit(entry: Dictionary) -> void:
	if not is_host:
		return
	GameState.deposit_scrap(entry)
	rpc("net_ship_scrap", GameState.ship_scrap)

remote func net_sell_request() -> void:
	if not is_host:
		return
	GameState.sell_all()
	rpc("net_ship_scrap", GameState.ship_scrap)
	broadcast_econ()

# --- LAN discovery -----------------------------------------------------------

func _open_broadcast() -> void:
	if _bcast == null:
		_bcast = PacketPeerUDP.new()
	_bcast.set_broadcast_enabled(true)
	_bcast.set_dest_address("255.255.255.255", DISCOVERY_PORT)

func listen_for_lan() -> void:
	if _disc != null:
		return
	_disc = PacketPeerUDP.new()
	var err = _disc.listen(DISCOVERY_PORT, "*")
	if err != OK:
		print("VOIDSHIFT: discovery listener could not bind UDP %d (err %d)" % [DISCOVERY_PORT, err])
		_disc = null

func _process(delta):
	if is_host and _bcast != null:
		_timer -= delta
		if _timer <= 0.0:
			_timer = 2.0
			var msg = "%s|%s|%d" % [MAGIC, player_name, port]
			for target in broadcast_targets():
				_bcast.set_dest_address(target, DISCOVERY_PORT)
				_bcast.put_packet(msg.to_utf8())
	if _disc != null:
		var got = false
		while _disc.get_available_packet_count() > 0:
			var data = _disc.get_packet().get_string_from_utf8()
			var parts = data.split("|")
			if parts.size() == 3 and parts[0] == MAGIC:
				var addr = _disc.get_packet_ip()
				lan_hosts[addr] = {"name": parts[1], "port": int(parts[2]), "at": OS.get_ticks_msec()}
				got = true
		var now = OS.get_ticks_msec()
		for a in lan_hosts.keys():
			if now - int(lan_hosts[a]["at"]) > 7000:
				lan_hosts.erase(a)
				got = true
		if got:
			emit_signal("lan_updated")

# The global broadcast address is not routable everywhere (and never in a
# container), so also aim at each interface's own subnet broadcast and at
# loopback, which is how a second copy of the game on the same machine finds a
# host.
func broadcast_targets() -> Array:
	var out = ["255.255.255.255", "127.0.0.1"]
	for a in IP.get_local_addresses():
		if a.find(".") > 0 and not a.begins_with("127."):
			var parts = a.split(".")
			if parts.size() == 4:
				var sub = "%s.%s.%s.255" % [parts[0], parts[1], parts[2]]
				if not out.has(sub):
					out.append(sub)
	return out

func lan_list() -> Array:
	var out = []
	for a in lan_hosts.keys():
		out.append({"address": a, "name": String(lan_hosts[a]["name"]), "port": int(lan_hosts[a]["port"])})
	return out

# --- Reachability ------------------------------------------------------------

func _attempt_upnp() -> void:
	var upnp = UPNP.new()
	var err = upnp.discover()
	if err != UPNP.UPNP_RESULT_SUCCESS:
		upnp_ok = false
		upnp_message = "No router answered UPnP, forward UDP %d by hand" % port
		_query_public_ip()
		return
	var gw = upnp.get_gateway()
	if gw == null or not gw.is_valid_gateway():
		upnp_ok = false
		upnp_message = "Router found but it is not a usable gateway, forward UDP %d by hand" % port
		_query_public_ip()
		return
	var map_err = upnp.add_port_mapping(port, port, "VOIDSHIFT", "UDP")
	if map_err != UPNP.UPNP_RESULT_SUCCESS:
		upnp_ok = false
		upnp_message = "Router refused the UDP %d mapping, forward it by hand" % port
		_query_public_ip()
		return
	upnp_ok = true
	upnp_message = "Router opened UDP %d for the crew" % port
	var ext = upnp.query_external_address()
	if ext != null and String(ext).strip_edges() != "":
		public_ip = String(ext).strip_edges()
		emit_signal("public_ip_found", public_ip)
	else:
		_query_public_ip()

func _query_public_ip() -> void:
	if _http == null:
		return
	var err = _http.request("https://api.ipify.org")
	if err != OK:
		return

func _on_http_done(result: int, code: int, _headers, body: PoolByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	var ip = body.get_string_from_utf8().strip_edges()
	if ip != "" and ip.length() <= 45:
		public_ip = ip
		emit_signal("public_ip_found", public_ip)
