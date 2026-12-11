@tool
extends Node
class_name NoahDebugSongLoader
## Tool Node to make testing songs simpler. Allows loading a song scene directly from editor by setting the necessary backend variables

## The song to load
@export var song: SongMetadata : 
	set(v):
		song = v
		if not song.difficulties.keys().has(difficulty):
			for key in song.difficulties.keys():
				difficulty = key
				break
		notify_property_list_changed()
		

## The difficulty to load
@export_storage var difficulty: String = 'hard'
@export var mode: GameManager.PLAY_MODE = GameManager.PLAY_MODE.FREEPLAY

func _enter_tree() -> void:
	if OS.is_debug_build() and not Engine.is_editor_hint():
		GameManager.load_songs([song], difficulty, mode)
		EditorResources.song = song
		EditorResources.difficulty = difficulty

func _get_property_list() -> Array[Dictionary]:
	var props: Array[Dictionary] = []
	if song:
		props.append({
			"name": &"difficulty",
			"type": TYPE_STRING_NAME, 
			"usage": PROPERTY_USAGE_DEFAULT, 
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": ",".join(song.difficulties.keys())
		})
	return props
