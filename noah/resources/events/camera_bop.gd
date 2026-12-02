extends Event

var camera_amount: float = 0
var ui_amount: float = 0

func get_id() -> StringName:
	return &"camera_bop"

func get_description() -> StringName:
	return &"Bumps the camera and UI."

func get_icon() -> Texture:
	return load("res://addons/at-icons/animation/photo_camera.svg")

func get_category() -> StringName:
	return &"Camera"

func do(scene: Node) -> void:
	if scene is BasicSong and should_do():
		if scene.camera:
			var camera_bop: float = scene.playstate.camera_bop_strength.x
			if camera_amount:
				camera_bop = camera_amount
			
			scene.camera.bump(camera_bop)
		
		if scene.ui:
			var ui_bop: float = scene.playstate.ui_bop_strength.x
			if ui_amount:
				ui_bop = ui_amount
			
			scene.ui.bump(Vector2.ONE * ui_bop)

func seek(seek_time: float, scene: Node) -> void:
	var delta: float = seek_time - time
	
	if delta >= 0:
		do(scene)
