extends Event

var group_name: StringName
var animation_id: StringName
var from_time: String = "0s"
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
		
		var prog: float = NoahTools.string_to_time(from_time)
		var context: Character.AnimContext = Character.anim_context_from_string(anim_context)
		scene.get_tree().call_group(group_name, &"play_animation", animation_id, context, true, prog)

func seek(seek_time: float, scene: Node) -> void:
	if scene is BasicSong:
		var prog: float = NoahTools.string_to_time(from_time)
		var delta: float = GameManager.song_position - time
		scene.get_tree().call_group(group_name, &"play_animation",
		animation_id, Character.anim_context_from_string(anim_context), true, prog + delta)
