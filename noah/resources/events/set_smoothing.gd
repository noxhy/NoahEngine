extends Event

var toggled: bool = true
#"set_smoothing": {
		#"parameters": ["Toggled"],
		#"description": "Toggles the zoom smoothing of the camera and ui."
	#},

func get_id() -> StringName:
	return &"set_smoothing"

func get_description() -> StringName:
	return &"Toggles the zoom smoothing of the camera and ui."

func get_category() -> StringName:
	return &'UI'

func do(scene: Node) -> void:
	if scene is BasicSong:
		if scene.camera:
			scene.camera.zoom_smoothing = toggled
		
		if scene.ui:
			scene.ui.zoom_smoothing = toggled

func seek(seek_time: float, scene: Node) -> void:
	do(scene)
