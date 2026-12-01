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
var EVENT_NAMES: PackedStringArray = []
var EVENT_DATA: Dictionary = {
	"camera_position": {
		"parameters": ["Marker Index", "Duration = 0", "Easing = CLASSIC"],
		"texture": "res://addons/at-icons/animation/film_camera.svg",
		"description": "Moves a camera towards a marker, copying its positon and rotation."
	},
	"play_animation": {
		"parameters": ["Group Name", "Animation ID", "Duration = Duration of Animation", "Anim Context = SPECIAL"],
		"texture": "res://addons/at-icons/animation/film.svg",
		"description": "Makes all characters in a group play an animation."
	},
	"camera_bop": {
		"parameters": ["Camera Bop Amount = Current Amount", "UI Bop Amount = Current Amount"],
		"texture": "res://addons/at-icons/animation/photo_camera.svg",
		"description": "Bumps the camera."
	},
	"camera_zoom": {
		"parameters": ["Zoom", "Duration = 0", "Easing = CLASSIC"],
		"texture": "res://addons/at-icons/animation/security_camera.svg",
		"description": "Sets or eases the camera's zoom."
	},
	"bop_rate": {
		"parameters": ["Step Rate"],
		"description": "How often (in steps) the camera should bump."
	},
	"bop_strength": {
		"parameters": ["Camera Amount", "UI Amount"],
		"description": "Strength of the camera bump."
	},
	"set_smoothing": {
		"parameters": ["Toggled"],
		"description": "Toggles the zoom smoothing of the camera and ui."
	},
	"scroll_speed": {
		"parameters": ["Amount", "Duration"],
		"texture": "res://addons/at-icons/node/fast_forward.svg",
		"description": "Tweens the scroll speed of all strums."
	},
	"camera_shake": {
		"parameters": ["Amount", "Duration"],
		"texture": "res://addons/at-icons/animation/video_camera.svg",
		"description": "Shakes the camera."
	},
	"set_prefix": {
		"parameters": ["Group Name", "Prefix"],
		"description": "Sets the animation prefix of a character group."
	},
	"comment": {
		"parameters": ["Comment"],
		"texture": "res://addons/at-icons/node/speech_bubble_ellipsis.svg",
		"description": "Doesnt do anything. Useful for simple custom events."
	}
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
	EVENT_NAMES.append_array(NoahTools.get_script_files(EVENT_SCRIPT, "res://noah/resources/events/"))

## Returns the index of an event 'id' in [member EVENT_NAMES]
func find_event(id: String) -> Event:
	if EVENT_NAMES.is_empty():
		return null
	
	for path in EVENT_NAMES:
		if path.ends_with(str(id, ".gd")) or path.ends_with(str(id, ".gdc")):
			var script: GDScript = load(path)
			return script.new()
	
	return null

## Checks if an event 'id' is in [member EVENT_NAMES]
func has_event(id: String) -> bool:
	return find_event(id) != null
