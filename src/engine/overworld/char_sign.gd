class_name CharSign
extends Char
## Port of objects/char_sign (Create_0, Other_10): a non-moving interactable that turns to
## face the player and hands its text to the dialog system (Dialog_Add + Dialog_Start).

## text: message shown on interaction (reference variable, set per room instance).
@export var text : String = ""


func _ready() -> void:
	# Create_0.gml: dir_locked = true.
	dir_locked = true
	super._ready()


func interact() -> void:
	super.interact()

	# Other_10.gml: event_inherited(); Dialog_Add(text); Dialog_Start(); - unconditional, so an
	# empty text still opens the box (and waits for Confirm to close).
	TextPresenterHook.show(text)
