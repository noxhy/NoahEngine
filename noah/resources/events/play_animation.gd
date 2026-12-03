extends Event

var group_name: StringName
var animation_id: StringName
var duration: String = "-1"
var anim_context: String = "special"

func get_id() -> StringName:
	return &"play_animation"

func get_icon() -> Texture:
	return load("res://addons/at-icons/animation/film.svg")

func get_description() -> StringName:
	return &"Makes all characters in a group play an animation."

func get_category() -> StringName:
	return &'Character'

func do(scene: Node) -> void:
	if scene is BasicSong:
		if !should_do():
			seek(GameManager.song_position, scene)
			return
		
		var dur: float = NoahTools.string_to_time(duration) / scene.playstate.song_speed
		var delta: float = GameManager.song_position - time
		if delta < dur:
			dur -= delta
		
		var context: Character.AnimContext = Character.anim_context_from_string(anim_context)
		scene.get_tree().call_group(group_name, &"play_animation", animation_id, context, true, dur)

func seek(seek_time: float, scene: Node) -> void:
	# TODO - Add proper seeking functionality to [Character] for this.
	if scene is BasicSong:
		var dur: float = NoahTools.string_to_time(duration) / scene.playstate.song_speed
		var delta: float = GameManager.song_position - time
		if delta < 0:
			return
		elif delta < dur:
			dur -= delta
		else:
			return
		
		var context: Character.AnimContext = Character.anim_context_from_string(anim_context)
		scene.get_tree().call_group(group_name, &"play_animation", animation_id, context, true, dur)
