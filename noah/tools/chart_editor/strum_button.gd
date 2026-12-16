extends HBoxContainer

signal move_bound_left(strum_id: int)
signal move_bound_right(strum_id: int)
signal updated
signal opened
signal closed
signal deleted

@export var id: int
@export var track: int

@onready var main_button: Button = $Button

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	_on_window_about_to_popup()
	$Window.add_to_group(&"windows")
	await get_tree().create_timer(0.0).timeout
	$"Move Lane Left".custom_minimum_size.x = size.x / 4
	$"Move Lane Right".custom_minimum_size.x = size.x / 4


func _on_button_pressed() -> void:
	$Window.popup()


func _on_save_button_pressed() -> void:
	EditorResources.strumlines[id].name = %"Strum ID".text
	track = %"Vocal Track".value
	EditorResources.strumlines[id].audio_track = track
	
	$Window.hide()
	emit_signal(&"updated")


func _on_window_close_requested() -> void:
	$Window.hide()
	emit_signal(&"closed")


func _on_move_lane_left_pressed() -> void:
	emit_signal(&"move_bound_left", id)
func _on_move_lane_right_pressed() -> void:
	emit_signal(&"move_bound_right", id)


func _on_window_about_to_popup() -> void:
	$Button.text = EditorResources.strumlines[id].name
	%"Vocal Track".min_value = 0
	if EditorResources.song != null:
		%"Vocal Track".max_value = EditorResources.song.vocals.size() - 1
	%"Vocal Track".value = EditorResources.strumlines[id].audio_track
	%"Strum ID".text = EditorResources.strumlines[id].name
	emit_signal(&"opened")

func file_dailog_gui_focus_changed(node: Control) -> void:
	emit_signal(&"gui_focus_changed", node)


func _on_confirmation_dialog_confirmed() -> void:
	EditorResources.strumlines.remove_at(id)
	emit_signal(&"deleted")


func _on_delete_button_pressed() -> void:
	$Window/Panel/MarginContainer/VBoxContainer/VBoxContainer/Button/ConfirmationDialog.popup()


func _on_confirmation_dialog_about_to_popup() -> void:
	SoundManager.tool_open_window.play()
