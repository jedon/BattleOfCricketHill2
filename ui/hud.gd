class_name HUD
extends CanvasLayer
## In-game HUD: mode, reload, objective, crosshair, and mission outcome banner.

const VICTORY_TEXT := "VICTORY — British abandon the anchorage"
const DEFEAT_TEXT := "DEFEAT — Battery silenced"
const SHIP_ABANDONED_OBJECTIVE := "British ship abandoning the anchorage!"

@onready var mode_label: Label = %ModeLabel
@onready var reload_label: Label = %ReloadLabel
@onready var objective_label: Label = %ObjectiveLabel
@onready var banner_label: Label = %BannerLabel
@onready var crosshair: Control = %Crosshair

var _objective_flash_tween: Tween


func _ready() -> void:
	banner_label.hide()
	if crosshair:
		crosshair.hide()
	MissionBus.victory.connect(_on_victory)
	MissionBus.defeat.connect(_on_defeat)
	MissionBus.ship_abandoned.connect(_on_ship_abandoned)


func set_mode(mode_name: String) -> void:
	mode_label.text = mode_name


func set_reload(progress: float) -> void:
	var clamped := clampf(progress, 0.0, 1.0)
	if clamped >= 1.0:
		reload_label.text = ""
	else:
		reload_label.text = "Reload: %d%%" % int(clamped * 100.0)


func set_objective(text: String) -> void:
	objective_label.text = text


func _on_victory() -> void:
	banner_label.text = VICTORY_TEXT
	banner_label.show()


func _on_defeat() -> void:
	banner_label.text = DEFEAT_TEXT
	banner_label.show()


func _on_ship_abandoned(_ship: Node) -> void:
	_flash_objective(SHIP_ABANDONED_OBJECTIVE)


func _flash_objective(message: String) -> void:
	if _objective_flash_tween != null and _objective_flash_tween.is_valid():
		_objective_flash_tween.kill()
	objective_label.text = message
	objective_label.modulate = Color(1.5, 1.4, 0.7)
	_objective_flash_tween = create_tween()
	_objective_flash_tween.tween_property(objective_label, "modulate", Color.WHITE, 1.5)
