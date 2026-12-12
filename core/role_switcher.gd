class_name RoleSwitcher
extends Node
## Owns player role mode state (musket, cannon, order).

enum Mode { MUSKET, CANNON, ORDER }

signal mode_changed(mode: Mode)

var current_mode: Mode = Mode.MUSKET


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mode_musket"):
		set_mode(Mode.MUSKET)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("mode_cannon"):
		# Cannon mode requires walking up to a gun and activating it.
		var pawn := get_parent()
		if pawn and pawn.has_method("try_enter_cannon_mode"):
			if not pawn.call("try_enter_cannon_mode"):
				# Stay in current mode (usually musket) — do not soft-lock.
				pass
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("mode_order"):
		set_mode(Mode.ORDER)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("cycle_mode"):
		cycle_mode()
		get_viewport().set_input_as_handled()


func set_mode(mode: Mode) -> void:
	if current_mode == mode:
		return
	current_mode = mode
	mode_changed.emit(mode)


func cycle_mode() -> void:
	# Cycle musket <-> order; cannon is enter-only via interact / mode_cannon near a gun.
	if current_mode == Mode.ORDER:
		set_mode(Mode.MUSKET)
	elif current_mode == Mode.CANNON:
		set_mode(Mode.MUSKET)
	else:
		set_mode(Mode.ORDER)
