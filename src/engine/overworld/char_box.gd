class_name CharBox
extends CharSign
## Port of objects/char_box (Create_0, Other_10, Step_0): the item box. Asks the reference
## choice prompt, then opens the box UI when the player picked "Yes" (choice 0).

## Other_10.gml dialog text, verbatim. NOTE: the backtick-wrapped TMP is part of the reference
## string (text typer macro), not a typo.
const BoxPrompt : String = "* Use the box?&&         {instant true}{choice 0}Yes         {choice 1}No{choice `TMP`}{pause}{end}"

## ui_box creation request (the GML created the ui_box instance directly).
signal box_requested

var _promptReady : bool = false


func interact() -> void:
	if TextPresenterHook.presenter == null:
		push_warning("CharBox: no ITextPresenter wired; cannot ask the box question.")
		return

	TextPresenterHook.show(BoxPrompt)
	_promptReady = true


func _physics_process(delta: float) -> void:
	_poll_dialog_closed()
	super._physics_process(delta)


## Step_0.gml: if(!instance_exists(ui_dialog) && ready) { ... Player_GetTextTyperChoice() ... }.
## The check is purely instantaneous: there is no grace period, and the choice is accepted on the
## very first physics tick where no presenter is busy. `_promptReady` mirrors the reference's
## ready = false on Create; interact() sets it when the prompt is shown.
func _poll_dialog_closed() -> void:
	if not _promptReady:
		return
	if TextPresenterHook.is_busy():
		return

	_promptReady = false

	var choice : int = TextPresenterHook.last_choice()
	if choice < 0:
		choice = OverworldBridge.temp_get_int(Flags.TempTextTyperChoice, -1)

	if choice == 0:
		box_requested.emit()
