@icon("res://addons/at-icons/node2d/wrench.svg")
extends Node2D
class_name ChartEditor

## Epsilon valeu for time related functions
const EPSILON: float = 0.0001
## List of direction names
const DIRECTIONS: Array = ["left", "down", "up", "right"]
## Minimum window/content size for the editor.
const MINIMUM_WINDOW_SIZE: Vector2i = Vector2i(1280, 720)
## Minimum repeat times for the grid parallax.
const MINIMUM_PARALLAX_REPEAT: int = 3
## NoteSkin of the notes in the editor, by default loads [member Constants.DEFAULT_NOTE_SKIN]
static var note_skin: NoteSkin:
	get():
		if !note_skin:
			note_skin = load(Constants.DEFAULT_NOTE_SKIN)
		
		return note_skin
## Current position of the song
static var song_position: float = 0.0:
	set(v):
		song_position = v
		GameManager.song_position = v + start_offset
## Play offset of the song.
static var start_offset: float = 0.0:
	set(v):
		start_offset = v
		GameManager.song_position = song_position + v
## Flag for whether the vocal waveforms should be visible
static var vocal_waveforms: bool = false
## Flag for whether the instrumental waveform should be visible
static var instrumental_waveforms: bool = false

var STRUM_BUTTON_PRELOAD: PackedScene = load("uid://ddohksqocyhnx")

var NEW_FILE_POPUP_PRELOAD = load("uid://d05iuopxfqlhj")
var CONVERT_CHART_POPUP_PRELOAD = load("uid://c6cl2ayvb4ms3")
var TOOL_THEME: Theme = load("uid://b1gv0wfdmojbx")

@export_group("Colors")
@export var hover_color: Color = Color("ffffff80")
@export var divider_color: Color = Color("b6b6b6")
@export var current_time_color: Color = Color("c100ffcc")
@export var muted_color: Color = Color("29292980")
@export var box_color: Color = Color("27722c49")
@export var selected_color: Color = Color("67bf71bb")
@export var time_change_color: Color = Color(1.0, 0.133, 0.639, 0.373)

## Chart Variables
var backup_chart: Chart = null

#some settings
static var instrumental_volume: float = 1

## Editor Variables
var undo_redo: UndoRedo = UndoRedo.new()

var song_speed: float = 1.0
var note_nodes: Array = []
var clipboard: Array = []
var can_chart: bool = false

static var current_snap: int = 4
var chart_snap: float:
	get():
		return conductor.numerator * current_snap

var selected_notes: Array = []
var placing_note: bool = false
var changed_length: bool = false
var current_note: int = -1
var start_box: Vector2 = Vector2.ZERO
var bounding_box: bool = false
var moving_notes: bool = false
var start_lane: int = 0
var start_time: float = 0.0
var min_lane: int = 0
var max_lane: int = 0
var moved_time_distance: float
var moved_lane_distance: int
var hovered_note: int = -1
var hovered_event: int = -1
var viewport_scaling: float = 1.0

var events_file: ChartEvents
var song_events: Array:
	set(v):
		events_file.data = v
	get():
		if !events_file:
			return []
		
		return events_file.data

var current_visible_notes_L: int = -1
var current_visible_notes_R: int = -1
var current_note_type: String = ""
var time_change_offset: float:
	get():
		return conductor.get_change_time_at(song_position + start_offset)

var dragging_song_slider: bool = false
var waveform_nodes: Dictionary[int, AudioStreamVisualizer] = {}
var current_visible_events_L: int = -1
var current_visible_events_R: int = -1

var grid_offset: Vector2:
	get():
		return grid.position + grid_layer.offset + note_parallax.scroll_offset
var mouse_position: Vector2:
	get():
		return get_global_mouse_position() - grid_offset
var grid_position: Vector2:
	get():
		return grid.get_grid_position(mouse_position)
var snapped_position: Vector2i: get = get_snapped_position
func get_snapped_position() -> Vector2i:
	return Vector2i(grid.get_grid_position(mouse_position, grid.grid_size * Vector2(1, conductor.numerator * conductor.denominator / chart_snap)).floor())

var clicked_position: Vector2 = Vector2.ZERO
var output_latency: float = AudioServer.get_output_latency()

@onready var upper_ui: ChartEditorUpperUI = %"Upper UI"
@onready var lower_ui: ChartEditorLowerUI = %"Lower UI"
@onready var music: AudioStreamPlayer = %Music
@onready var conductor: Conductor = $Conductor
@onready var camera_2d: Camera2D = $Camera2D
@onready var song_slider: HSlider = %"Song Slider"
@onready var notes_layer: CanvasLayer = $"Notes Layer"
@onready var grid_layer: CanvasLayer = $"Grid Layer"
@onready var grid: Grid = %Grid
@onready var minimap: EditorMinimap = %Minimap
@onready var note_parallax: Parallax2D = $"Grid Layer/Parallax2D"
@onready var note_renderer: ChartNoteRenderer = $"Notes Layer/ChartNoteRenderer"
@onready var event_renderer: ChartEventRenderer = $"Notes Layer/ChartEventRenderer"

var playback_manager: ChartEditorPlaybackManager
var window_manager: ChartEditorWindowManager

func _enter_tree() -> void:
	if not is_in_group(&"chart_editor"):
		add_to_group(&"chart_editor")

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if name == &"Chart Editor":
		if EditorResources.event_editor: 
			get_tree().change_scene_to_file(Constants.EVENT_EDITOR_SCENE)
			return
	
	get_window().content_scale_size = MINIMUM_WINDOW_SIZE
	_on_viewport_size_changed()
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	Global.set_window_title("Event Editor")
	
	playback_manager = ChartEditorPlaybackManager.new(self)
	add_child(playback_manager)
	window_manager = ChartEditorWindowManager.new(self)
	add_child(window_manager)
	
	song_speed = SettingsManager.data.song_speed
	note_renderer.chart_editor = self
	event_renderer.chart_editor = self
	$"UI/LoadedSong error".visible = not EditorResources.song
	upper_ui.scene_preview_window.chart_editor = self
	
	if EditorResources.song:
		load_song(EditorResources.song, EditorResources.difficulty)
		var action: String = "Loaded Song"
		undo_redo.create_action(action)
		undo_redo.add_do_reference(upper_ui.history_window.add_action(action))
		undo_redo.commit_action()
		enable_can_chart_on_next_frame()
	
	update_ui_usable_state()
	update_grid()
	
	lower_ui.chart_snap.value = current_snap
	
	get_tree().get_root().files_dropped.connect(on_files_dropped)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	playback_manager.update(delta)
	start_offset = clampf(start_offset, 0, get_visible_time())
	var can_interact_with_chart: bool = can_chart and not is_mouse_over_any_ui() and EditorResources.chart
	
	if Input.is_action_just_pressed(&"mouse_left") and not is_mouse_over_any_ui():
		get_viewport().gui_release_focus()
	
	if EditorResources.song and music.playing:
		music.pitch_scale = song_speed
		song_position = music.get_playback_position() + AudioServer.get_time_since_last_mix() - output_latency - start_offset
		song_slider.value = song_position
		
		note_hits()
		refresh_audios()
	
	var axis: int = NoahTools.get_input_axis_just_pressed(&"mouse_scroll_down", &"mouse_scroll_up")
	
	if Input.is_key_pressed(KEY_ALT) and axis:
		adjust_grid_zoom(axis * 0.1)
	elif Input.is_key_pressed(KEY_CTRL) and axis:
		adjust_grid_zoom_preference(-axis * 0.1)
	elif axis and can_interact_with_chart:
		scrub(-axis)
	
	if EditorResources.chart:
		update_conductor()
		update_parallax()
		update_camera_song_position(music.playing)
		song_slider.max_value = music.stream.get_sync_stream(0).get_length() - get_visible_time()
	
	## Hovering over notes
	if can_interact_with_chart:
		hovering_check()
		
		if Input.is_action_just_pressed(&"mouse_left"):
			just_left_click()
		
		if Input.is_action_pressed(&"mouse_right") and not Input.is_action_pressed(&"control") and is_mouse_over_grid():
			right_click()
		
		if Input.is_action_pressed(&"mouse_left") and not Input.is_action_pressed(&"control") and is_mouse_over_grid() and not music.playing and !dragging_song_slider:
			left_click()
	
	if Input.is_action_just_released(&"mouse_left"):
		release_left_click()
	
	if Input.is_action_just_released(&"control"):
		bounding_box = false
	
	queue_redraw()

# goes through the notes to and plays a hit sound when passed
func note_hits() -> void:
	var notes_list: Array = EditorResources.chart.notes
	if notes_list.size() > 0 and SettingsManager.data.chart_hit_sounds:
		while (current_note < notes_list.size() and (notes_list[current_note][0] <= (song_position + start_offset))):
			var note: Array = notes_list[current_note]
			var song_time: float = song_position + start_offset
			if song_time + conductor.seconds_per_step >= note[0] and song_time - conductor.seconds_per_step <= note[0]:
				var lane: int = note[1]
				if EditorResources.strumlines.size() == 1:
					if EditorResources.strumlines[0].hit_sounds:
						SoundManager.tool_hit.play()
				else:
					for id in EditorResources.strumlines.size():
						var strumline: Strumline = EditorResources.strumlines[id]
						if (strumline.has_lane(lane) and strumline.hit_sounds):
							SoundManager.tool_hit.play()
			
			current_note += 1

# main manager of hovering over symbols
func hovering_check() -> void:
	if is_mouse_over_any_ui():
		hovered_note = -1
		hovered_event = -1
		return
	
	var cursor_time: float = grid_position_to_time(grid_position) + time_change_offset
	if !note_renderer.data.is_empty():
		var factor: float = conductor.numerator * conductor.denominator / chart_snap
		var time_range: float = (conductor.seconds_per_step * factor) / 2
		var i: int = 0
		var min_i: int = -1
		var min_dist: float = INF
		for packet in note_renderer.data:
			# The notes are aligned from the top so I have to add a half range.
			var note_time: float = packet[0] + time_range
			if cursor_time < note_time - time_range or cursor_time > note_time + packet[2] * conductor.seconds_per_beat + time_range:
				i += 1
				continue
			
			if packet[1] != snapped_position.x - 1:
				i += 1
				continue
			
			var dist: float = abs(packet[0] - cursor_time)
			if dist < min_dist:
				min_i = i + current_visible_notes_L
				min_dist = dist
			
			i += 1
		
		hovered_note = min_i
	else:
		hovered_note = -1
	
	if !event_renderer.data.is_empty() and snapped_position.x == grid.columns - 1:
		var time_range: float = conductor.seconds_per_step / 2
		var i: int = 0
		var min_i: int = -1
		var min_dist: float = INF
		for packet in event_renderer.data:
			# The notes are aligned from the top so I have to add a half range.
			var event_time: float = packet[0] + time_range
			if cursor_time < event_time - time_range or cursor_time > event_time + time_range:
				i += 1
				continue
			
			var dist: float = abs(packet[0] - cursor_time)
			if dist < min_dist:
				min_i = i + current_visible_events_L
				min_dist = dist
			
			i += 1
		
		hovered_event = min_i
	else:
		hovered_event = -1

func just_left_click() -> void:
	if Input.is_action_pressed(&"control"):
		bounding_box = true
		start_box = get_global_mouse_position()
	elif is_mouse_over_grid() and not is_mouse_over_any_ui():
		clicked_position = snapped_position
		if (((clicked_position.x - 1) >= 0 and (clicked_position.x - 1) < EditorResources.strum_count)):
			var lane: int = snapped_position.x - 1
			var time: float = grid_position_to_time(snapped_position, true)
			time += conductor.get_change_time_at(song_position + start_offset)
			
			if time <= music.stream.get_sync_stream(0).get_length():
				if hovered_note == -1:
					add_action("Placed Note", place_note.bind(time, lane, 0, current_note_type, true),
					remove_note.bind(lane, time))
					
					SoundManager.tool_note_place.play()
					placing_note = true
				else:
					var i: int = hovered_note
					if selected_notes.has(i):
						moving_notes = true
						start_lane = lane
						start_time = time
						min_lane = EditorResources.strum_count
						max_lane = 0
						for j in selected_notes:
							var note: Array = EditorResources.chart.notes[j]
							min_lane = min(min_lane, note[1])
							max_lane = max(max_lane, note[1])
						
						min_lane = start_lane - min_lane
						max_lane = EditorResources.strum_count - 1 - (max_lane - start_lane)
					else:
						selected_notes = [i]
						min_lane = 0
						max_lane = EditorResources.strum_count - 1
					
					SoundManager.tool_mouse_click.play()

func left_click() -> void:
	## SongMetadata Position Slider
	if clicked_position.x == 0:
		@warning_ignore("incompatible_ternary")
		set_start_offset(snapped_position if Input.is_action_pressed(&"shift") else grid_position)
	elif ((clicked_position.x - 1) >= 0 and (clicked_position.x - 1) < EditorResources.strum_count):
		if placing_note:
			var cursor_time: float = grid_position_to_time(snapped_position, true)
			cursor_time += time_change_offset
			for i in selected_notes:
				var note: Array = EditorResources.chart.notes[i]
				
				var time: float = note[0]
				var lane: int = note[1]
				var note_type: String = note[3]
				
				var distance: float = snappedf(max(cursor_time - time, 0.0) / conductor.seconds_per_beat, 1.0 / chart_snap)
				EditorResources.chart.notes[i] = [time, lane, distance, note_type]
				
				if (note_renderer.data[i - current_visible_notes_L][2] != distance):
					note_renderer.data[i - current_visible_notes_L][2] = distance
					SoundManager.tool_note_stretch.play()
					load_section(song_position)
	
	if ((clicked_position.x - 1) >= 0 and (clicked_position.x - 1) < EditorResources.strum_count):
		if moving_notes:
			var cursor_time: float = grid_position_to_time(snapped_position, true) + time_change_offset
			var cursor_lane: int = snapped_position.x - 1
			
			var lane_distance: int = clampi(cursor_lane, min_lane, max_lane) - start_lane
			var time_distance: float = cursor_time - start_time
			for i in selected_notes:
				note_renderer.drawn[i - current_visible_notes_L].time = EditorResources.chart.notes[i][0] + time_distance
				note_renderer.drawn[i - current_visible_notes_L].lane = EditorResources.chart.notes[i][1] + lane_distance
				note_renderer.drawn[i - current_visible_notes_L].update_transform()
			
			moved_time_distance = time_distance
			moved_lane_distance = lane_distance

func release_left_click() -> void:
	clicked_position = Vector2.ZERO
	if placing_note:
		if changed_length: 
			var action: String = "Changed Note Length(s)"
			undo_redo.create_action(action)
			for i in selected_notes:
				undo_redo.add_do_method(change_length.bind(i, note_renderer.data[i - current_visible_notes_L][2]))
				undo_redo.add_do_method(load_section.bind(song_position))
				undo_redo.add_undo_method(change_length.bind(i, 0))
				undo_redo.add_undo_method(load_section.bind(song_position))
			
			undo_redo.add_do_reference(upper_ui.history_window.add_action(action))
			undo_redo.commit_action()
			auto_save()
		
		placing_note = false
		changed_length = false
	
	if bounding_box:
		bounding_box = false
		var rect = Rect2(start_box, get_global_mouse_position() - start_box).abs()
		# Added leniency since notes are centered from the top
		var pos_1: Vector2 = grid.get_grid_position(rect.position - grid_offset) - Vector2(0, 0.5)
		var pos_2: Vector2 = grid.get_grid_position(rect.end - grid_offset)
		
		var time_a: float = grid_position_to_time(pos_1) + conductor.offset + time_change_offset
		var time_b: float = grid_position_to_time(pos_2) + conductor.offset + time_change_offset
		var lane_a: int = floori(pos_1.x) - 1
		var lane_b: int = floori(pos_2.x) - 1
		var L: int = NoahTools.bsearch_note_data_left_range(EditorResources.chart.notes, time_a)
		var R: int = NoahTools.bsearch_note_data_right_range(EditorResources.chart.notes, time_b)
		
		if L == -1 or R == -1:
			selected_notes.clear()
			return
		
		L = clampi(L, 0, EditorResources.chart.notes.size() - 1)
		add_action("Selected Area", select_area.bind(L, R, lane_a, lane_b),
		self.set.bind(&"selected_notes", selected_notes.duplicate(true)))
	
	if moving_notes:
		add_action("Moved Note(s)", move_selection.bind(moved_time_distance, moved_lane_distance),
		move_selection.bind(-moved_time_distance, -moved_lane_distance))
		auto_save()

func right_click() -> void:
	if hovered_note != -1:
		var i: int = hovered_note
		var note: Array = EditorResources.chart.notes[i]
		var length: float = note[2]
		var note_type = note[3]
		
		add_action("Removed Note", remove_note.bind(i),
		place_note.bind(note[0], snapped_position.x - 1, length, note_type, true))
		SoundManager.tool_note_remove.play()
		
		if selected_notes.has(i):
			if selected_notes.size() == 1:
				selected_notes.clear()
			else:
				var j: int = selected_notes.find(i)
				selected_notes.remove_at(j)
				for k in range(j, selected_notes.size()):
					selected_notes[k] -= 1
		else:
			if !selected_notes.is_empty() and i <= selected_notes.front():
				for j in selected_notes.size():
					selected_notes[j] -= 1
		
		load_section(song_position, false)
		hovered_note = -1
		auto_save()

# SongMetadata scrubbing
func scrub(axis: int) -> void:
	if not music.stream_paused:
		toggle_audios(true)
	
	if !Input.is_action_pressed(&"shift"):
		song_position = conductor.step_in_beats(song_position, axis)
	else:
		song_position = conductor.step_in_steps(song_position, axis)
	
	song_position = clampf(song_position, 0, music.stream.get_sync_stream(0).get_length() - get_visible_time())
	song_slider.set_value_no_signal(song_position)

## Updates the conductor with the current [member song_position] and offset of the chart.
func update_conductor():
	conductor.time_changes = EditorResources.song.time_changes
	conductor.time = song_position + start_offset
	conductor.offset = EditorResources.chart.offset

## Sets the offset of the play marker.
@warning_ignore("shadowed_variable")
func set_start_offset(grid_position: Vector2):
	var time: float = grid_position_to_time(grid_position, true)
	time += conductor.get_change_time_at(song_position + start_offset)
	time += conductor.offset
	start_offset = time - song_position

# Updates the audios
func refresh_audios():
	var stream: AudioStreamSynchronized = music.stream
	stream.set_sync_stream_volume(0, linear_to_db(instrumental_volume))
	for i in EditorResources.song.vocals.size():
		if EditorResources.strumlines.size() > i:
			stream.set_sync_stream_volume(i + 1, linear_to_db(EditorResources.strumlines[i].volume))


func is_mouse_over_any_ui() -> bool:
	var mouse: Vector2 = get_corrected_mouse_position()
	
	if window_manager.is_point_in_any_window(mouse):
		return true
	
	if Rect2i(upper_ui.get_screen_position(), upper_ui.size).has_point(mouse):
		return true
	
	if Rect2i(lower_ui.get_screen_position(), lower_ui.size).has_point(mouse):
		return true
	
	if Rect2i(song_slider.get_screen_position(), song_slider.size).has_point(mouse):
		return true
	
	if minimap and Rect2i(minimap.get_screen_position(), minimap.size).has_point(mouse):
		return true
	
	for button: Control in get_tree().get_nodes_in_group(&"strum_buttons"):
		if Rect2i(button.get_screen_position(), button.size).has_point(mouse):
			return true
	
	return false


func is_point_in_any_window(point: Vector2) -> bool:
	for window: Window in get_tree().get_nodes_in_group(&"windows"):
		if not window or not window.visible or window is not Window:
			continue
		
		var position_offset = window.get_position_with_decorations() - window.position
		
		#the decoration addition is only needed for the y
		var window_rect = Rect2i(window.get_position_with_decorations() + position_offset, window.get_size_with_decorations())
		window_rect.position.x = window.position.x
		window_rect.size.x = window.size.x
		
		if window_rect.has_point(point):
			return true
	
	return false

func is_mouse_over_grid() -> bool:
	var screen_mouse_pos = get_corrected_mouse_position()
	return screen_mouse_pos.y > 64 and screen_mouse_pos.y < 640

func get_corrected_mouse_position() -> Vector2:
	return get_global_mouse_position() - Vector2(0, camera_2d.position.y - 360)

func _draw() -> void:
	var rect: Rect2
	
	## Box when you're holding control
	if bounding_box:
		rect = Rect2(start_box, get_global_mouse_position() - start_box).abs()
		draw_rect(rect, box_color)
		draw_rect(rect, Color.LIME, false, 1 / viewport_scaling)
	
	if EditorResources.chart:
		# SongMetadata Start Offset Marker
		var size: float = 4 / viewport_scaling
		rect = Rect2(grid_offset - note_parallax.scroll_offset + Vector2(grid.get_real_position(Vector2(0, 0)).x,
		time_to_y_position(song_position - EditorResources.chart.offset + start_offset) - size / 2), \
		grid.get_real_position(Vector2(grid.columns, 0)) - grid.get_real_position(Vector2(0, 0)) + Vector2(0, size))
		draw_rect(rect, current_time_color)
		
		# The box at the start of the marker
		size = 8 / viewport_scaling
		rect = Rect2(grid_offset - note_parallax.scroll_offset + Vector2(grid.get_real_position(Vector2(0, 0)).x,
		time_to_y_position(song_position - EditorResources.chart.offset + start_offset) - size / 2), \
		grid.get_real_position(Vector2(1, 0)) - grid.get_real_position(Vector2(0, 0)) + Vector2(0, size))
		draw_rect(rect, current_time_color)
		
		# Hover Box
		if grid_position.x >= 0 and grid_position.x < grid.columns and not is_mouse_over_any_ui():
			rect = Rect2(grid.get_real_position(snapped_position, grid.grid_size * Vector2(1, conductor.numerator * conductor.denominator / chart_snap)) + grid_offset, \
			grid.grid_size * grid.zoom * Vector2(1, conductor.numerator * conductor.denominator / chart_snap))
			draw_rect(rect, hover_color)
		
		## Note Highlighting
		for i in selected_notes:
			highlight_note(i)

func highlight_note(i: int) -> void:
	if i - current_visible_notes_L >= 0 and i <= current_visible_notes_R:
		var length: float = note_renderer.drawn[i - current_visible_notes_L].length + (1.0 / conductor.denominator)
		length *= grid.get_gridspace_size().y * conductor.denominator
		var rect: Rect2 = Rect2(note_renderer.drawn[i - current_visible_notes_L].position,
		Vector2(grid.get_gridspace_size().x, length))
		draw_rect(rect, selected_color)
		draw_rect(rect, Color.LIME, false, 1 / viewport_scaling)

func on_files_dropped(files: PackedStringArray):
	var file: String = files[0]
	var local_file: String = ProjectSettings.localize_path(file)
	print("File taken: ", local_file)
	if ResourceLoader.exists(local_file) and ["res", "tres"].has(file.get_extension()):
		var resource = load(local_file)
		if resource is SongMetadata:
			load_song(resource)
		elif resource is Chart:
			load_chart(resource)
		else:
			printerr("(ChartEdtior) File is not a song is %s correct?" % local_file)


func update_grid():
	grid.columns = 2 + EditorResources.strum_count
	grid.rows = conductor.numerator * conductor.denominator
	%"Strum Labels".position = grid.get_real_position(Vector2(1, 0)) - Vector2(0, 322)
	%"Strum Labels".custom_minimum_size.x = (EditorResources.strum_count + 1) * (grid.grid_size.x * grid.zoom.x)
	%"Strum Labels".custom_maximum_size.x = %"Strum Labels".custom_minimum_size.x
	
	get_tree().call_group(&"strum_buttons", &"queue_free")
	if EditorResources.song:
		for id in EditorResources.strumlines.size():
			var strumline: Strumline = EditorResources.strumlines[id]
			var strum_label_instance = STRUM_BUTTON_PRELOAD.instantiate()
			
			strum_label_instance.id = id
			
			%"Strum Labels".add_child(strum_label_instance)
			strum_label_instance.custom_minimum_size.x = (strumline.right_lane - strumline.left_lane + 1
			) * grid.grid_size.x * grid.zoom.x
			
			if strumline.left_lane == 0:
				strum_label_instance.get_node("Move Lane Left").visible = false
			
			if strumline.right_lane == EditorResources.strum_count - 1:
				strum_label_instance.get_node("Move Lane Right").visible = false
			
			strum_label_instance.main_button.add_theme_font_size_override(&"font_size", 16 / viewport_scaling)
			strum_label_instance.connect(&"move_bound_left", self.move_bound_left)
			strum_label_instance.connect(&"move_bound_right", self.move_bound_right)
			strum_label_instance.connect(&"opened", self.disable_charting)
			strum_label_instance.connect(&"opened", self.open_popup)
			strum_label_instance.connect(&"closed", self.close_popup)
			strum_label_instance.connect(&"updated", self.updated_strums)
			strum_label_instance.connect(&"deleted", self.deleted_strumline)
			strum_label_instance.add_to_group(&"strum_buttons")
		
		var create_button: Button = Button.new()
		create_button.icon = load("res://addons/at-icons/node/plus_sign_in_square.svg")
		create_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		create_button.custom_minimum_size.x = grid.grid_size.x * grid.zoom.x
		create_button.size_flags_vertical = Control.SIZE_EXPAND_FILL
		create_button.tooltip_text = "Creates a new strumline"
		create_button.expand_icon = true
		create_button.pressed.connect(create_new_strumline)
		%"Strum Labels".add_child(create_button)
		create_button.add_to_group(&"strum_buttons")
	
	%"Strum Labels".size.y = 32

## Updates [member note_parallax]'s mirroring properties.
func update_parallax() -> void:
	note_parallax.scroll_offset.y = time_to_y_position(conductor.offset + time_change_offset)
	note_parallax.repeat_size.y = grid.get_size().y

func load_song(song: SongMetadata, difficulty: Variant = null):
	var same_song: bool = EditorResources.song == song
	if not same_song:
		song_position = 0.0
		start_offset = 0.0
	
	if difficulty == null:
		difficulty = song.difficulties.keys()[0]
	
	var difficulty_data: SongDifficultyData = song.difficulties.get(difficulty)
	var chart = Chart.load(difficulty_data.chart, song)
	
	$"UI/LoadedSong error".visible = false
	if !ResourceLoader.exists(song.events):
		var path: String = song.resource_path.get_base_dir().path_join('events.tres')
		print("(%s) events file doesn't exist, saving at " % name, path)
		NoahTools.save_resource(ChartEvents.new(), path)
		song.events = path
	
	events_file = load(song.events)
	EditorResources.event_tracks = []
	if events_file:
		for track in events_file.tracks:
			EditorResources.event_tracks.append(EventTrack.from_dict(track))
	
	EditorResources.strumlines = []
	# Loads default strumlines if empty
	if song.strumlines.is_empty():
		EditorResources.strumlines = Constants.DEFAULT_STRUMLINES.duplicate(true)
	else:
		for strumline in song.strumlines:
			EditorResources.strumlines.append(Strumline.from_dict(strumline))
	
	EditorResources.song = song
	EditorResources.difficulty = difficulty
	EditorResources.chart = chart
	
	undo_redo.clear_history()
	get_tree().call_group(&"history", &"free")
	# Setting the audios
	music.stream = AudioStreamSynchronized.new()
	music.stop()
	
	playback_manager.update_song_streams()
	
	song_slider.max_value = music.stream.get_sync_stream(0).get_length()
	song_slider.value = song_position
	update_conductor()
	
	lower_ui.difficulty_button.get_popup().clear()
	for d in EditorResources.song.difficulties.keys():
		lower_ui.difficulty_button.get_popup().add_item(d)
	
	lower_ui.difficulty_button.select(EditorResources.song.difficulties.keys().find(difficulty))
	upper_ui.metadata_window.update_stats()
	upper_ui.time_change_window.update_stats()
	
	upper_ui.song_name_label.text = song.title
	
	load_chart(EditorResources.chart)
	if not same_song:
		current_snap = conductor.denominator
		load_waveforms()
	
	lower_ui.chart_snap.value = current_snap
	
	update_waveforms(song_position)
	
	enable_can_chart_on_next_frame()
	update_ui_usable_state()


func load_song_path(path: String, difficulty: Variant = null) -> void:
	if path.begins_with('res://'):
		path = path.trim_suffix(".remap")
	var song = load(path)
	if song is not SongMetadata:
		printerr("File: ", path, " is not a song file.")
		return
	
	load_song(song, difficulty)


func load_chart(file: Chart) -> void:
	if file:
		backup_chart = file.duplicate(true)
	
	selected_notes = []
	hovered_note = -1
	hovered_event = -1
	undo_redo.clear_history()
	get_tree().call_group(&"history", &"free")
	var action: String = "Loaded Chart"
	undo_redo.create_action(action)
	undo_redo.add_do_property(self, SettingsManager.SEC_CHART, file)
	undo_redo.add_do_reference(upper_ui.history_window.add_action(action))
	undo_redo.commit_action()
	
	upper_ui.metadata_window.update_stats()
	
	enable_can_chart_on_next_frame()
	load_section(song_position)
	update_grid()
	if minimap:
		minimap.visible = true
		minimap.refresh(file.notes, song_events)
	
	load_dividers()
	update_camera_song_position(true)

## Returns the time equivalent of the visible gridspace on screen.
func get_visible_time() -> float:
	var visible_space: float = 560 / grid.get_gridspace_size().y
	return visible_space * conductor.seconds_per_step

## Loads all the notes and waveforms for the next two waveforms.
## [br]The [code]forced[/code] parameter will determine if all visible notes on screen should be cleared and replaced.
func load_section(time: float = song_position, reset: bool = true) -> void:
	if not EditorResources.chart or EditorResources.chart.notes.is_empty():
		current_visible_notes_L = -1
		current_visible_notes_R = -1
		note_renderer.data.clear()
		note_renderer.refresh()
		
		current_visible_events_L = -1
		current_visible_events_R = -1
		event_renderer.data.clear()
		event_renderer.refresh()
		return
	
	if reset:
		current_visible_notes_L = -1
		current_visible_notes_R = -1
		current_visible_events_L = -1
		current_visible_events_R = -1
	
	var _range: float = get_visible_time() * 2
	var L: int = NoahTools.bsearch_note_data_left_range(EditorResources.chart.notes, time - _range)
	var R: int = NoahTools.bsearch_note_data_right_range(EditorResources.chart.notes, time + _range)
	
	if !selected_notes.is_empty():
		L = min(selected_notes.front(), L)
		R = max(R, selected_notes.back())
	elif bounding_box:
		L = min(current_visible_notes_L, L)
		R = max(R, current_visible_notes_R)
	
	load_notes(L, R)
	L = NoahTools.bsearch_note_data_left_range(song_events, time - _range)
	R = NoahTools.bsearch_note_data_right_range(song_events, time + _range)
	
	load_events(L, R)


func load_notes(L: int, R: int) -> void:
	if L > -1 and R > -1:
		if current_visible_notes_L != L or current_visible_notes_R != R:
			note_renderer.data = EditorResources.chart.notes.slice(L, R + 1)
			note_renderer.refresh()
		
		current_visible_notes_L = L
		current_visible_notes_R = R


func load_events(L: int, R: int) -> void:
	if L > -1 and R > -1:
		if current_visible_events_L != L or current_visible_events_R != R:
			event_renderer.data = song_events.slice(L, R + 1)
			event_renderer.refresh()
		
		current_visible_events_L = L
		current_visible_events_R = R


func load_dividers() -> void:
	get_tree().call_group(&"dividers",  &"queue_free")
	if !EditorResources.song or !EditorResources.chart:
		return
	
	# Beat dividers
	for i in range(conductor.numerator):
		var rect: ColorRect = ColorRect.new()
		var size: float = 4 if i == 0 else 2
		size /= viewport_scaling
		var col = divider_color
		if i == 0:
			col = Color.SKY_BLUE
		
		rect.color = col
		rect.size = Vector2(grid.get_size().x, size)
		rect.position = grid.position
		rect.position.x -= grid.get_size().x / 2
		rect.position.y += grid.get_gridspace_size().y * conductor.denominator * i
		rect.position.y -= rect.size.y / 2
		
		note_parallax.add_child(rect)
		rect.add_to_group(&"dividers")
	
	# Vertical dividers
	for i in [0, 1, grid.columns]:
		var rect: ColorRect = ColorRect.new()
		var size: float = 2
		size /= viewport_scaling
		rect.color = divider_color
		rect.size = Vector2(size, grid.get_size().y)
		rect.position = grid.position
		rect.position.x += (grid.grid_size.x * grid.zoom.x) * i
		rect.position.x -= grid.get_size().x / 2
		rect.position.x -= rect.size.x / 2
		
		note_parallax.add_child(rect)
		rect.add_to_group(&"dividers")
	
	# Strumline dividers
	for strumline in EditorResources.strumlines:
		var rect: ColorRect = ColorRect.new()
		var size: float = 2
		size /= viewport_scaling
		rect.color = divider_color
		rect.size = Vector2(size, grid.get_size().y)
		rect.position = grid.position
		rect.position.x += (grid.grid_size.x * grid.zoom.x) * (strumline.right_lane + 2)
		rect.position.x -= grid.get_size().x / 2
		rect.position.x -= rect.size.x / 2
		
		note_parallax.add_child(rect)
		rect.add_to_group(&"dividers")
	
	var times: Array = []
	# BPM Markers
	times.append_array(conductor.time_changes.keys())
	if not conductor.time_changes.is_empty():
		var j: int = 0
		for i in times:
			var time_change: Vector3 = conductor.time_changes[i]
			var rect: ColorRect = ColorRect.new()
			var size: float = 24
			rect.size = Vector2(96, size)
			rect.position = grid.position
			rect.position.x -= 96 + grid.get_size().x / 2
			rect.position.y = time_to_y_position(i)
			#rect.position.y -= rect.size.y / 2
			rect.position += grid.position + grid_layer.offset
			rect.color = time_change_color
			rect.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			add_child(rect)
			rect.add_to_group(&"dividers")
			
			var rect_bar: ColorRect = ColorRect.new()
			size = 4.0
			size /= viewport_scaling
			rect_bar.color = time_change_color
			rect_bar.size = Vector2(grid.get_size().x, size)
			rect_bar.position = grid.position
			rect_bar.position.x -= grid.get_size().x / 2
			rect_bar.position.y = time_to_y_position(i)
			rect_bar.position.y -= size / 2
			rect_bar.position += grid.position + grid_layer.offset
			add_child(rect_bar)
			rect_bar.add_to_group(&"dividers")
			rect.gui_input.connect(time_marker_gui_input.bind(j, rect, rect_bar))
			
			var label: Label = Label.new()
			label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.theme = TOOL_THEME
			label.autowrap_mode = TextServer.AUTOWRAP_OFF
			label.text = str(snappedf(time_change.x, 0.001), " ", int(time_change.y), "/", int(time_change.z))
			label.add_theme_font_size_override(&"font_size", 12)
			label.add_theme_color_override(&"font_color", Color.WHITE)
			
			rect.add_child(label)
			label.add_to_group(&"dividers")
			
			j += 1
	
	# End of song void
	if music.stream:
		var rect = ColorRect.new()
		rect.size = grid.get_size()
		rect.position = grid.position
		rect.position.x -= grid.get_size().x / 2
		rect.position.y = time_to_y_position(music.stream.get_sync_stream(0).get_length())
		rect.position += grid.position + grid_layer.offset
		rect.color = Color(0.0, 0.0, 0.0, 0.5)
		
		self.add_child(rect)
		rect.add_to_group(&"dividers")


func new_file(path: String, song: SongMetadata) -> void:
	var old_song = EditorResources.song
	load_song(song)
	var action: String = "Created New SongMetadata"
	undo_redo.create_action(action)
	undo_redo.add_do_property(self, "song", song)
	undo_redo.add_do_reference(upper_ui.history_window.add_action(action))
	undo_redo.add_undo_property(self, "song", old_song)
	undo_redo.commit_action()
	enable_can_chart_on_next_frame()

## Adds an instance of a note on the chart editor, placed boolean adds it to the chart data.
## Reset the select notes and note nodes list before calling moved
func place_note(time: float, lane: int, length: float, type: String, placed: bool = false) -> int:
	var output: int
	if placed:
		var packet: Array = [time, lane, length, type]
		var L: int = NoahTools.bsearch_note_data_left_range(EditorResources.chart.notes, time)
		if L != -1:
			EditorResources.chart.notes.insert(L, packet)
			output = L
		else:
			EditorResources.chart.notes.append(packet)
			L = EditorResources.chart.notes.size() - 1
			min_lane = 0
			max_lane = EditorResources.strum_count - 1
			output = L
		
		selected_notes = [L]
		minimap.map_to_image(packet)
		# Preventing fake notes
		current_visible_notes_L = max(min(L, current_visible_notes_L), 0)
		current_visible_notes_R += 1
	
	load_section(song_position)
	return output

## Adds an instance of a event on the chart editor, placed boolean adds it to the chart data.
func place_event(time: float, event: String, parameters: Array, track: int = 0, placed: bool = false) -> int:
	var output: int
	if placed:
		var packet: Array = [time, event, parameters, track]
		var L: int = NoahTools.bsearch_note_data_left_range(song_events, time)
		if L != -1:
			song_events.insert(L, packet)
			output = L
		else:
			song_events.append(packet)
			L = song_events.size() - 1
			min_lane = 0
			max_lane = EditorResources.strum_count - 1
			output = L
		
		selected_notes = [L]
		minimap.map_event_to_image(time)
		# Preventing fake notes
		current_visible_events_L = max(min(L, current_visible_events_L), 0)
		current_visible_events_R += 1
	
	load_section()
	return output

# Returns the indexes of the new notes
func place_notes(notes: Array) -> Array:
	for note in notes:
		place_note(note[0], note[1], note[2], note[3], true)
	
	var indices: Array = []
	for note in notes:
		var i: int = find_note(note[1], note[0], note[3])
		if i != -1:
			indices.append(i)
	
	indices.sort()
	return indices

## Giving only 1 parameter removes the note at the given index
func remove_note(lane, time: float = -1):
	var i: int
	if time != -1:
		i = find_note(lane, time)
	else:
		i = lane
	
	if i < 0:
		return
	
	if minimap:
		minimap.unmap_from_image(EditorResources.chart.notes[i])
	
	EditorResources.chart.notes.remove_at(i)
	if hovered_note == i:
		hovered_note = -1
	
	load_section(song_position)
	auto_save()

## Removes the notes in the given indices
func remove_notes(indices: Array):
	var offset: int = 0
	for i in indices:
		var note = EditorResources.chart.notes[i - offset]
		remove_note(note[1], note[0])
		offset += 1

## Returns the index of the given note in the notes list.
func find_note(lane: int, time: float, type: String = "") -> int:
	var L: int = NoahTools.bsearch_note_data_left_range(EditorResources.chart.notes, time - EPSILON)
	var R: int = NoahTools.bsearch_note_data_right_range(EditorResources.chart.notes, time + EPSILON)
	
	if (L == -1 or R == -1):
		return -1
	
	# Just so I don't have to make a new return case because I'm lazy
	if (L == R + 1):
		L -= 1
	
	for i in range(L, R + 1):
		var note: Array = EditorResources.chart.notes[i]
		if note[1] == lane and is_equal_approx(note[0], time):
			if !type.is_empty():
				if note[3] != type:
					continue
			
			return i
	
	return -1

func find_events_at(time: float) -> Array[int]:
	var L: int = NoahTools.bsearch_note_data_left_range(song_events, time - EPSILON)
	var R: int = NoahTools.bsearch_note_data_right_range(song_events, time + EPSILON)
	if L == -1 or R == -1:
		return []
	if L == (R + 1):
		L -= 1
	
	var ret: Array[int] = []
	
	for i in range(L, R + 1):
		var _event: Array = song_events[i]
		if is_equal_approx(_event[0], time):
			ret.append(i)
	return ret

func find_events_within_time(time: float, epsilon: float = -1.0) -> Array[int]:
	if epsilon == -1.0:
		epsilon = EPSILON
	var L: int = NoahTools.bsearch_note_data_left_range(song_events, time - epsilon)
	var R: int = NoahTools.bsearch_note_data_right_range(song_events, time + epsilon)
	if L == -1 or R == -1:
		return []
	if L == (R + 1):
		L -= 1
	
	var ret: Array[int] = []
	
	for i in range(L, R + 1):
		ret.append(i)
	return ret

## Returns the index of the given note in the events list. `lane` being -1 ignores the track.
func find_event(event: String, time: float, lane: int = -1) -> int:
	var L: int = NoahTools.bsearch_note_data_left_range(song_events, time - EPSILON)
	var R: int = NoahTools.bsearch_note_data_right_range(song_events, time + EPSILON)
	if (L == -1 or R == -1):
		return -1
	
	# Just so I don't have to make a new return case because I'm lazy
	if (L == R + 1):
		L -= 1
	
	for i in range(L, R + 1):
		var _event: Array = song_events[i]
		if (_event[1] == event):
			if is_equal_approx(_event[0], time):
				if lane != -1 and lane != NoahTools.array_get(_event, 3, 0):
					continue
				
				return i
	
	return -1

func play_audios(time: float):
	time = clamp(time, 0, music.stream.get_sync_stream(0).get_length() - EPSILON)
	music.play(time + start_offset)
	song_position = time + start_offset
	
	current_note = NoahTools.bsearch_note_data_left_range(EditorResources.chart.notes, song_position)
	if !EditorResources.chart.notes.is_empty():
		if song_position > EditorResources.chart.notes.back()[0]:
			current_note = EditorResources.chart.notes.size() - 1

## This assumes that the tempo and meter dictionaries are sorted
func time_to_y_position(time: float) -> float:
	var tempo_data: Dictionary[float, Vector3] = conductor.time_changes
	var _offset: float = 0# -EditorResources.chart.offset
	var y_offset: float = 0
	
	var i: int = 0
	
	var L: float = tempo_data.keys()[0]
	var R: float = tempo_data.keys()[0]
	
	var tempo: float = 60.0
	var time_calc: Callable = func(t, bpm, d) -> float:
		var spb: float = (60.0 / bpm) * (4.0 / d)
		return t / spb
	
	while R < time:
		if i + 1 >= tempo_data.size():
			R = time
		else:
			R = tempo_data.keys()[i + 1]
		
		if R > time:
			R = time
		
		tempo = tempo_data[L].x
		
		_offset += R - L
		y_offset += grid.get_real_position(Vector2(0,
		time_calc.call(R - L, tempo, tempo_data[L].z) * tempo_data[L].z
		)).y
		
		L = R
		i += 1
	
	return y_offset

## 0 second timer, makes everything work magically.
func enable_can_chart_on_next_frame() -> void:
	get_tree().create_timer(0.0).timeout.connect(func(): can_chart = true)

## This assumes that the tempo and meter dictionaries are sorted
func grid_position_to_time(p: Vector2, factor_in_snap: bool = false) -> float:
	var time_change: Vector3 = conductor.get_time_change_at(song_position + start_offset)
	var yR: float = p.y
	if factor_in_snap:
		yR *= time_change.y * time_change.z / chart_snap
	
	var spb: float = (60.0 / time_change.x) * (4.0 / time_change.z)
	return yR * (spb / time_change.z)

func is_note_at(lane: int, time: float) -> bool:
	return find_note(lane, time) != -1

func toggle_audios(paused: bool = true) -> void:
	music.stream_paused = paused
	
	if not paused:
		play_audios(song_position)
	
	lower_ui.toggle_play_button_state(not paused)


func move_bound_left(strum_id: int) -> void:
	var strumline: Strumline = EditorResources.strumlines[strum_id]
	strumline.left_lane = clamp(strumline.left_lane - 1, 0, EditorResources.strum_count - 1)
	strumline.lane_count += 1
	
	for id in EditorResources.strumlines.size():
		var other_strumline: Strumline = EditorResources.strumlines[id]
		if other_strumline.right_lane == strumline.left_lane:
			other_strumline.right_lane = clamp(other_strumline.right_lane - 1, 0, EditorResources.strum_count - 1) 
	
	update_grid()
	load_dividers()
	auto_save()


func move_bound_right(strum_id: int) -> void:
	var strumline: Strumline = EditorResources.strumlines[strum_id]
	strumline.right_lane = clamp(strumline.right_lane + 1, 0, EditorResources.strum_count - 1)
	
	for id in EditorResources.strumlines.size():
		var other_strumline: Strumline = EditorResources.strumlines[id]
		if other_strumline.left_lane == strumline.right_lane:
			other_strumline.left_lane = clamp(other_strumline.left_lane + 1, 0, EditorResources.strum_count - 1)
			other_strumline.lane_count -= 1
	
	update_grid()
	load_dividers()
	auto_save()


func find_strum_id(strum_name: StringName) -> int:
	return EditorResources.strumlines.find_custom(func(strumline: Strumline) -> bool:
		return strumline.name == strum_name)


func _on_song_slider_value_changed(value: float) -> void:
	song_position = value
	update_camera_song_position(true)

func _on_song_slider_drag_started() -> void:
	toggle_audios(true)
	dragging_song_slider = true

func _on_song_slider_drag_ended(value_changed: bool) -> void:
	dragging_song_slider = false

func _on_skip_forward_pressed() -> void:
	song_position += 10
	toggle_audios(false)

func _on_skip_backward_pressed() -> void:
	song_position -= 10
	toggle_audios(false)
	

func _on_skip_to_beginning_pressed() -> void:
	song_position = start_offset
	toggle_audios(false)

func _on_skip_to_end_pressed() -> void:
	song_position = music.stream.get_sync_stream(0).get_length() - (get_visible_time() - start_offset)
	toggle_audios(false)

func _on_instrumental_finished() -> void:
	toggle_audios(true)

func _on_conductor_new_beat(current_beat: int, measure_relative: int) -> void:
	if SettingsManager.data.chart_hit_sound_on_beat and music.playing:
		if measure_relative == 0:
			SoundManager.conductor_beat.play()
		else:
			SoundManager.conductor_off_beat.play()
	
	if EditorResources.chart:
		load_section(song_position, false)
		update_waveforms(song_position)
		
		lower_ui.beat_label.text = str("Beat: ", current_beat + 1)
	
	if music.playing:
		Signals.emit_signal(&"conductor_beat_hit", current_beat, measure_relative)


func _on_conductor_new_step(current_step: int, measure_relative: int) -> void:
	if SettingsManager.data.chart_hit_sound_on_step and music.playing:
		SoundManager.conductor_step.play()
	
	if EditorResources.chart:
		lower_ui.step_label.text = str("Step: ", current_step + 1)
	
	if music.playing:
		Signals.emit_signal(&"conductor_step_hit", current_step, measure_relative)


func _on_conductor_new_tempo(_tempo: float) -> void:
	lower_ui.get_node("%Tempo").text = str("Tempo: ", _tempo)
	update_grid()
	load_dividers()


func _input(event: InputEvent) -> void:
	if event is InputEventPanGesture:
		var can_interact_with_chart: bool = can_chart and not is_mouse_over_any_ui() and EditorResources.chart
		if can_interact_with_chart:
			scrub(floori(event.delta.y / grid.grid_size.y))

## Edit button item pressed
func edit_button_item_pressed(id) -> void:
	match id:
		0:  undo()
		1:  redo()
		3:  cut()
		4:  copy()
		5:  paste()
		6:  delete_stacked_notes()
		8:  do_flip()
		10: select_all()
		11: deselect_all()
		12: increase_length()
		13: decrease_length()
		14: brush_note_type()
		15: delete()
		17: increase_snap()
		18: decrease_snap()
		_:  print("id: ", id)

## Audio button item pressed
func audio_button_item_pressed(id) -> void:
	match id:
		0: toggle_audios(music.playing)
		4: playback_manager.change_playback_speed(0.05)
		5: playback_manager.change_playback_speed(-0.05)
		7: #Toggle Beat Sound
			SettingsManager.data.chart_hit_sound_on_beat = !SettingsManager.data.chart_hit_sound_on_beat
			SettingsManager.flush()
			SoundManager.tool_mouse_click.play()
			upper_ui.get_node("%Audio Button").get_popup().set_item_checked(
				upper_ui.get_node("%Audio Button").get_popup().get_item_index(id),
				SettingsManager.data.chart_hit_sound_on_beat)
		
		8: #Toggle Step Sound
			SettingsManager.data.chart_hit_sound_on_step = !SettingsManager.data.chart_hit_sound_on_step
			SettingsManager.flush()
			SoundManager.tool_mouse_click.play()
			upper_ui.get_node("%Audio Button").get_popup().set_item_checked(
				upper_ui.get_node("%Audio Button").get_popup().get_item_index(id),
				SettingsManager.data.chart_hit_sound_on_step)
		11: #Toggle Vocal Waveforms
			vocal_waveforms = !vocal_waveforms
			SoundManager.tool_mouse_click.play()
			upper_ui.audio_button.get_popup().set_item_checked(
				upper_ui.audio_button.get_popup().get_item_index(id), vocal_waveforms)
			update_waveforms(song_position)
		
		12: #Toggle Inst Waveforms
			instrumental_waveforms = !instrumental_waveforms
			SoundManager.tool_mouse_click.play()
			upper_ui.audio_button.get_popup().set_item_checked(
				upper_ui.audio_button.get_popup().get_item_index(id), instrumental_waveforms)
			update_waveforms(song_position)
			
		10: #Toggle Hit Sound
			SettingsManager.data.chart_hit_sounds = !SettingsManager.data.chart_hit_sounds
			
			SettingsManager.flush()
			SoundManager.tool_mouse_click.play()
			upper_ui.get_node("%Audio Button").get_popup().set_item_checked(
				upper_ui.get_node("%Audio Button").get_popup().get_item_index(id),
				!SettingsManager.data.chart_hit_sounds)
		
		_:
			print("id: ", id)


func update_ui_usable_state() -> void:
	var cant_use: bool = not EditorResources.song
	
	lower_ui.play_button.disabled = cant_use
	lower_ui.difficulty_button.disabled = cant_use
	lower_ui.skip_backward.disabled = cant_use
	lower_ui.skip_forward.disabled = cant_use
	lower_ui.skip_to_beginning.disabled = cant_use
	lower_ui.skip_to_end.disabled = cant_use
	
	upper_ui.edit_button.disabled = cant_use
	upper_ui.test_button.disabled = cant_use
	song_slider.editable = not cant_use

## View button item pressed
func view_button_item_pressed(id):
	match id:
		0:
			EditorResources.event_editor = true
			get_tree().change_scene_to_file(Constants.EVENT_EDITOR_SCENE)
		
		1:
			can_chart = false
			upper_ui.note_skin_window.popup()
		
		3: #increase zoom
			adjust_grid_zoom(0.1)
		4: # reduce zoom
			adjust_grid_zoom(-0.1)
		_:
			print("id: ", id)

func adjust_grid_zoom(delta: float) -> void:
	grid.zoom.y = clamp(grid.zoom.y + delta, 0.5, 2)
	update_grid()
	load_dividers()
	update_waveforms(song_position)
	note_renderer.update_render_transforms()
	event_renderer.update_render_transforms()
	update_camera_song_position(true)

func adjust_grid_zoom_preference(delta: float) -> void:
	SettingsManager.data.chart_zoom = clampf(SettingsManager.data.chart_zoom + delta, 0.5, 2.0)
	SettingsManager.flush()
	
	_on_viewport_size_changed()
	adjust_grid_zoom(0.0)

## Window button item pressed
func window_button_item_pressed(id) -> void:
	match id:
		0: upper_ui.window_button.get_popup().set_item_checked(id, toggle_window_visibility(upper_ui.history_window))
		1: upper_ui.window_button.get_popup().set_item_checked(id, toggle_window_visibility(upper_ui.metadata_window))
		2: upper_ui.window_button.get_popup().set_item_checked(id, toggle_window_visibility(upper_ui.note_type_window))
		3: upper_ui.window_button.get_popup().set_item_checked(id, toggle_window_visibility(upper_ui.audios_window))
		4: upper_ui.window_button.get_popup().set_item_checked(id, toggle_window_visibility(upper_ui.time_change_window))
		5: upper_ui.window_button.get_popup().set_item_checked(id, toggle_window_visibility(upper_ui.scene_preview_window))

func toggle_window_visibility(window: Window) -> bool:
	window_manager.init_window(window, false)
	
	if window.visible:
		SoundManager.tool_close_window.play()
		window.hide()
	else:
		SoundManager.tool_open_window.play()
		window.popup()
	
	return window.visible

## Edit button item pressed
func test_button_item_pressed(id) -> void:
	match id:
		0: test_current_song(false)
		1: test_current_song(true)
		2:
			SettingsManager.data.chart_start_at_current_position = !SettingsManager.data.chart_start_at_current_position
			SettingsManager.flush()
			upper_ui.get_node("%Test Button").get_popup().set_item_checked(
			upper_ui.get_node("%Test Button").get_popup().get_item_index(id), SettingsManager.data.chart_start_at_current_position)
			SoundManager.tool_mouse_click.play()
		
		_: print("id: ", id)

func test_current_song(minimal: bool) -> void:
	if not EditorResources.song:
		printerr("(Chart Editor) Cannot test chart as there is no SongMetadata")
		return
	if not ResourceLoader.exists(EditorResources.song.scene) and not minimal:
		printerr('(Chart Editor) Cannot test chart as (%s) could not be found' % EditorResources.song.scene)
		return
	
	var scene_to_load: String = "uid://c56g0k7u2k6wo" if minimal else EditorResources.song.scene
	
	GameManager.load_songs([EditorResources.song], EditorResources.difficulty, GameManager.PLAY_MODE.CHARTING)
	Global.change_scene_to(scene_to_load)

func disable_charting() -> void:
	can_chart = false


func open_popup() -> void:
	SoundManager.tool_open_window.play()


func close_popup() -> void:
	enable_can_chart_on_next_frame()
	#SoundManager.tool_close_window.play()

func undo() -> void:
	if undo_redo.has_undo():
		SoundManager.tool_undo.play()
		undo_redo.undo()
		auto_save()
	
	upper_ui.get_node("%Edit Button").get_popup().set_item_disabled(0, !undo_redo.has_undo())
	upper_ui.get_node("%Edit Button").get_popup().set_item_disabled(1, !undo_redo.has_redo())


func redo() -> void:
	if undo_redo.has_redo():
		SoundManager.tool_redo.play()
		undo_redo.redo()
		auto_save()
	
	upper_ui.get_node("%Edit Button").get_popup().set_item_disabled(0, !undo_redo.has_undo())
	upper_ui.get_node("%Edit Button").get_popup().set_item_disabled(1, !undo_redo.has_redo())


func auto_save() -> void:
	if SettingsManager.data.chart_auto_save:
		save()

func _create_chart_path() -> String:
	var song_file_path: String = EditorResources.song.resource_path
	if song_file_path.begins_with("uid://"):
		song_file_path = ResourceUID.uid_to_path(song_file_path)
	
	var new_path: String = song_file_path.get_base_dir().path_join(
		EditorResources.song.title
		+ "-chart-"
		+ EditorResources.difficulty
		+ Chart.DEFAULT_FILE_TYPE
	)
	
	return new_path

func save(play_sound: bool = false) -> void:
	if not EditorResources.song or not EditorResources.chart:
		return
	
	EditorResources.song.strumlines = []
	for strumline in EditorResources.strumlines:
		EditorResources.song.strumlines.append(strumline.to_dict())
	
	if events_file:
		events_file.tracks = []
		for track in EditorResources.event_tracks:
			events_file.tracks.append(track.to_dict())
	
	var needs_new_path: bool = false
	if EditorResources.chart.resource_path.begins_with('uid://') and ResourceUID.uid_to_path(EditorResources.chart.resource_path).is_empty():
		needs_new_path = true
	elif EditorResources.chart.resource_path.is_empty():
		var path: String = EditorResources.song.difficulties.get(EditorResources.difficulty).chart
		if path.is_empty() or \
				(path.begins_with('uid://') and ResourceUID.uid_to_path(path).is_empty()): # if its empty lets try making one
			needs_new_path = true
		elif path.get_extension() == "json": #json
			needs_new_path = true
			EditorResources.chart.take_over_path(_create_chart_path())
			
			print("Chart is json, converting to resource at: ", EditorResources.chart.resource_path)
		
	
	if needs_new_path:
		EditorResources.chart.take_over_path(_create_chart_path())
		EditorResources.song.difficulties[EditorResources.difficulty]["chart"] = EditorResources.chart.resource_path
	
	NoahTools.save_resource(EditorResources.song, EditorResources.song.resource_path)
	if events_file:
		NoahTools.save_resource(events_file, events_file.resource_path)
		EditorResources.song.events = events_file.resource_path
	
	NoahTools.save_resource(EditorResources.chart, EditorResources.chart.resource_path)
	backup_chart = EditorResources.chart
	
	if play_sound:
		SoundManager.play_sound_once("uid://caejyneseangk")

## Moves any objects in [member selected_notes].
func move_selection(time_distance: float, lane_distance: float) -> void:
	moving_notes = false
	var notes: Array = []
	var offset: int = 0
	for i in selected_notes:
		notes.insert(0, EditorResources.chart.notes.pop_at(i - offset))
		offset += 1
	
	for packet in notes:
		packet[0] += time_distance
		packet[1] += lane_distance
		place_note(packet[0], packet[1], packet[2], packet[3], true)
	
	selected_notes = []
	for packet in notes:
		var i: int = find_note(packet[1], packet[0], packet[3])
		if i != -1:
			selected_notes.append(i)
	
	selected_notes.sort()
	SoundManager.tool_note_place.play()


func updated_strums() -> void:
	enable_can_chart_on_next_frame()
	update_grid()
	auto_save()


func deleted_strumline() -> void:
	enable_can_chart_on_next_frame()
	call_deferred(&'update_grid')
	call_deferred(&"load_dividers")
	auto_save()

func load_waveforms() -> void:
	get_tree().call_group(&"waveforms", &"free")
	waveform_nodes.clear()
	
	if not EditorResources.song:
		return
	
	var waveform: AudioStreamVisualizer
	var stream: AudioStreamSynchronized = music.stream
	for id in EditorResources.strumlines.size():
		var strumline: Strumline = EditorResources.strumlines[id]
		var track: int = strumline.audio_track
		if track < EditorResources.song.vocals.size():
			waveform = AudioStreamVisualizer.new()
			waveform.visible = false
			waveform.resolution = 3200
			#waveform.waveform_color = Color(0.689, 0.594, 0.921, 0.7)
			waveform.waveform_color = NoahTools.generate_colour_from_string(strumline.name)
			waveform.waveform_color.a = 0.7
			waveform.audio_stream = stream.get_sync_stream(track + 1)
			waveform_nodes[track] = waveform
			$"Waveform Layer".add_child(waveform)
			waveform.add_to_group(&"waveforms")
		else:
			printerr("(load_waveforms) Track ", track, " does not exist.")
	
	waveform = AudioStreamVisualizer.new()
	waveform.visible = false
	waveform.resolution = 9600
	waveform.audio_stream = stream.get_sync_stream(0)
	waveform.waveform_color = Color(0.479, 1.0, 0.712, 0.7)
	waveform_nodes[-1] = waveform
	$"Waveform Layer".add_child(waveform)
	waveform.add_to_group(&"waveforms")

## Updates the camera position to the respective song position, 'instant' is a toggle whether the camera should lerp to the location or not.
func update_camera_song_position(instant: bool = false) -> void:
	if instant:
		camera_2d.position.y = 360 + time_to_y_position(song_position)
	else:
		camera_2d.position.y = NoahTools.fps_lerp(
			camera_2d.position.y, 360 + time_to_y_position(song_position), 12, get_process_delta_time())
		

## Updates the duration, position and size of the waveform, Usually called every beat.
func update_waveforms(time: float = song_position) -> void:
	var time_range: float = get_visible_time() * 2
	
	if waveform_nodes.is_empty() and (instrumental_waveforms or vocal_waveforms):
		load_waveforms()
	
	for id in waveform_nodes:
		var strumline: Strumline = EditorResources.strumlines[id]
		var waveform: AudioStreamVisualizer = waveform_nodes[id]
		
		if not waveform:
			return
		
		if id == -1:
			waveform.visible = instrumental_waveforms
		else:
			waveform.visible = vocal_waveforms
		
		if not waveform.visible:
			continue
		
		var L: float = max(time, 0)
		var i: int = conductor.get_time_change_index_at(L)
		var R_time: float = music.stream.get_sync_stream(0).get_length()
		if conductor.time_changes.keys().get(i + 1):
			R_time = conductor.time_changes.keys()[i + 1]
		
		var R: float = min(time + time_range, R_time)
		
		waveform.set_section(L, R - L)
		waveform.rotation_degrees = 90
		waveform.size.x = time_to_y_position(R) - time_to_y_position(L)
		if id == -1:
			waveform.position = grid.get_real_position(Vector2(1, 0))
			waveform.size.y = grid.get_gridspace_size().x
		else:
			waveform.position = grid.get_real_position(Vector2(strumline.right_lane + 2, 0))
			waveform.size.y = grid.get_gridspace_size().x * strumline.lane_count
		
		waveform.position.y += time_to_y_position(L)


func _on_chart_snap_value_changed(value: float) -> void:
	current_snap = int(value)

func increase_snap() -> void:
	lower_ui.chart_snap.value += 1

func decrease_snap() -> void:
	lower_ui.chart_snap.value -= 1

func _on_difficulty_button_item_selected(index: int) -> void:
	var _difficulty = lower_ui.difficulty_button.get_popup().get_item_text(index)
	if EditorResources.song.difficulties.keys().has(_difficulty):
		EditorResources.chart = Chart.load(EditorResources.song.difficulties.get(_difficulty).get(SettingsManager.SEC_CHART), EditorResources.song)
		EditorResources.difficulty = _difficulty
		load_chart(EditorResources.chart)

func _on_history_window_close_requested() -> void:
	upper_ui.get_node("%Window Button").get_popup().set_item_checked(0, false)
	SoundManager.tool_close_window.play()

func _on_metadata_window_close_requested() -> void:
	upper_ui.get_node("%Window Button").get_popup().set_item_checked(1, false)
	SoundManager.tool_close_window.play()

func _on_metadata_window_updated_song_artist(text: String) -> void:
	EditorResources.song.artist = text
	auto_save()

func _on_metadata_window_updated_song_charter(text: String) -> void:
	EditorResources.song.charter = text
	auto_save()

func _on_metadata_window_updated_song_name(text: String) -> void:
	EditorResources.song.title = text
	auto_save()

func _on_metadata_window_updated_song_scene(path: String) -> void:
	EditorResources.song.scene = path
	upper_ui.test_button.get_popup().set_item_disabled(0, !ResourceLoader.exists(EditorResources.song.scene))
	auto_save()

func _on_metadata_window_updated_scroll_speed(speed: float) -> void:
	EditorResources.chart.scroll_speed = speed
	auto_save()

func _on_metadata_window_selected_time_change(time: float) -> void:
	song_position = time
	start_offset = 0
	SoundManager.tool_mouse_click.play()
	toggle_audios(true)

func _on_metadata_window_add_time_change() -> void:
	var erase_callabe: Callable = func(time: float) -> void:
		conductor.time_changes.erase(time)
		load_dividers()
		upper_ui.time_change_window.update_stats()
	
	undo_redo.create_action("Created Time Change")
	undo_redo.add_do_method(set_time_change.bind(song_position + start_offset, Vector3(conductor.tempo, conductor.numerator, conductor.denominator)))
	undo_redo.add_do_method(SoundManager.tool_mouse_click.play)
	undo_redo.add_undo_method(erase_callabe.bind(song_position + start_offset))
	undo_redo.commit_action()
	auto_save()

func _on_metadata_window_remove_time_change(time: float) -> void:
	var erase_callabe: Callable = func(key: float) -> void:
		conductor.time_changes.erase(key)
		load_dividers()
		upper_ui.time_change_window.update_stats()
	
	undo_redo.create_action("Removed Time Change")
	undo_redo.add_do_method(erase_callabe.bind(time))
	undo_redo.add_do_method(SoundManager.tool_mouse_click.play)
	undo_redo.add_undo_method(set_time_change.bind(time, conductor.time_changes[time]))
	undo_redo.commit_action()
	auto_save()

func _on_export_external_popup_file_selected(path: String) -> void:
	NoahTools.save_resource(EditorResources.chart, path)
	upper_ui.get_node("%Export External Popup").hide()

func set_chart_from_chart(_chart: Chart) -> void:
	if !_chart:
		return
	
	EditorResources.chart.chart_data = backup_chart.chart_data
	EditorResources.chart.scroll_speed = backup_chart.scroll_speed
	EditorResources.chart.offset = backup_chart.offset


func _on_note_skin_window_file_selected(path: String) -> void:
	enable_can_chart_on_next_frame()
	if !FileAccess.file_exists(path):
		printerr("File does not exist is (%s) correct?" % path)
		return
	
	var skin = load(path)
	if skin is not NoteSkin:
		printerr("File is not a noteskin.")
		return
	
	note_skin = skin
	note_renderer.set_render_skin(skin)
	SoundManager.tool_open_window.play()


func cut() -> void:
	if selected_notes.size() > 0:
		undo_redo.create_action("Cut Note(s)")
		var temp: Array = []
		for i in selected_notes:
			var note = EditorResources.chart.notes[i]
			temp.append([note[0], note[1], note[2], note[3]])
		
		undo_redo.add_do_method(remove_notes.bind(selected_notes))
		undo_redo.add_do_property(self, &"clipboard", temp)
		undo_redo.add_do_property(self, &"selected_notes", [])
		undo_redo.add_do_method(SoundManager.tool_note_remove.play)
		undo_redo.add_undo_method(place_notes.bind(temp))
		undo_redo.add_undo_property(self, &"clipboard", clipboard)
		undo_redo.add_undo_property(self, &"selected_notes", selected_notes)
		undo_redo.commit_action()


func delete() -> void:
	if selected_notes.size() > 0:
		undo_redo.create_action("Deleted Note(s)")
		var temp: Array = []
		for i in selected_notes:
			var note = EditorResources.chart.notes[i]
			temp.append([note[0], note[1], note[2], note[3]])
		
		var temp_idx: Array = selected_notes.duplicate()
		undo_redo.add_do_property(self, &"selected_notes", [])
		undo_redo.add_do_method(remove_notes.bind(temp_idx))
		undo_redo.add_do_method(SoundManager.tool_note_remove.play)
		undo_redo.add_undo_method(place_notes.bind(temp))
		undo_redo.add_undo_property(self, &"selected_notes", selected_notes)
		undo_redo.commit_action()


func copy() -> void:
	clipboard = []
	for note in selected_notes:
		clipboard.append(EditorResources.chart.notes[note])
	
	SoundManager.tool_note_place.play()


func paste() -> void:
	if clipboard.is_empty():
		return
	
	var offset: float = (song_position + start_offset) - clipboard.front()[0]
	undo_redo.create_action("Paste Note(s)")
	undo_redo.add_do_property(self, &"selected_notes", place_notes(clipboard))
	undo_redo.add_do_method(move_selection.bind(offset, 0))
	undo_redo.add_do_method(SoundManager.tool_note_place.play)
	undo_redo.add_do_method(auto_save)
	undo_redo.add_undo_property(EditorResources.chart, &"notes", EditorResources.chart.notes.duplicate(true))
	undo_redo.add_undo_property(self, &"song_events", song_events.duplicate(true))
	undo_redo.add_undo_property(self, &"selected_notes", selected_notes.duplicate())
	undo_redo.add_undo_method(load_section.bind(song_position, true))
	undo_redo.add_undo_method(SoundManager.tool_note_remove.play)
	undo_redo.add_undo_method(auto_save)
	undo_redo.commit_action()


func delete_stacked_notes() -> void:
	if EditorResources.chart.notes.size() > 1:
		var i: int = 0
		var deleted: bool = false
		selected_notes = []
		for index in range(EditorResources.chart.notes.size() - 1):
			var note_a = EditorResources.chart.notes[index - i]
			var note_b = EditorResources.chart.notes[index - i + 1]
			
			if (is_equal_approx(note_a[0], note_b[0]) and note_a[1] == note_b[1]):
				var idx_to_delete = index - i if note_b[2] > note_a[2] else index - i + 1
				deleted = true
				remove_note(idx_to_delete)
				i += 1
			
			if deleted:
				SoundManager.tool_note_remove.play()


func do_flip() -> void:
	add_action("Flipped Notes", self.flip, self.flip)


func flip() -> void:
	if selected_notes.size() > 1:
		var _min_lane: int = EditorResources.chart.notes[selected_notes[0]][1]
		var _max_lane: int = EditorResources.chart.notes[selected_notes[0]][1]
		for i in selected_notes:
			var note: Array = EditorResources.chart.notes[i]
			if note[1] < _min_lane:
				_min_lane = note[1]
			
			if note[1] > _max_lane:
				_max_lane = note[1]
		
		var mid: int = (_max_lane + _min_lane) / 2
		for i in selected_notes:
			var note: Array = EditorResources.chart.notes[i]
			note[1] = 2 * mid - note[1]
			note[1] += 1
		
		load_section(song_position)
		SoundManager.tool_note_place.play()

func increase_length() -> void:
	var delta: float = (conductor.numerator * conductor.denominator / chart_snap) * (1.0 / conductor.numerator)
	change_note_lengths(selected_notes, delta)

func decrease_length() -> void:
	var delta: float = (conductor.numerator * conductor.denominator / chart_snap) * (1.0 / conductor.numerator)
	change_note_lengths(selected_notes, -delta)


func change_note_lengths(notes: Array, delta: float) -> void:
	var action: String = "Changed Note Length(s)"
	undo_redo.create_action(action)
	for i in notes:
		var length: float = EditorResources.chart.notes[i][2]
		undo_redo.add_do_method(change_length.bind(i, length + delta))
		undo_redo.add_do_method(SoundManager.tool_note_stretch.play)
		undo_redo.add_undo_method(change_length.bind(i, length))
	
	undo_redo.add_do_reference(upper_ui.history_window.add_action(action))
	undo_redo.commit_action()


func change_length(i: int, length: float) -> void:
	EditorResources.chart.notes[i][2] = max(length, 0)
	load_section(song_position)


func change_note_type(i: int, note_type: String) -> void:
	EditorResources.chart.notes[i][3] = note_type
	load_section(song_position)


func select_area(L: int, R: int, lane_a: int, lane_b: int) -> void:
	selected_notes = range(L, R + 1).filter(func(i):
		var lane: int = EditorResources.chart.notes[i][1]
		return (lane >= lane_a and lane <= lane_b))
	
	if !selected_notes.is_empty():
		SoundManager.tool_mouse_click.play()
	
	load_section(song_position)


func add_action(action: String, do_method: Callable, undo_method: Callable) -> void:
	undo_redo.create_action(action)
	undo_redo.add_do_method(do_method)
	undo_redo.add_do_reference(upper_ui.history_window.add_action(action))
	undo_redo.add_undo_method(undo_method)
	undo_redo.commit_action()
	
	upper_ui.get_node("%Edit Button").get_popup().set_item_disabled(0, !undo_redo.has_undo())
	upper_ui.get_node("%Edit Button").get_popup().set_item_disabled(1, !undo_redo.has_redo())


func brush_note_type() -> void:
	var action: String = "Brushed Note Type"
	undo_redo.create_action(action)
	for i in selected_notes:
		var note_type: String = EditorResources.chart.notes[i][3]
		undo_redo.add_do_method(change_note_type.bind(i, current_note_type))
		undo_redo.add_do_method(SoundManager.tool_mouse_click.play)
		undo_redo.add_undo_method(change_note_type.bind(i, note_type))
	
	undo_redo.add_do_reference(upper_ui.history_window.add_action(action))
	undo_redo.commit_action()


func select_all() -> void:
	if EditorResources.chart.notes.is_empty():
		return
	
	selected_notes = range(EditorResources.chart.notes.size())
	SoundManager.tool_mouse_click.play()
	load_section()


func deselect_all() -> void:
	if selected_notes.is_empty():
		return
	
	selected_notes = []
	SoundManager.tool_mouse_click.play()


func _on_conductor_new_numerator(_numerator: int) -> void:
	update_grid()
	load_dividers()


func _on_conductor_new_denominator(_denominator: int) -> void:
	update_grid()
	load_dividers()


func selected_note_type(note_type: String) -> void:
	current_note_type = note_type


func _on_note_type_window_close_requested() -> void:
	upper_ui.get_node("%Window Button").get_popup().set_item_checked(2, false)


func _on_minimap_gui_input(event: InputEvent) -> void:
	if !EditorResources.chart:
		return
	
	if event is InputEventMouseMotion:
		if event.button_mask == MouseButton.MOUSE_BUTTON_LEFT:
			scrub_minimap()
	elif event is InputEventMouseButton:
		if event.is_pressed() and event.button_index == MouseButton.MOUSE_BUTTON_LEFT:
			scrub_minimap()

func scrub_minimap() -> void:
	if not music.stream_paused:
		toggle_audios(true)
	
	@warning_ignore("shadowed_variable")
	var mouse_position: Vector2 = get_corrected_mouse_position()
	song_position = remap(mouse_position.y - 360,
	minimap.global_position.y, minimap.global_position.y + minimap.size.y,
	start_offset, music.stream.get_sync_stream(0).get_length() - start_offset)
	
	song_position = clamp(song_position, start_offset, music.stream.get_sync_stream(0).get_length() - get_visible_time())
	update_camera_song_position(true)
	
	song_slider.value = song_position

## Creates a new 4-key strumline.
func create_new_strumline() -> void:
	EditorResources.strumlines.append(
		Strumline.new(&"New Strumline", EditorResources.strum_count, 4, 0))
	
	call_deferred(&'update_grid')
	call_deferred(&'load_dividers')
	auto_save()

## Updates the grid_size of [member grid] based off the viewport size
func _on_viewport_size_changed() -> void:
	var viewport_rect: Vector2 = get_viewport_transform().get_scale()
	viewport_scaling = min(viewport_rect.x, viewport_rect.y, 2.0)
	
	grid.grid_size = Vector2.ONE * 36 / (viewport_scaling * SettingsManager.data.chart_zoom)
	$"Grid Layer/Parallax2D".repeat_times = ceili(MINIMUM_PARALLAX_REPEAT * viewport_scaling * SettingsManager.data.chart_zoom)
	update_grid()
	load_dividers()
	note_renderer.update_render_transforms()
	event_renderer.update_render_transforms()
	update_camera_song_position(true)

var time_marker_start: Vector2
var time_marker_distance: float
func time_marker_gui_input(input: InputEvent, time_change_i: int, rect: ColorRect, rect_bar: ColorRect) -> void:
	if input is InputEventMouseButton:
		if input.button_index == MOUSE_BUTTON_LEFT:
			if input.double_click:
				upper_ui.time_change_window.popup()
				var time: float = conductor.time_changes.keys()[time_change_i]
				var i: int = conductor.time_changes.keys().find(time)
				upper_ui.time_change_window.option_button.select(i)
				upper_ui.time_change_window._on_time_changes_item_selected(i, false)
				upper_ui.time_change_window.current_time_change = i
				open_popup()
	
	if time_change_i <= 0:
		return
	
	if input is InputEventMouseButton:
		if input.button_index == MOUSE_BUTTON_LEFT:
			if input.pressed:
				time_marker_start = snapped_position
			else:
				if !is_zero_approx(abs(snapped_position.y - time_marker_start.y)):
					var erase_callabe: Callable = func(key: float) -> void:
						conductor.time_changes.erase(key)
						load_dividers()
						upper_ui.time_change_window.update_stats()
					
					undo_redo.create_action("Moved Time Change")
					var time: float = conductor.time_changes.keys()[time_change_i]
					var time_change: Vector3 = conductor.time_changes.get(time)
					undo_redo.add_do_method(erase_callabe.bind(time))
					undo_redo.add_do_method(set_time_change.bind(time + time_marker_distance, time_change))
					undo_redo.add_undo_method(erase_callabe.bind(time + time_marker_distance))
					undo_redo.add_undo_method(set_time_change.bind(time, time_change))
					undo_redo.commit_action()
	
	if input is InputEventMouseMotion:
		if input.button_mask == MOUSE_BUTTON_LEFT:
			time_marker_distance = grid_position_to_time(snapped_position, true) - grid_position_to_time(time_marker_start, true)
			var time: float = conductor.time_changes.keys()[time_change_i]
			rect.position = grid.position
			rect.position.x -= 96 + grid.get_size().x / 2
			rect.position.y = time_to_y_position(time + time_marker_distance)
			rect.position += grid.position + grid_layer.offset
			rect_bar.position = grid.position
			rect_bar.position.x -= grid.get_size().x / 2
			rect_bar.position.y = time_to_y_position(time + time_marker_distance)
			rect_bar.position.y -= rect_bar.size.y / 2
			rect_bar.position += grid.position + grid_layer.offset

## Sets a time change and sorts the list.
func set_time_change(time: float, time_change: Vector3) -> void:
	conductor.time_changes[time] = time_change
	conductor.time_changes.sort()
	upper_ui.time_change_window.update_stats()
	var i: int = conductor.time_changes.keys().find(time)
	upper_ui.time_change_window.option_button.select(i)
	upper_ui.time_change_window._on_time_changes_item_selected(i, false)
	upper_ui.time_change_window.current_time_change = i
	
	SoundManager.tool_note_place.play()
	load_dividers()
