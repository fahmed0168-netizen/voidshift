extends Node
# Shared material library. The world builds it once per scene; runtime-spawned
# objects (scrap, monsters) borrow it instead of building their own.

var library = null

func set_library(lib) -> void:
	library = lib

func get_library():
	return library
