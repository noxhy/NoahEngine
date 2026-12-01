extends Event
class_name CameraPositionEvent

var marker_index: int
var duration: String = "0"
var easing: String = "CLASSIC"

func get_id() -> StringName:
	return &"camera_position"

func get_icon() -> Texture:
	return load("res://addons/at-icons/animation/film_camera.svg")

func get_description() -> StringName:
	return &"Moves a camera towards a marker, copying its positon and rotation."

func do(scene: Node) -> void:
	if scene is BasicSong:
		if scene.camera_positions.is_empty():
			printerr('(Song): no scene.camera_positions exist')
			return
		
		if scene.camera:
			var index: int = marker_index
			
			if scene.camera_positions.size() < index:
				printerr("(Song): Marker does not exist at index: ", index)
				return
			
			var marker: Node = scene.camera_positions[index]
			
			if easing.is_empty():
				easing = "classic"
			
			if easing.to_lower() == "classic":
				scene.camera.go_to_marker(marker)
			else:
				var rate: float = 1.0
				if scene.playstate:
					rate = scene.playstate.song_speed
					scene.camera.tween_to_marker(marker, NoahTools.string_to_time(duration) / rate, easing)

func seek(seek_time: float, scene: Node) -> void:
	if scene is BasicSong:
		var rate: float = 1.0
		if scene.playstate:
			rate = scene.playstate.song_speed
			var dur: float = NoahTools.string_to_time(duration) / rate
			var delta: float = seek_time - time
			
			# Before event starts
			if delta < 0:
				return
			# During event duration
			elif delta < dur:
				var marker: Node = scene.camera_positions[marker_index]
				if scene.camera.is_valid_marker(marker):
					var tween_packet: Array = NoahTools._tween_options[easing]
					Tween.interpolate_value(scene.camera.global_position, marker.global_position, delta, dur, tween_packet[0], tween_packet[1])
			# After Event
			else:
				scene.camera.snap_to_marker(marker_index)
