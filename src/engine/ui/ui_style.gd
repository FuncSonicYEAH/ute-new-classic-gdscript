class_name UiStyle
extends RefCounted
## Shared constants for the ported GUI objects. The reference engine draws every one of these
## objects from Draw GUI events, i.e. in screen space; here the visuals live under
## World.ui_layer instead of the room transform.

## Reference prefix used by ui_menu / ui_box / ui_save (instant, menu font, 2x, GUI).
static var MenuPrefix : String = "{gui true}{instant true}{shadow false}{font 1}{scale 2}{depth %d}" % int(DepthUi.Text)

## Same as MenuPrefix with the typewriter effect left enabled (ui_dialog).
static var DialogPrefix : String = "{gui true}{scale 2}{voice 0}{speed 2}{space_y 2}{shadow true}{depth %d}" % int(DepthUi.Text)

## Reference colours used by the Draw_64 events (white frame, black inset, grey hints).
static var White : Color = Color.WHITE

static var Black : Color = Color.BLACK

static var Gray : Color = Color(128.0 / 255.0, 128.0 / 255.0, 128.0 / 255.0)

## Reference c_red used for the empty inventory slots of ui_box.
static var Red : Color = Color(1.0, 0.0, 0.0)

## Reference colour used for the selected (yellow) menu entry.
static var Yellow : Color = Color(1.0, 1.0, 0.0)

## Reference c_dkgray, used for the disabled YES of the name confirmation page.
static var DarkGray : Color = Color(64.0 / 255.0, 64.0 / 255.0, 64.0 / 255.0)
