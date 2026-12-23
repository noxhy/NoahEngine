extends ChartEditor

const DELETE_TIME: float = 1.5

var TRACK_BUTTON = load("uid://dguo6hi3l0pxv")
var TWEEN_DISPLAY_PRELOAD: PackedScene = load("uid://bekwkae6mmr6i")

var current_event_time: float
var current_event_lane: int
var editing: int = -1
func get_snapped_position() -> Vector2i:
	return Vector2i(grid.get_grid_position(mouse_position, grid.grid_size * Vector2(conductor.numerator * conductor.denominator / chart_snap, 1)).floor())

var highlighter: CodeHighlighter = CodeHighlighter.new()

@onready var delete_sfx: AudioStreamPlayer = $"Delete Sfx"
@onready var parameter_editor: PanelContainer = $"UI/Parameter Window/Parameter Editor"
@onready var parameter_vbox: VBoxContainer = $"UI/Parameter Window/Parameter Editor/ScrollContainer/VBoxContainer"
@onready var add_event_tree: Tree = %add_event_tree

var delete_elapsed: float = 0.0

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	super()
	upper_ui.view_button.get_popup().set_item_disabled(1, true)
	
	upper_ui.edit_button.get_popup().set_item_disabled(upper_ui.edit_button.get_popup().get_item_index(6), true)
	upper_ui.edit_button.get_popup().set_item_disabled(upper_ui.edit_button.get_popup().get_item_index(8), true)
	upper_ui.edit_button.get_popup().set_item_disabled(upper_ui.edit_button.get_popup().get_item_index(14), true)
	
	upper_ui.window_button.get_popup().set_item_disabled(2, true)
	upper_ui.window_button.get_popup().set_item_disabled(5, false)
	
	# Syntax Highlighting
	highlighter.number_color = Color("#a1ffe0")
	highlighter.symbol_color = Color("#abc9ff")
	highlighter.function_color = Color("#a3a3f5")
	
	highlighter.add_color_region('\"', '\"', Color("#ffeda1"), false)

#TODO: make this actually do when hovered
func delete_input_process(delta: float) -> void:
	if hovered_event != -1:
		var pressed = Input.is_action_pressed(&"mouse_right")
		var released = Input.is_action_just_released(&"mouse_right")
		var just_pressed = Input.is_action_just_pressed(&"mouse_right")
		
		if released:
			delete_elapsed = 0.0
			delete_sfx.stop()
		elif pressed:
			if just_pressed and Input.is_action_pressed(&"shift"):
				#var event: Array = song_events[hovered_event]
				#add_action("Removed Event", remove_note.bind(hovered_event),
				#place_note.bind(event[0], event[1], event[2], NoahTools.array_get(event, 3, 0), true))
				#SoundManager.tool_note_remove.play()
				selected_notes = [hovered_event]
				call_deferred(&'delete')
			else:
				if just_pressed:
					delete_sfx.pitch_scale = (1.0 * delete_sfx.stream.get_length()) / DELETE_TIME
					delete_sfx.play()
					selected_notes = [hovered_event]
				delete_elapsed += delta

func _process(delta: float) -> void:
	super(delta)
	var can_interact_with_chart: bool = can_chart and not is_mouse_over_any_ui() and EditorResources.chart
	if can_interact_with_chart:
		if Input.is_action_just_pressed(&"mouse_right") and !Input.is_action_pressed(&"control"):
			if is_mouse_over_grid() and not is_mouse_over_any_ui() and hovered_event == -1:
				SoundManager.tool_mouse_click.play()
				if (((snapped_position.y - 1) >= 0 and (snapped_position.y - 1) < events_file.tracks.size() + 1)):
					current_event_lane = snapped_position.y - 1
					current_event_time = grid_position_to_time(snapped_position, true) + time_change_offset
					var popup = %"Create Event"
					popup.popup()
					popup.position = get_corrected_mouse_position()
					if popup.position.y + popup.size.y > 720.0:
						popup.position.y -= popup.size.y
		
		delete_input_process(delta)

func just_left_click() -> void:
	if Input.is_action_pressed(&"control"):
		bounding_box = true
		start_box = get_global_mouse_position()
	elif is_mouse_over_grid() and not is_mouse_over_any_ui():
		clicked_position = snapped_position
		if (((clicked_position.y - 1) >= 0 and (clicked_position.y - 1) < events_file.tracks.size() + 1)):
			var lane: int = snapped_position.y - 1
			var time: float = grid_position_to_time(snapped_position, true)
			time += conductor.get_change_time_at(song_position + start_offset)
			if time <= music.stream.get_sync_stream(0).get_length():
				if hovered_event == -1:
					selected_notes = []
					SoundManager.tool_mouse_click.play()
					display_parameters(-1)
				else:
					var i: int = hovered_event
					if selected_notes.has(i):
						moving_notes = true
						start_lane = lane
						start_time = time
						min_lane = EditorResources.strum_count
						max_lane = 0
						for j in selected_notes:
							var event: Array = song_events[j]
							min_lane = min(min_lane, NoahTools.array_get(event, 3, 0))
							max_lane = max(max_lane, NoahTools.array_get(event, 3, 0))
						
						min_lane = start_lane - min_lane
						max_lane = events_file.tracks.size() - 1 - (max_lane - start_lane)
					else:
						selected_notes = [i]
						min_lane = 0
						max_lane = events_file.tracks.size() - 1
					
					display_parameters(i)
					SoundManager.tool_mouse_click.play()

func left_click() -> void:
	## SongMetadata Position Slider
	if clicked_position.y == 0:
		@warning_ignore("incompatible_ternary")
		set_start_offset(snapped_position if Input.is_action_pressed(&"shift") else grid_position)
	elif ((clicked_position.y - 1) >= 0 and (clicked_position.y - 1) < events_file.tracks.size() + 1):
		if moving_notes:
			var cursor_time: float = grid_position_to_time(snapped_position, true) + time_change_offset
			var cursor_lane: int = snapped_position.y - 1
			
			var lane_distance: int = clampi(cursor_lane, min_lane, max_lane) - start_lane
			var time_distance: float = cursor_time - start_time
			for i in selected_notes:
				event_renderer.drawn[i - current_visible_events_L].time = song_events[i][0] + time_distance
				if !song_events[i].get(3):
					song_events[i].append(0)
				
				event_renderer.drawn[i - current_visible_events_L].track = song_events[i][3] + lane_distance
				event_renderer.drawn[i - current_visible_events_L].update_transform()
			
			moved_time_distance = time_distance
			moved_lane_distance = lane_distance

func release_left_click() -> void:
	clicked_position = Vector2.ZERO
	if bounding_box:
		bounding_box = false
		var rect = Rect2(start_box, get_global_mouse_position() - start_box).abs()
		# Added leniency since notes are centered from the top
		var pos_1: Vector2 = grid.get_grid_position(rect.position - grid_offset) - Vector2(0.5, 0)
		var pos_2: Vector2 = grid.get_grid_position(rect.end - grid_offset)
		
		var time_a: float = grid_position_to_time(pos_1) + conductor.offset + time_change_offset
		var time_b: float = grid_position_to_time(pos_2) + conductor.offset + time_change_offset
		var lane_a: int = floori(pos_1.y) - 1
		var lane_b: int = floori(pos_2.y) - 1
		var L: int = NoahTools.bsearch_note_data_left_range(song_events, time_a)
		var R: int = NoahTools.bsearch_note_data_right_range(song_events, time_b)
		
		if L == -1 or R == -1:
			selected_notes.clear()
			return
		
		L = clampi(L, 0, song_events.size() - 1)
		add_action("Selected Area", select_area.bind(L, R, lane_a, lane_b),
		self.set.bind(&"selected_notes", selected_notes.duplicate(true)))
	
	if moving_notes:
		add_action("Moved Note(s)", move_selection.bind(moved_time_distance, moved_lane_distance),
		move_selection.bind(-moved_time_distance, -moved_lane_distance))
		auto_save()
	
	delete_elapsed = 0.0

func _draw() -> void:
	var rect: Rect2
	
	## Box when you're holding control
	if bounding_box:
		rect = Rect2(start_box, get_global_mouse_position() - start_box).abs()
		draw_rect(rect, box_color)
		draw_rect(rect, Color.LIME, false, 1)
	
	if EditorResources.chart:
		# SongMetadata Start Offset Marker
		rect = Rect2(grid_offset - note_parallax.scroll_offset + Vector2(time_to_y_position(song_position - EditorResources.chart.offset + start_offset) - 2, grid.get_real_position(Vector2(0, 0)).y),
		Vector2(0, grid.get_gridspace_size().y * grid.rows) + Vector2(4, 0))
		draw_rect(rect, current_time_color)
		
		# The box at the start of the marker
		rect = Rect2(grid_offset - note_parallax.scroll_offset + Vector2(time_to_y_position(song_position - EditorResources.chart.offset + start_offset) - 4, grid.get_real_position(Vector2(0, 0)).y),
		Vector2(0, grid.get_gridspace_size().y) + Vector2(8, 0))
		draw_rect(rect, current_time_color)
		
		# Hover Box
		if grid_position.y > 0 and grid_position.y < grid.rows and not is_mouse_over_any_ui():
			rect = Rect2(grid.get_real_position(snapped_position, grid.grid_size * Vector2(conductor.numerator * conductor.denominator / chart_snap, 1)) + grid_offset, \
			grid.grid_size * grid.zoom * Vector2(conductor.numerator * conductor.denominator / chart_snap, 1))
			draw_rect(rect, hover_color)
		
		if current_visible_events_L != -1 and current_visible_events_R != -1:
			for i in range(current_visible_events_L, current_visible_events_R + 1):
				if selected_notes.has(i):
					highlight_note(i)
				else:
					highlight_event_box(i)

func update_camera_song_position(instant: bool = false):
	if instant:
		camera_2d.position.x = 640 + time_to_y_position(song_position)
	else:
		camera_2d.position.x = NoahTools.fps_lerp(
			camera_2d.position.x, 640 + time_to_y_position(song_position), 20, get_process_delta_time())

func is_mouse_over_grid() -> bool:
	var screen_mouse_pos = get_global_mouse_position() - Vector2(camera_2d.position.x, 0)
	return screen_mouse_pos.x > -384 and screen_mouse_pos.x < 640

## Loads all the notes and waveforms for the next two waveforms.
func load_section(time: float = song_position, reset: bool = true) -> void:
	if not EditorResources.chart or song_events.is_empty():
		current_visible_events_L = -1
		current_visible_events_R = -1
		event_renderer.data.clear()
		event_renderer.refresh()
		return
	
	if reset:
		current_visible_events_L = -1
		current_visible_events_R = -1
	
	var _range: float = get_visible_time() * 1.2
	var L: int = NoahTools.bsearch_note_data_left_range(song_events, time - _range)
	var R: int = NoahTools.bsearch_note_data_right_range(song_events, time + _range)
	
	if !selected_notes.is_empty():
		L = min(selected_notes.front(), L)
		R = max(R, selected_notes.back())
	elif bounding_box:
		L = min(current_visible_events_L, L)
		R = max(R, current_visible_events_R)
	
	load_events(L, R)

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
		rect.size = Vector2(size, grid.get_size().y)
		rect.position = grid.position
		rect.position.y -= grid.get_size().y / 2
		rect.position.x += grid.get_gridspace_size().x * conductor.denominator * i
		rect.position.x -= rect.size.x / 2
		
		note_parallax.add_child(rect)
		rect.add_to_group(&"dividers")
	
	# Horizantol dividers
	for i in [0, 1, grid.rows]:
		var rect: ColorRect = ColorRect.new()
		var size: float = 2
		size /= viewport_scaling
		rect.color = divider_color
		rect.size = Vector2(grid.get_size().x, size)
		rect.position = grid.position
		rect.position.y += (grid.grid_size.y * grid.zoom.y) * i
		rect.position.y -= grid.get_size().y / 2
		rect.position.y -= rect.size.y / 2
		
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
			rect.rotation = PI / 2
			rect.position.y -= 96 + grid.get_size().y / 2
			rect.position.x = time_to_y_position(i) + size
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
			rect_bar.size = Vector2(size, grid.get_size().y)
			rect_bar.position = grid.position
			rect_bar.position.y -= grid.get_size().y / 2
			rect_bar.position.x = time_to_y_position(i)
			rect_bar.position.x -= size / 2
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
		rect.size = grid.get_size() * Vector2(1080 / grid.get_gridspace_size().x + 1, 1)
		rect.position = grid.position
		rect.position.y -= grid.get_size().y / 2
		rect.position.x = time_to_y_position(music.stream.get_sync_stream(0).get_length())
		rect.position += grid.position + grid_layer.offset
		rect.color = Color(0.0, 0.0, 0.0, 0.5)
		
		self.add_child(rect)
		rect.add_to_group(&"dividers")

func load_song(song: SongMetadata, difficulty: Variant = null):
	super(song, difficulty)
	
	if EditorResources.event_tracks.is_empty():
		var track: EventTrack = EventTrack.new(&"Default")
		EditorResources.event_tracks.append(track)
		events_file.tracks.append(track.to_dict())
	
	if EditorResources.event_tracks.size() == 1 and song_events.size() > 1:
		var cur: String = song_events.front()[1]
		for packet in song_events:
			if packet[1] != cur:
				$UI/GenerateTracksDialog.popup()
				break
	
	update_grid()
	_on_event_tracks_ready()

func update_grid() -> void:
	grid.columns = conductor.numerator * conductor.denominator
	if events_file:
		grid.rows = 1 + events_file.tracks.size()
	else:
		grid.rows = 1
	
	note_parallax.repeat_times = floori(1088 / grid.get_gridspace_size().x)
	$"UI/Event Tracks/Add Track".custom_maximum_size.y = grid.get_gridspace_size().y
	grid_layer.offset.y = 640 - (grid.rows / 2) * grid.get_gridspace_size().y
	$"Waveform Layer".offset.y =grid_layer.offset.y
	$"UI/Event Tracks".position.y = -grid.get_size().y / 2.0 + (grid_layer.offset.y - 360)
	$"UI/Event Tracks".size.y = 0
	
	get_tree().call_group(&"tracks",  &"queue_free")
	var i: int = 0
	for track in EditorResources.event_tracks:
		var track_instance = TRACK_BUTTON.instantiate()
		
		track_instance.track = i
		track_instance.label = track.name
		track_instance.color = track.color
		track_instance.custom_maximum_size.y = grid.get_gridspace_size().y
		
		%"Event Tracks".add_child(track_instance)
		
		track_instance.add_to_group(&"tracks")
		track_instance.connect(&"selected", select_track.bind(track_instance))
		track_instance.connect(&"removed", remove_track.bind(track_instance))
		i += 1
	
	await Engine.get_main_loop().process_frame
	$"UI/Event Tracks".custom_minimum_size.y = grid.get_size().y

func update_waveforms(time: float = song_position) -> void:
	var time_range: float = get_visible_time() * 1.2
	
	if waveform_nodes.is_empty() and (instrumental_waveforms or vocal_waveforms):
		load_waveforms()
	
	for id in waveform_nodes:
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
		waveform.size.x = time_to_y_position(R) - time_to_y_position(L)
		waveform.position = grid.get_real_position(Vector2(0, 0))
		waveform.size.y = grid.get_gridspace_size().y
		
		waveform.position.x += time_to_y_position(L)

func select_track(node) -> void:
	var track: int = node.track
	selected_notes = []
	var i: int = 0
	for packet in song_events:
		if (NoahTools.array_get(packet, 3, 0) == track): selected_notes.append(i)
		i += 1
	
	SoundManager.tool_mouse_click.play()
	load_section()

func remove_track(node) -> void:
	var track: int = node.track
	node.queue_free()
	
	if events_file:
		events_file.tracks.remove_at(track)
	
	EditorResources.event_tracks.remove_at(track)
	song_events = song_events.filter(func(_event): return NoahTools.array_get(_event, 3, 0) != track)
	
	_on_event_tracks_ready()
	load_section()
	SoundManager.tool_mouse_click.play()
	
	if minimap:
		minimap.refresh(EditorResources.chart.notes, song_events)
	auto_save()


func _on_event_tracks_ready() -> void:
	if EditorResources.chart:
		await Engine.get_main_loop().process_frame
		update_grid()
		load_dividers()

## This assumes that the tempo and meter dictionaries are sorted
func grid_position_to_time(p: Vector2, factor_in_snap: bool = false) -> float:
	var time_change: Vector3 = conductor.get_time_change_at(song_position + start_offset)
	var yR: float = p.x
	if factor_in_snap:
		yR *= time_change.y * time_change.z / chart_snap
	
	var spb: float = (60.0 / time_change.x) * (4.0 / time_change.z)
	return yR * (spb / time_change.z)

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
		y_offset += grid.get_real_position(
			Vector2(time_calc.call(R - L, tempo, tempo_data[L].z) * tempo_data[L].z, 0)).x
		
		L = R
		i += 1
	
	return y_offset

func is_event_at(_name: String, time: float, lane: int = -1) -> bool:
	return (find_event(_name, time, lane) != -1)

## Giving only 1 parameter removes the note at the given index
func remove_note(_name, time: float = -1, lane: int = -1) -> void:
	var i: int
	if time != -1:
		i = find_event(_name, time, lane)
	else:
		i = _name
	
	if i <= -1:
		return
	
	var ev: Array = song_events.get(i)
	if minimap and ev:
		if find_events_within_time(ev[0], conductor.seconds_per_step).size() <= 1: # TODO this still removes events in cases it shouldnt maybe make a custom epsilon or just refresh the entire texture
			minimap.unmap_event_from_image(ev[0])
	
	song_events.remove_at(i)
	if hovered_event == i:
		hovered_event = -1
	
	display_parameters()
	load_section()
	auto_save()


## In the event editor, lane_a is a list of event names
func select_area(L: int, R: int, lane_a: int, lane_b: int) -> void:
	selected_notes = range(L, R + 1).filter(func(i):
		var lane: int = NoahTools.array_get(song_events[i], 3, 0)
		return (lane >= lane_a and lane <= lane_b))
	
	if selected_notes.size() > 0:
		SoundManager.tool_mouse_click.play()
	
	load_section(song_position)


func move_selection(time_distance: float, lane_distance: float) -> void:
	moving_notes = false
	var events: Array = []
	var offset: int = 0
	for i in selected_notes:
		events.insert(0, song_events.pop_at(i - offset))
		offset += 1
	
	for packet in events:
		packet[0] += time_distance
		if !packet.get(3):
			packet.append(0)
		
		packet[3] += lane_distance
		place_event(packet[0], packet[1], packet[2], packet[3], true)
	
	selected_notes = []
	for packet in events:
		var i: int = find_event(packet[1], packet[0], NoahTools.array_get(packet, 3, 0))
		if i != -1:
			selected_notes.append(i)
	
	selected_notes.sort()
	SoundManager.tool_note_place.play()


# Returns the indexes of the new notes
func place_notes(events: Array) -> Array:
	var indices: Array = []
	for event in events:
		place_event(event[0], event[1], event[2].duplicate(true), NoahTools.array_get(event, 3, 0), true)
	
	# Surely there's a cleaner way to do this
	for event in events:
		var i: int = find_event(event[1], event[0], NoahTools.array_get(event, 3, 0))
		if i != -1:
			indices.append(i)
	
	indices.sort()
	if indices.size() == 1:
		display_parameters(indices.back())
	else:
		display_parameters()
	
	return indices

func remove_notes(events: Array) -> void:
	var i: int = 0
	for event in events:
		var _event = song_events[event - i]
		remove_note(_event[1], _event[0])
		i += 1


func cut() -> void:
	if selected_notes.size() > 0:
		undo_redo.create_action("Cut Event(s)")
		var temp: Array = []
		for i in selected_notes:
			var event = song_events[i]
			temp.append([event[0], event[1], event[2], NoahTools.array_get(event, 3, 0)])
		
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
		undo_redo.create_action("Delete Event(s)")
		var temp: Array = []
		for i in selected_notes:
			var event = song_events[i]
			temp.append([event[0], event[1], event[2]])
		
		var temp_idx: Array = selected_notes.duplicate()
		undo_redo.add_do_property(self, &"selected_notes", [])
		undo_redo.add_do_method(remove_notes.bind(temp_idx))
		undo_redo.add_do_method(SoundManager.tool_note_remove.play)
		undo_redo.add_undo_method(place_notes.bind(temp))
		undo_redo.add_undo_property(self, &"selected_notes", selected_notes)
		undo_redo.commit_action()
		
		delete_elapsed = 0.0


func copy() -> void:
	clipboard = []
	for note in selected_notes:
		clipboard.append(song_events[note])
	
	SoundManager.tool_note_place.play()


func delete_stacked_notes() -> void:
	if song_events.size() > 1:
		var i: int = 0
		var deleted: bool = false
		selected_notes = []
		for index in range(song_events.size() - 1):
			var note_a = song_events[index - i]
			var note_b = song_events[index - i + 1]
			
			if (is_equal_approx(note_a[0], note_b[0]) and note_a[1] == note_b[1]):
				deleted = true
				remove_note(index - i)
				i += 1
			
			if deleted:
				SoundManager.tool_note_remove.play()


func select_all() -> void:
	selected_notes = range(song_events.size())
	if selected_notes.size() > 0:
		SoundManager.tool_note_place.play()
	
	load_section()

func change_parameters(i: int, parameters: Array) -> void:
	song_events[i][2] = parameters

func _on_add_track_pressed() -> void:
	var track_name: String = str("Track ", EditorResources.event_tracks.size())
	var track: EventTrack = EventTrack.new(StringName(track_name), NoahTools.generate_colour_from_string(track_name))
	if events_file:
		events_file.tracks.append(track.to_dict())
	
	EditorResources.event_tracks.append(track)
	update_grid()
	load_dividers()
	update_waveforms(song_position)
	load_section()
	SoundManager.tool_mouse_click.play()
	auto_save()

func _on_create_event_about_to_popup() -> void:
	can_chart = false
	if add_event_tree.get_root():
		return
	var events: Array = Event.id_registry.keys()
	
	add_event_tree.clear()
	add_event_tree.create_item()
	
	var category_items: Dictionary[StringName, TreeItem] = {&"Unsorted": add_event_tree.get_root()}
	var unsorted_items: Array[TreeItem] = []
	for id in events:
		var resource: Event = Event.event_from_id(id)
		var parent: TreeItem
		if category_items.has(resource.category):
			parent = category_items[resource.category]
		else:
			parent = add_event_tree.create_item()
			parent.set_text(0, resource.category.capitalize())
			parent.set_tooltip_text(0, resource.category)
			parent.set_custom_font_size(0, 12)
			category_items[resource.category] = parent
		
		var item: TreeItem = add_event_tree.create_item(parent)
		item.set_text(0, resource.id.capitalize())
		item.set_metadata(0, resource.id)
		item.set_tooltip_text(0, resource.description)
		item.set_custom_font_size(0, 12)
		item.set_icon(0, resource.icon)
		item.set_icon_max_width(0, 16)
		if resource.category == &"Unsorted":
			unsorted_items.append(item)
	
	for item in unsorted_items:
		item.move_after(category_items[category_items.keys().back()])

func _on_export_external_popup_canceled() -> void:
	pass # Replace with function body.


func _on_note_skin_window_canceled() -> void:
	pass # Replace with function body.


func _on_note_type_window_selected_note_type(type: Variant) -> void:
	pass # Replace with function body.


func get_corrected_mouse_position() -> Vector2:
	return get_global_mouse_position() - Vector2(camera_2d.position.x - 640, camera_2d.position.y - 360)


func brush_note_type() -> void:
	return

func is_mouse_over_any_ui() -> bool:
	var ret = super()
	
	var mouse = get_corrected_mouse_position()
	
	if parameter_editor and Rect2i(parameter_editor.get_screen_position(), parameter_editor.size).has_point(mouse):
		return true
	
	if Rect2i(%"Event Tracks".get_screen_position(), %"Event Tracks".size).has_point(mouse):
		return true
	
	return ret

# add a event track now
func tree_event_activated() -> void:
	var item: TreeItem = add_event_tree.get_selected()
	var current_event: String = item.get_metadata(0)
	var pararr: Array = []
	var event: Event = Event.event_from_id(current_event)
	for data in event.get_parameter_list():
		pararr.append(event.get(data.name))
	
	SoundManager.tool_note_place.play()
	undo_redo.create_action("Placed Event")
	undo_redo.add_do_method(place_event.bind(current_event_time, current_event, pararr, current_event_lane, true))
	undo_redo.add_undo_method(remove_note.bind(current_event, current_event_time, current_event_lane))
	undo_redo.add_undo_method(display_parameters)
	undo_redo.commit_action()
	display_parameters(find_event(current_event, current_event_time, current_event_lane))
	
	%"Create Event".hide()
	if minimap:
		minimap.map_event_to_image(current_event_time)
	
	update_grid()
	load_dividers()
	close_popup()

## View button item pressed
func view_button_item_pressed(id):
	match id:
		0:
			EditorResources.event_editor = false
			get_tree().change_scene_to_file(Constants.CHART_EDITOR_SCENE)
		
		1:
			can_chart = false
			upper_ui.note_skin_window.popup()
			SoundManager.tool_open_window.play()
		
		3: #increase zoom
			adjust_grid_zoom(0.1)
		4: # reduce zoom
			adjust_grid_zoom(-0.1)
		_:
			print("id: ", id)

## Updates [member note_parallax]'s mirroring properties.
func update_parallax() -> void:
	note_parallax.scroll_offset.x = time_to_y_position(conductor.offset + time_change_offset)
	note_parallax.repeat_size.x = grid.get_size().x

func adjust_grid_zoom(delta: float) -> void:
	grid.zoom.x = clamp(grid.zoom.x + delta, 0.5, 2)
	update_grid()
	load_dividers()
	update_waveforms(song_position)
	note_renderer.update_render_transforms()
	event_renderer.update_render_transforms()
	update_camera_song_position(true)

## Returns the time equivalent of the visible gridspace on screen.
func get_visible_time() -> float:
	var visible_space: float = 1024 / grid.get_gridspace_size().x
	return visible_space * conductor.seconds_per_step

func highlight_note(i: int) -> void:
	var length: float
	if event_renderer.drawn[i - current_visible_events_L].length > 0:
		length = event_renderer.drawn[i - current_visible_events_L].length
	else:
		length = 1.0 / conductor.denominator
	
	length *= grid.get_gridspace_size().x * conductor.denominator
	var rect: Rect2 = Rect2(event_renderer.drawn[i - current_visible_events_L].position,
	Vector2(length, grid.get_gridspace_size().y))
	draw_rect(rect, selected_color)
	draw_rect(rect, Color.LIME, false, 1 / viewport_scaling)
	
	if delete_elapsed > 0.0:
		if delete_elapsed >= DELETE_TIME:
			call_deferred(&"delete")
		else:
			#var colour = Color.ORANGE_RED.lerp(Color.RED, delete_elapsed / DELETE_TIME)
			var colour = Color.from_hsv(lerp(0.33, 0.0, delete_elapsed / DELETE_TIME), 1.0, 1.0)
			#rect.size += Vector2.ONE * 1 / viewport_scaling * 2
			#rect.position -= Vector2.ONE * 1 / viewport_scaling
			
			var r = rect
			r.size.x *= delete_elapsed / DELETE_TIME
			draw_rect(r, colour)
			draw_rect(rect, colour, false, 1 / viewport_scaling)

func highlight_event_box(i: int) -> void:
	var length: float
	if event_renderer.drawn[i - current_visible_events_L].length > 0:
		length = event_renderer.drawn[i - current_visible_events_L].length
	else:
		length = 1.0 / conductor.denominator
	
	length *= grid.get_gridspace_size().x * conductor.denominator
	var rect: Rect2 = Rect2(event_renderer.drawn[i - current_visible_events_L].position,
	Vector2(length, grid.get_gridspace_size().y))
	var color: Color = Color.WHITE
	if EditorResources.event_tracks.get(event_renderer.drawn[i - current_visible_events_L].track):
		color = EditorResources.event_tracks[event_renderer.drawn[i - current_visible_events_L].track].color
	
	draw_rect(rect, Color(color, 0.3))
	draw_rect(rect, color, false, 1 / viewport_scaling)

# main manager of hovering over symbols
func hovering_check() -> void:
	if is_mouse_over_any_ui():
		hovered_event = -1
		return
	
	var cursor_time: float = grid_position_to_time(grid_position) + time_change_offset
	if !event_renderer.data.is_empty() and snapped_position.y > 0 and snapped_position.y < grid.rows:
		var time_range: float = conductor.seconds_per_step / 2
		var i: int = 0
		var min_i: int = -1
		var min_dist: float = INF
		for packet in event_renderer.data:
			# The notes are aligned from the top so I have to add a half range.
			var event_time: float = packet[0] + time_range
			if cursor_time < event_time - time_range or cursor_time > event_time + max(event_renderer.drawn[i].length * conductor.seconds_per_beat - time_range, time_range):
				i += 1
				continue
			
			if (snapped_position.y - 1) != NoahTools.array_get(packet, 3, 0):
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

# goes through the notes to and plays a hit sound when passed
func note_hits() -> void:
	var notes_list: Array = song_events
	if notes_list.size() > 0 and SettingsManager.data.chart_hit_sounds:
		while (current_note < notes_list.size() and (notes_list[current_note][0] <= (song_position + start_offset))):
			var note: Array = notes_list[current_note]
			var song_time: float = song_position + start_offset
			if song_time + conductor.seconds_per_step >= note[0] and song_time - conductor.seconds_per_step <= note[0]:
				SoundManager.tool_hit.play()
			
			current_note += 1

func play_audios(time: float):
	time = clamp(time, 0, music.stream.get_sync_stream(0).get_length() - EPSILON)
	music.play(time + start_offset)
	song_position = time + start_offset
	
	current_note = NoahTools.bsearch_note_data_left_range(song_events, song_position)
	if !song_events.is_empty():
		if song_position > song_events.back()[0]:
			current_note = song_events.size() - 1

func time_marker_gui_input(input: InputEvent, time_change_i: int, rect: ColorRect, rect_bar: ColorRect) -> void:
	if input is InputEventMouseButton:
		if input.button_index == MOUSE_BUTTON_LEFT:
			if input.double_click:
				upper_ui.time_change_window.popup()
				var time: float = conductor.time_changes.keys()[time_change_i]
				var i: int = conductor.time_changes.keys().find(time)
				upper_ui.time_change_window.option_button.select(i)
				upper_ui.time_change_window.current_time_change = i
				open_popup()
	
	if time_change_i <= 0:
		return
	
	if input is InputEventMouseButton:
		if input.button_index == MOUSE_BUTTON_LEFT:
			if input.pressed:
				time_marker_start = snapped_position
			else:
				if !is_zero_approx(abs(snapped_position.x - time_marker_start.x)):
					var erase_callabe: Callable = func(key: float) -> void: conductor.time_changes.erase(key)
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
			rect.position.y -= 96 + grid.get_size().y / 2
			rect.position.x = time_to_y_position(time + time_marker_distance) + rect.size.y
			rect.position += grid.position + grid_layer.offset
			rect_bar.position = grid.position
			rect_bar.position.y -= grid.get_size().y / 2
			rect_bar.position.x = time_to_y_position(time + time_marker_distance)
			rect_bar.position.x -= rect_bar.size.x / 2
			rect_bar.position += grid.position + grid_layer.offset

func flip() -> void:
	return

func _on_generate_tracks_dialog_confirmed() -> void:
	$UI/GenerateTracksDialog.hide()
	var unique_events: Dictionary[String, int] = {}
	for packet in song_events:
		if unique_events.has(packet[1]):
			if !packet.get(3):
				packet.append(unique_events[packet[1]])
		else:
			unique_events[packet[1]] = unique_events.size() + 1
			if events_file:
				var track_name: String = packet[1].capitalize()
				var track: EventTrack = EventTrack.new(StringName(track_name), NoahTools.generate_colour_from_string(track_name))
				EditorResources.event_tracks.append(track)
				if events_file:
					events_file.tracks.append(track.to_dict())
					if !packet.get(3):
						packet.append(unique_events[packet[1]])
	
	update_grid()
	load_dividers()
	load_section()
	auto_save()

func change_note_lengths(notes: Array, delta: float) -> void:
	return

## Displays on the panel an event and its parameters. `-1` clears the panel.
func display_parameters(i: int = -1) -> void:
	get_tree().call_group(&"parameters", &"queue_free")
	if i == -1:
		return
	
	# Event label
	var event_name: String = song_events[i][1]
	var event_parameters: Array = song_events[i][2]
	
	var event: Event = Event.event_from_id(event_name)
	
	if !event:
		var error_label: Label = Label.new()
		error_label.text = "There is no script found for this event."
		error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		parameter_vbox.add_child(error_label)
		error_label.add_to_group(&"parameters")
		return
	
	# event name label
	var event_label: Label = Label.new()
	event_label.text = event_name.capitalize()
	parameter_vbox.add_child(event_label)
	event_label.add_to_group(&"parameters")
	# event description label
	var description_label: Label = Label.new()
	description_label.text = event.description
	description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parameter_vbox.add_child(description_label)
	description_label.add_to_group(&"parameters")
	# Separator
	var sep: HSeparator = HSeparator.new()
	parameter_vbox.add_child(sep)
	sep.add_to_group(&"parameters")
	
	var property_list: Array[Dictionary] = event.get_parameter_list()
	song_events[i][2].resize(property_list.size())
	# Paramerter displays
	var j: int = 0
	for parameter_data in property_list:
		var h_box: HBoxContainer = HBoxContainer.new()
		h_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h_box.custom_minimum_size.y = 32
		h_box.add_to_group(&"parameters")
		parameter_vbox.add_child(h_box)
		
		# Label for parameter name
		var sub_label: Label = Label.new()
		sub_label.text = str(parameter_data.name.capitalize(), ":")
		sub_label.size_flags_horizontal = Control.SIZE_EXPAND
		sub_label.add_to_group(&"parameters")
		h_box.add_child(sub_label)
		
		# Input Control
		var value = NoahTools.array_get(event_parameters, j, "")
		var input_control: Control
		var type: Variant.Type = parameter_data.type
		match type:
			TYPE_BOOL:
				input_control = CheckButton.new()
				if input_control is CheckButton:
					input_control.toggle_mode = true
					input_control.button_pressed = bool(value)
					var change_value: Callable = func(toggled_on: bool) -> void:
						song_events[i][2][j] = toggled_on
						auto_save()
						SoundManager.tool_mouse_click.play()
					
					input_control.toggled.connect(change_value)
			
			TYPE_FLOAT:
				input_control = SpinBox.new()
				if input_control is SpinBox:
					input_control.allow_greater = true
					input_control.allow_lesser = true
					input_control.step = 0.001
					input_control.value = float(value)
					input_control.get_line_edit().add_theme_color_override(&"font_color", highlighter.number_color)
					var change_value: Callable = func(new: float) -> void:
						song_events[i][2][j] = new
						auto_save()
						SoundManager.tool_mouse_click.play()
					
					input_control.value_changed.connect(change_value)
			
			TYPE_INT:
				input_control = SpinBox.new()
				if input_control is SpinBox:
					input_control.allow_greater = true
					input_control.allow_lesser = true
					input_control.step = 1
					input_control.value = int(value)
					input_control.rounded = true
					input_control.get_line_edit().add_theme_color_override(&"font_color", highlighter.number_color)
					var change_value: Callable = func(new: int) -> void:
						song_events[i][2][j] = new
						auto_save()
						SoundManager.tool_mouse_click.play()
					
					input_control.value_changed.connect(change_value)
			
			_:
				if parameter_data.name == "easing":
					input_control = OptionButton.new()
					var idx: int = 0
					var found: bool = false
					for tween_type in NoahTools._tween_options:
						var display: String = tween_type.capitalize()
						if display.ends_with('inout'):
							display = str(display.trim_suffix('inout'), " In-Out")
						elif display.ends_with('outin'):
							display = str(display.trim_suffix('outin'), " Out-In")
						elif display.ends_with('in'):
							display = str(display.trim_suffix('in'), " In")
						elif display.ends_with('out'):
							display = str(display.trim_suffix('out'), " Out")
						
						input_control.add_item(display)
						input_control.set_item_metadata(input_control.item_count - 1, tween_type)
						if tween_type != value.to_lower():
							if !found:
								idx += 1
						else:
							found = true
					
					input_control.select(idx)
					var tween_display: TweenDisplayContainer = TWEEN_DISPLAY_PRELOAD.instantiate()
					tween_display.custom_minimum_size.y = 128
					tween_display.custom_minimum_size.x = 96
					var tween_packet: Array = NoahTools.string_to_ease(StringName(value.to_lower()))
					h_box.add_child(tween_display)
					tween_display.add_to_group(&"parameters")
					tween_display.transition = tween_packet[0]
					tween_display.easing = tween_packet[1]
					
					var change_value: Callable = func(item_idx: int, node: OptionButton) -> void:
						var easing: String = node.get_item_metadata(item_idx)
						song_events[i][2][j] = easing
						var new_tween_packet: Array = NoahTools.string_to_ease(StringName(easing))
						tween_display.transition = new_tween_packet[0]
						tween_display.easing = new_tween_packet[1]
						auto_save()
						SoundManager.tool_mouse_click.play()
					
					input_control.get_popup().add_to_group(&"windows")
					input_control.item_selected.connect(change_value.bind(input_control))
				elif parameter_data.name == "anim_context":
					input_control = OptionButton.new()
					var idx: int = 0
					var found: bool = false
					var options: PackedStringArray = ["sing", "dance", "special", "locked", "none"]
					for tween_type in options:
						input_control.add_item(tween_type.capitalize())
						input_control.set_item_metadata(input_control.item_count - 1, tween_type)
						if tween_type != value.to_lower():
							if !found:
								idx += 1
						else:
							found = true
					
					input_control.select(idx)
					var change_value: Callable = func(item_idx: int, node: OptionButton) -> void:
						var context: String = node.get_item_metadata(item_idx)
						song_events[i][2][j] = context
						auto_save()
						SoundManager.tool_mouse_click.play()
					
					input_control.get_popup().add_to_group(&"windows")
					input_control.item_selected.connect(change_value.bind(input_control))
				else:
					input_control = CodeEdit.new()
					if input_control is CodeEdit:
						input_control.syntax_highlighter = highlighter
						if type == TYPE_STRING or type == TYPE_STRING_NAME or type == TYPE_NODE_PATH:
							input_control.text = str('\"', value, '\"')
						else:
							input_control.text = str(value)
						
						input_control.gui_input.connect(parameter_text_submitted.bind(input_control))
						var fake_input: InputEventKey = InputEventKey.new()
						fake_input.keycode = KEY_ENTER
						fake_input.pressed = true
						input_control.focus_exited.connect(parameter_text_submitted.bind(fake_input, input_control))
		
		input_control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		input_control.set_meta(&"event", i)
		input_control.set_meta(&"index", j)
		h_box.add_child(input_control)
		input_control.add_to_group(&"parameters")
		j += 1

func parameter_text_submitted(input: InputEvent, node: CodeEdit) -> void:
	if input is InputEventKey:
		if input.is_pressed() and input.keycode == KEY_ENTER and !input.shift_pressed:
			node.accept_event()
			var expression: Expression = Expression.new()
			var error = expression.parse(node.text)
			if error != OK:
				printerr(expression.get_error_text())
				return
			
			var result = expression.execute()
			if not expression.has_execute_failed():
				var event: int = node.get_meta(&"event")
				var i: int = node.get_meta(&"index")
				song_events[event][2][i] = result
				if result is String:
					node.text = str('\"', result, '\"')
				else:
					node.text = str(result)
				
				SoundManager.tool_mouse_click.play()
				load_section()
				auto_save()
