extends PanelContainer

signal selected
signal removed

var color: Color:
	set(v):
		$HBoxContainer/ColorPickerButton.color = v
		color = v
var track: int:
	set(v):
		track = v
		%"Track Name".editable = track != 0
		$HBoxContainer/ColorPickerButton.disabled = track == 0
		$"HBoxContainer/Remove Track".disabled = track == 0
var label: String:
	set(v):
		%"Track Name".text = v
		%"Track Name".tooltip_text = v
		
		label = v

func _ready() -> void:
	$HBoxContainer/ColorPickerButton.get_popup().add_to_group(&"windows")
	%"Track Name".get_menu().add_to_group(&"windows")

func _on_remove_track_pressed() -> void:
	if Input.is_action_pressed("shift"):
		emit_signal(&"removed")
	else:
		var dialog = ConfirmationDialog.new()
		pre_delete()
		
		var close_window = func():
			if dialog:
				dialog.queue_free()
			SoundManager.tool_close_window.play()
			post_we_are_safe_woohoo()
			
		var confirmed = func():
			emit_signal(&"removed")
			SoundManager.tool_close_window.play()
			
		
		dialog.unresizable = true
		dialog.size = Vector2i(380, 100)
		dialog.dialog_text = "Deleting track (%s) will remove all events associated with it. Are you sure?" % label
		dialog.dialog_autowrap = true
		dialog.canceled.connect(close_window)
		dialog.confirmed.connect(confirmed)
		dialog.add_to_group(&"windows")
		add_child(dialog)
		dialog.popup_centered()
		SoundManager.tool_open_window.play()

func pre_delete():
	modulate = Color(1, 0.3, 0.3,1)

func post_we_are_safe_woohoo():
	modulate = Color.WHITE


func _on_color_picker_button_color_changed(picked: Color) -> void:
	color = picked
	EditorResources.event_tracks[track].color = picked


func _on_track_name_text_submitted(new_text: String) -> void:
	EditorResources.event_tracks[track].name = new_text


func _on_select_track_pressed() -> void:
	emit_signal(&"selected")
