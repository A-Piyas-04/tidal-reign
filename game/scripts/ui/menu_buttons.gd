class_name MenuButtons
extends RefCounted
## Menu entries that sound and behave the same everywhere.


static func add(parent: Container, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(380, 56)
	wire(button)
	button.pressed.connect(func() -> void:
		Audio.play(&"ui_confirm")
		action.call())
	parent.add_child(button)
	return button


## Focus follows the mouse, so only one entry is ever lit.
static func wire(button: BaseButton) -> void:
	button.mouse_entered.connect(func() -> void:
		if not button.disabled:
			button.grab_focus())
	button.focus_entered.connect(func() -> void: Audio.play(&"ui_move"))
