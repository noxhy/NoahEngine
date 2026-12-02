extends Event
class_name CameraPositionEvent

var marker_index: int
var duration: String = "4s"
var easing: String = "classic"

func get_id() -> StringName:
	return &"camera_position"

func get_icon() -> Texture:
	return load("res://addons/at-icons/animation/film_camera.svg")

func get_description() -> StringName:
	return &"Moves a camera towards a marker, copying its positon and rotation."

func get_category() -> StringName:
	return &'Camera'

func do(scene: Node) -> void:
	if scene is BasicSong:
		if scene.camera_positions.is_empty():
			printerr('(%s): no scene camera_positions exist' % scene.name)
			return
		
		if scene.playstate and scene.camera:
			var rate: float = 1.0
			rate = scene.playstate.song_speed
			var dur: float = NoahTools.string_to_time(duration) / rate
			
			if !should_do(max(dur, GameManager.conductor.seconds_per_step)):
				seek(GameManager.song_position, scene)
				return
			
			var delta: float = GameManager.song_position - time
			# Compensation for starting in the middle of the event
			if delta < dur:
				dur -= delta
			
			var index: int = marker_index
			if scene.camera_positions.size() < index:
				printerr("(Song): Marker does not exist at index: ", index)
				return
			
			var marker: Node = scene.camera_positions[index]
			if easing.to_lower() == "classic":
				scene.camera.go_to_marker(marker)
			else:
				if scene.playstate:
					rate = scene.playstate.song_speed
					scene.camera.tween_to_marker(marker, dur, easing)

func seek(seek_time: float, scene: Node) -> void:
	if scene is BasicSong:
		if scene.camera_positions.is_empty():
			printerr('(%s): no scene camera_positions exist' % scene.name)
			return
		
		var rate: float = 1.0
		if scene.playstate and scene.camera:
			rate = scene.playstate.song_speed
			var dur: float = NoahTools.string_to_time(duration) / rate
			var delta: float = seek_time - time
			var marker: Node = scene.camera_positions[marker_index]
			# Before event starts
			if delta < 0:
				return
			# During event duration
			elif delta < dur:
				if scene.camera.is_valid_marker(marker):
					var tween_packet: Array = NoahTools._tween_options[easing]
					var position = Tween.interpolate_value(scene.camera.get_position(), marker.global_position, delta, dur, tween_packet[0], tween_packet[1])
					var rotation = Tween.interpolate_value(scene.camera.get_rotation(), marker.global_rotation, delta, dur, tween_packet[0], tween_packet[1])
					scene.camera.snap_to(position, rotation)
			# After Event
			else:
				scene.camera.snap_to_marker(marker)
