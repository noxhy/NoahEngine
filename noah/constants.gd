extends Node
## Singleton that holds global references to a bunch of common data for easy access and readability.

const EVENT_SCRIPT: GDScript = preload("uid://br8pv42t7u7jf")

var DEFAULT_STRUMLINES: Array[Strumline] = [
	Strumline.new(&"Player", 0, 4, 0),
	Strumline.new(&"Enemy", 4, 4, 1)
]

#scene ids
var CHART_EDITOR_SCENE: String = "uid://c3lux2ajoe1g6"
var EVENT_EDITOR_SCENE: String = "uid://cq6xqods6w7lw"
var START_MENU_SCENE: String = "uid://cmn3noo2keqes"
var OPTIONS_MENU_SCENE: String = "uid://clg58h4buylla"

#region Event Data
var EVENT_PATHS: PackedStringArray = []
var EVENT_DATA: Dictionary = {
	"camera_shake": {
		"parameters": ["Amount", "Duration"],
		"texture": "res://addons/at-icons/animation/video_camera.svg",
		"description": "Shakes the camera."
	},
}
#endregion

#region Transitions
var DEFAULT_TRANSITION = &"down"
var TRANSITIONS: Dictionary[StringName, String] = {
	&"down": "uid://degdcsx3er4ug",
	&"fade": "uid://dp5sadsewp7fw"
}
#endregion

#playstate constants
var SCORING_SLOPE: float = 0.08
var SCORING_OFFSET: float = 0.05499
var COMBO_SLOPE: float = 20.0

var HOLD_SCORE_GAIN_PER_SECOND: float = 250
var MIN_SCORE_GAIN: int = 9
var MAX_SCORE_GAIN: int = 500

var HEALTH_GAIN: float = 1
var HOLD_HEALTH_GAIN_PER_SECOND: float = 6

var BAD_HIT_HEALTH_PENALTY: float = 0.5
var MISS_BASE_HEALTH_PENALTY: float = 4
var MISS_MAX_HEALTH_PENALTY: float = 20.0

var SPAM_SCORE_PENALTY: float = 10
var SPAM_HEALTH_PENALTY: float = 1
var MISS_SCORE_PENALTY: float = 100

var DEFAULT_NOTE_SKIN: String = "uid://buly8rgmgrrnm"

## The highest rank. acquired if the player hits all notes and are all judged as [constant NoahStats.sicks].
var GOLD_RANK_NAME: String = 'gold'
## The perfect rank. acquired if the player hits all notes.
var PERFECT_RANK_NAME: String = 'perfect'
## The Excellent rank. acquired if [member NoahStats.grade] is equal or above [constant NoahStats.EXCELLENT_RANK_REQ].
var EXCELLENT_RANK_NAME: String = 'excellent'
## The Gret rank. acquired if [member NoahStats.grade] is equal or above [constant NoahStats.GREAT_RANK_REQ].
var GREAT_RANK_NAME: String = 'great'
## The Good rank. acquired if [member NoahStats.grade] is equal or above [constant NoahStats.GOOD_RANK_REQ].
var GOOD_RANK_NAME: String = 'good'
## The lowest rank. acquired if [member NoahStats.grade] is lower than [constant NoahStats.GOOD_RANK_REQ].
var LOSS_RANK_NAME: String = 'loss'
#region Note Types
## The note type and the corresponding animation prefix.
var NOTE_TYPES: Dictionary[String, String] = {
	"mom": "",
	"no_animation": "",
	"alt_prefix": ""
}
#endregion

func _init() -> void:
	EVENT_PATHS.append_array(NoahTools.get_script_files(EVENT_SCRIPT, "res://noah/resources/events/"))

## Returns the index of an event 'id' in [member EVENT_PATHS]
func find_event(id: String) -> Event:
	if EVENT_PATHS.is_empty():
		return null
	
	for path in EVENT_PATHS:
		if path.ends_with(str(id, ".gd")) or path.ends_with(str(id, ".gdc")):
			var script: GDScript = load(path)
			return script.new()
	
	return null

## Checks if an event 'id' is in [member EVENT_PATHS]
func has_event(id: String) -> bool:
	return find_event(id) != null
