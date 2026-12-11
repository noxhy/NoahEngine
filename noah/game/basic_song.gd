extends Node
class_name BasicSong

## The amount of lanes per strumline (usually)
var DIRECTIONS: int = 4

## The animations for the characters to play in order of [member Strum.lane]
var SING_DIRECTIONS: Array[StringName] = [&"left", &"down", &"up", &"right"]
## The "player" node (may be removed)
@onready var player: Node = get_node_or_null(^"%Player")
## The "enemy" node (may be removed)
@onready var enemy: Node = get_node_or_null(^"%Enemy")
## The marker position for the combo rating to spawn at
@onready var rating_marker: Node = get_node_or_null(^"%Rating Marker")
## The marker position for the combo number to spawn at
@onready var combo_marker: Node = get_node_or_null(^"%Combo Marker")
## Sorted array of all camera position markers
@onready var camera_positions: Array[Node] = NoahTools.sort_array_by_id(get_tree().get_nodes_in_group(&"camera_positions"))
## Reference to the [CameraController] instance
@onready var camera: CameraController = get_tree().get_first_node_in_group(&"cameras")
## Reference to the [BasicUI] instance
@onready var ui: BasicUI = get_tree().get_first_node_in_group(&"ui")
## Reference to the [PlayState] instance
@onready var playstate: PlayState = get_tree().get_first_node_in_group(&"playstate")
## Reference to all [StrumManager]'s in the strums group
var strums: Array[StrumManager] = []
## Handles generating combo numbers and ratings
var rating_factory: RatingFactory
## How often the camera bops in steps.
var bop_rate: int = 16
## A offset applied to the current step when deciding when to bop next
var bop_rate_offset: int = 0
## The scene to use when the Pause input is pressed.
var pause_preload: PackedScene = null
## Whether the player can pause
var can_pause: bool = true
## Whether the player is able to actually die
var can_die: bool = true
## Whether to show the combo on hote hit
var can_show_combo: bool = true
## Flag for if the scene is being used as a preview in the editor or not. Disables calling the [signal Signals.song_ready_to_start] signal.
var is_preview: bool = false

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	strums.assign(NoahTools.sort_array_by_id(get_tree().get_nodes_in_group(&"strums")))
	
	if not playstate:
		printerr("(SongMetadata): There was no playstate instance in the playstate group.")
	
	if ui:
		if player:
			ui.update_player(player)
		if enemy:
			ui.update_enemy(enemy)
	
	Signals.conductor_step_hit.connect(_on_conductor_new_step)
	Signals.conductor_beat_hit.connect(_on_conductor_new_beat)
	
	GameManager.conductor.new_numerator.connect(update_bop_rate)
	GameManager.conductor.new_denominator.connect(update_bop_rate)
	
	Signals.combo_break.connect(_on_combo_break)
	Signals.note_creation_requested.connect(_on_create_note)
	Signals.new_event.connect(_on_new_event)
	Signals.note_hit.connect(note_hit)
	Signals.note_held.connect(note_holding)
	Signals.note_miss.connect(note_miss)
	Signals.song_finished.connect(song_finished)
	
	Signals.play_died.connect(died)
	
	if playstate and playstate.ui_skin:
		rating_factory = RatingFactory.new()
		rating_factory.z_index = 1000
		rating_factory.ui_skin = playstate.ui_skin
		
		rating_factory.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if playstate.ui_skin.pixel_texture else CanvasItem.TEXTURE_FILTER_PARENT_NODE
		
		if ui and SettingsManager.data.combo_ui:
			ui.add_child(rating_factory)
		else:
			add_child(rating_factory)
		
		if ResourceLoader.exists(playstate.ui_skin.pause_scene):
			pause_preload = load(playstate.ui_skin.pause_scene)
	
	if is_preview:
		get_tree().call_group(&"strums", &"set_auto_play", true)
		get_tree().call_group(&"strums", &"set_press", false)
	
	start_song()

## Called when the song is ready to the start.
func start_song() -> void:
	if !is_preview:
		Signals.song_ready_to_start.emit()

## Called when the song finished.
func song_finished() -> void:
	pass

func _process(delta: float) -> void:
	if !is_preview:
		if can_pause and Input.is_action_just_pressed(&"pause"):
			pause()
		
		if can_die and Input.is_action_just_pressed(&"kill"):
			Signals.play_died.emit()

## Called when [member GameManager.conductor] hits a beat.
func _on_conductor_new_beat(current_beat: int, measure_relative: int):
	pass

## Called when [member GameManager.conductor] hits a step.
func _on_conductor_new_step(current_step: int, measure_relative: int):
	if (measure_relative + bop_rate_offset) % bop_rate == 0:
		var cam_bop_strength: Vector2 = Vector2(0.03, 0.03)
		var ui_bop_strength: Vector2 = Vector2(0.015, 0.015)
		
		if playstate:
			cam_bop_strength = playstate.camera_bop_strength
			ui_bop_strength = playstate.ui_bop_strength
		
		if camera:
			if camera.parent_3d:
				camera.bump(cam_bop_strength.x * camera.zoom)
			else:
				camera.bump(cam_bop_strength)
		
		if ui and SettingsManager.data.ui_bops:
			ui.bump(ui_bop_strength)

## Updates the camera/ui bop rate to the given value.
func update_bop_rate(_i: int) -> void:
	bop_rate = GameManager.conductor.numerator * GameManager.conductor.denominator

## Called when a note creation is requested. Default behaviors makes the appropiate strumline create the note.
func _on_create_note(time: float, lane: int, note_length: float, note_type: String, tempo: float) -> void:
	if not strums.is_empty():
		var idx: int = lane / DIRECTIONS
		if idx < strums.size():
			strums[idx].create_note(time, lane % DIRECTIONS, note_length, note_type, tempo)

## Called when a note is hit by any receptor.
func note_hit(note: BasicNote, lane: int, hit_time: float, strum_manager: StrumManager) -> void:
	var group: StringName = get_group_from_manager(strum_manager)
	var anim_to_play: String = note.anim_prefix + get_direction(lane)
	
	if not note.no_animation:
		get_tree().call_group(group, &"play_animation", anim_to_play,
			Character.AnimContext.SING, true)
		
		get_tree().call_group(group, &"set_sing_timer")
	
	if playstate and group == &"player" and !note.regrabbed:
		show_combo(NoahStats.get_hit_rating(hit_time), playstate.song_stats.combo)
		if playstate.song_stats.combo > 0:
			if (playstate.song_stats.combo % 200 == 0):
				get_tree().call_group(&"metronome", &"play_animation", &"cheer_200")
			elif (playstate.song_stats.combo % 50 == 0):
				get_tree().call_group(&"metronome", &"play_animation", &"cheer")

## Called when a note is held by any receptor.
func note_holding(note: Note, lane: int, hold_difference: float, strum_manager: StrumManager) -> void:
	var group: StringName = get_group_from_manager(strum_manager)
	get_tree().call_group(group, &"set_sing_timer")

## Called when a note is missed by any receptor.
func note_miss(note: Note, lane: int, strum_manager: StrumManager) -> void:
	if !strum_manager.enemy_slot:
		if not note:
			SoundManager.anti_spam.play()
		else:
			get_tree().call_group(&"metronome", &"play_animation", &"cry",
			Character.AnimContext.SPECIAL, true)
	
	get_tree().call_group(
		&"enemy" if strum_manager.enemy_slot else &"player", &"play_animation",
		&"miss_" + get_direction(lane), Character.AnimContext.SING, true)

## Returns the proper group based off of the [StrumManager] given.
func get_group_from_manager(strum_manager: StrumManager) -> StringName:
	return &"enemy" if strum_manager.enemy_slot else &"player"

## Gets the proper singing direction name from the given [param direction].
func get_direction(direction: int) -> StringName:
	return SING_DIRECTIONS[direction % SING_DIRECTIONS.size()]

## Called when an event is called, uses the proper [Event] and fills its parameters.
func _on_new_event(time: float, event_name: String, event_parameters: Array) -> void:
	var event: Event = Constants.find_event(event_name)
	if event:
		event.time = time
		var i: int = 0
		for parameter_data in event.get_parameter_list():
			if event_parameters.size() > i:
				event.set(parameter_data.name, event_parameters[i])
			
			i += 1
		
		event.do(self)

## Called when a combo is broken.
func _on_combo_break() -> void:
	SoundManager.miss.play()
	show_combo(NoahStats.HIT_RATING.MISS, 0)

## Shows the current [param rating] and [param _combo].
func show_combo(rating: NoahStats.HIT_RATING, _combo: int) -> void:
	if playstate and can_show_combo:
		var hit_rating: String
		
		match rating:
			NoahStats.HIT_RATING.SICK: hit_rating = "sick"
			NoahStats.HIT_RATING.GOOD: hit_rating = "good"
			NoahStats.HIT_RATING.BAD: hit_rating = "bad"
			NoahStats.HIT_RATING.SHIT: hit_rating = "shit"
			_: hit_rating = "miss"
		
		if rating != NoahStats.HIT_RATING.MISS:
			if playstate.song_stats.sicks == playstate.song_stats.total_notes:
				hit_rating = str("fc_", hit_rating)
		
		if rating_factory:
			var rating_position: Vector2
			var combo_position: Vector2
			
			if SettingsManager.data.combo_ui and ui:
				if ui.rating_marker:
					rating_position = ui.rating_marker.global_position
				
				if ui.combo_marker:
					combo_position = ui.combo_marker.global_position
			else:
				if rating_marker:
					rating_position = rating_marker.global_position
				
				if combo_marker:
					combo_position = combo_marker.global_position
			
			rating_factory.spawn_rating(rating_position, hit_rating)
			if _combo > 9:
				rating_factory.spawn_combo(combo_position, str(_combo), playstate.song_stats.sicks == playstate.song_stats.total_notes)

## Called when the pause key is pressed.
func pause() -> void:
	if not pause_preload:
		printerr("Could not pause as pause_preload is null")
		return
	
	Global.manual_pause = true
	var pause_scene_instance = pause_preload.instantiate()
	
	Signals.paused.emit()
	add_child(pause_scene_instance)
	
	get_tree().paused = true

## Called when you die.
func died() -> void:
	if not can_die:
		return
