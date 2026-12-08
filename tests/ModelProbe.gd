extends Node

func _ready():
	var packed = load('res://assets/characters/worker/Worker_Male.gltf')
	if packed == null:
		print('LOAD FAILED')
		get_tree().quit(1)
		return
	var inst = packed.instance()
	add_child(inst)
	_dump(inst, 0)
	var ap = _find_ap(inst)
	if ap != null:
		print('ANIM PLAYER ', ap.get_path(), ' clips=', ap.get_animation_list())
	var sk = _find_skel(inst)
	if sk != null:
		print('SKELETON ', sk.get_path(), ' bones=', sk.get_bone_count())
		for i in range(sk.get_bone_count()):
			print('  bone ', i, ' ', sk.get_bone_name(i))
	get_tree().quit(0)

func _find_ap(n):
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r = _find_ap(c)
		if r != null:
			return r
	return null

func _find_skel(n):
	if n is Skeleton:
		return n
	for c in n.get_children():
		var r = _find_skel(c)
		if r != null:
			return r
	return null

func _dump(n, d):
	var pad = ''
	for i in range(d):
		pad += '  '
	print(pad, n.get_class(), ' ', n.get_name())
	if d < 3:
		for c in n.get_children():
			_dump(c, d + 1)
