class_name GameService
extends Node
## Base class for the engine's global services. Each service is an autoload child of
## GameBootstrap, survives scene changes, and can be reset for restarts and demos.

var boot : GameBootstrap = null


func _enter_tree() -> void:
	# GameBootstrap sets `boot` before adding the service; fall back to the singleton.
	if boot == null:
		boot = GameBootstrap.instance


## Called once, in the order declared by GameBootstrap.
func init() -> void:
	pass


## Called before the first frame and by GameBootstrap.reset().
func reset() -> void:
	pass


## Optional teardown for services that hold native resources.
func uninit() -> void:
	pass
