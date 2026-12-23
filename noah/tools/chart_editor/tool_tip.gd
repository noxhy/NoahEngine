extends RichTextLabel

var chart_editor: ChartEditor

var mouse_offset: Vector2 = Vector2(10, 5)

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	chart_editor = get_parent().get_parent()
	
	var stylebox = StyleBoxFlat.new()
	stylebox.set_expand_margin(SIDE_LEFT, 2)
	stylebox.set_expand_margin(SIDE_RIGHT, 2)
	stylebox.bg_color = Color(0.0, 0.0, 0.0, 0.686)
	add_theme_stylebox_override("normal", stylebox)
	
	fit_content = true
	scroll_active = false
	autowrap_mode = TextServer.AUTOWRAP_OFF
	bbcode_enabled = true

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	visible = EditorResources.chart and chart_editor and chart_editor.is_mouse_over_grid() and (chart_editor.hovered_event != -1 or chart_editor.hovered_note != -1)
	if not visible:
		return

	var last_text = text
	if chart_editor.hovered_note != -1:
		var note: Array = EditorResources.chart.notes[chart_editor.hovered_note]
		var text_str: String = get_instructions_str() + '\n' + get_time_str(note[0])
		
		if note[2] > 0:
			text_str += '\nLength: %s' % str(note[2])
		if not note[3].is_empty():
			text_str += '\nType: %s' % str(note[3])
		
		text = text_str
	elif chart_editor.hovered_event != -1:
		var ev: Array = chart_editor.song_events[chart_editor.hovered_event]
		
		text = get_instructions_str() + '\n' + get_time_str(ev[0]) + '\n' + get_event_str()
	
	if last_text != text:
		size = get_minimum_size()
	
	position = get_global_mouse_position() + mouse_offset
	
	var edge: Vector2 = get_screen_position() + size
	
	if edge.x > 1280:
		position.x -= size.x + mouse_offset.x
	if edge.y > 720:
		position.y -= size.y + mouse_offset.y

func get_instructions_str() -> String:
	if EditorResources.event_editor:
		return "[img=16]res://addons/at-icons/node/mouse_right.svg[/img] Delete\n" + \
				"[img=16]res://addons/at-icons/node/shift.svg[/img] + [img=16]res://addons/at-icons/node/mouse_right.svg[/img]" + \
					" Instant Delete"
	else:
		if chart_editor.hovered_event != -1:
			return '[img=16]res://addons/at-icons/node/shift.svg[/img] Access Event Editor to edit events'
		
		return '[img=16]res://addons/at-icons/node/mouse_left.svg[/img] Select Note ' + \
				'[img=16]res://addons/at-icons/node/mouse_right.svg[/img] Delete Note'

func get_event_str() -> String:
	if chart_editor.name != 'Chart Editor':
		var event: Array = chart_editor.song_events[chart_editor.hovered_event]
		var parameters = chart_editor.song_events[chart_editor.hovered_event][2]
		return str(event[1], ': [%s]' % ", ".join(PackedStringArray(parameters)))
	
	var found_events = chart_editor.find_events_at(chart_editor.song_events[chart_editor.hovered_event][0])
	
	var ret: String = ''
	
	for ev_idx in found_events:
		var ev = chart_editor.song_events[ev_idx]
		var ev_params = ev[2]
		ret += ev[1] + ': [%s]' % ", ".join(PackedStringArray(ev_params)) + '\n'
	return ret.strip_edges()

func get_time_str(time: float) -> String:
	var beat_time = chart_editor.conductor.get_beat_at(time) + 1
	var step_time = chart_editor.conductor.get_step_at(time) + 1
	
	var time_format: String
	if Input.is_key_pressed(KEY_ALT):
		time_format = "%.2f" % time
	else:
		time_format = NoahTools.format_time(time)
	
	return 'Time: ' + "(%s, b: %s, s: %s)" % [time_format, str(beat_time), str(step_time)]
