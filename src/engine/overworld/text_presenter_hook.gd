class_name TextPresenterHook
extends RefCounted
## Static access point for the overworld's text presenter (the reference objects referenced the
## global ui_dialog instance instead). The scene layer sets presenter once when it creates the
## text UI.
##
## The C# port declared an <c>ITextPresenter</c> interface; GDScript has no interfaces, so the
## presenter (UiRuntime, a Node) is held untyped here and duck-types:
##   show_text(text : String) -> void
##   is_busy : bool            (property)
##   last_choice : int         (property)

## The text typer used by every overworld interactable; null until the scene layer wires it.
static var presenter : Variant = null

static var _warned_missing : bool = false


## Hands text to the presenter, warning once when none is wired.
static func show(text : String) -> void:
	var current : Variant = presenter
	if current == null:
		if not _warned_missing:
			_warned_missing = true
			push_warning("Overworld: no text presenter wired (TextPresenterHook.presenter); text is being dropped.")
		return

	current.show_text(text)


## Ports instance_exists(ui_dialog); false when no presenter is wired.
static func is_busy() -> bool:
	return presenter.is_busy if presenter != null else false


## Ports Player_GetTextTyperChoice(); -1 when no choice is available.
static func last_choice() -> int:
	return presenter.last_choice if presenter != null else -1
