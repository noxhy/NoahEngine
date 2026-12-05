extends Event

var speed: float = 1
var duration: String = "0s"

func get_id() -> StringName:
	return &"scroll_speed"

func get_icon() -> Texture:
	return load("res://addons/at-icons/node/fast_forward.svg")

func get_description() -> StringName:
	return &"Tweens the scroll speed of all strumlines."

func get_category() -> StringName:
	return &'Unsorted'

func do(scene: Node) -> void:
	if scene is BasicSong:
		if scene.playstate:
			var dur: float = NoahTools.string_to_time(duration) / scene.playstate.song_speed
			if !should_do(dur):
				seek(GameManager.song_position, scene)
			
			var new_speed: float = speed * SettingsManager.data.scroll_speed_scale
			scene.create_tween().tween_property(scene.playstate, ^"scroll_speed", new_speed, dur)

func seek(seek_time: float, scene: Node) -> void:
	var delta: float = seek_time - time
	var dur: float = NoahTools.string_to_time(duration) / scene.playstate.song_speed
	var new_speed: float = speed * SettingsManager.data.scroll_speed_scale
	if delta < 0:
		return
	elif delta < dur:
		if scene is BasicSong:
			if scene.playstate:
				scene.playstate.scroll_speed = Tween.interpolate_value(scene.playstate.scroll_speed, new_speed, delta, dur, Tween.TRANS_LINEAR, Tween.EASE_IN)
	else:
		scene.playstate.scroll_speed = new_speed
