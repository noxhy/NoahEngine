@tool
extends Marker2D
class_name NoahMarker2D
## Marker2D but with a camera bounds preview. Also has [member id] for more consistent behavior with [code]camera_positions[/code] group.

@warning_ignore("unused_private_class_variable")
@export_tool_button("Teleport Camera here", "Camera") var _tool_tp_cam_here_button: Callable = _tool_tp_cam_here

func _tool_tp_cam_here() -> void:
	if not Engine.is_editor_hint():
		return
	if not is_inside_tree():
		return
	_find_camera_2d(get_tree().edited_scene_root)
	if not _camera2d_ref:
		return
	
	_camera2d_ref.global_position = global_position

## id used for [code]camera_positions[/code] group.
@export var id: int = -1

## The colour of the camera bounds of this marker
@export var _bounds_colour: Color = Color.RED

@export_enum("Enemy","Misc","Player") var preset_colours: int :
	set(v):
		preset_colours = v
		match v:
			0:
				_bounds_colour = Color.RED
			1:
				_bounds_colour = Color.YELLOW
			2:
				_bounds_colour = Color.GREEN

## Whether the camera bounds should be visible
@export var _bounds_visible: bool = true 

var window_size: Vector2
var _draw_helper: Node2D

func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE:
		if _draw_helper:
			_draw_helper.queue_free()
	elif what == NOTIFICATION_ENTER_TREE:
		if Engine.is_editor_hint() and id == -1:
			var markers: Array = []
			_find_markers(get_tree().edited_scene_root, markers)
			id = markers.size() - 1
			
			if id < 3:
				if id == 1:
					preset_colours = 0
				elif id == 0:
					preset_colours = 2
				else:
					preset_colours = 1
			else:
				_bounds_colour = NoahTools.generate_colour_from_string(str(id))

func _enter_tree() -> void:
	if not is_in_group(&'camera_positions'):
		add_to_group(&"camera_positions", true)

func _gen_camera_view():
	window_size = Vector2(
		ProjectSettings.get_setting_with_override(&"display/window/size/viewport_width"),
		ProjectSettings.get_setting_with_override(&"display/window/size/viewport_height")
	)
	if not is_inside_tree():
		return
	
	_draw_helper = Node2D.new()
	_draw_helper.z_index = 4096
	_draw_helper.top_level = true
	_draw_helper.draw.connect(_draw_camera_view)
	get_tree().edited_scene_root.add_child.call_deferred(_draw_helper)
	
func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		if _draw_helper:
			_draw_helper.queue_redraw()
		else:
			_gen_camera_view()
			

var _camera2d_ref: Camera2D
func _find_camera_2d(parent: Node):
	if _camera2d_ref:
		return
		
	for child in parent.get_children():
		if _camera2d_ref:
			break
		
		if child is Camera2D:
			_camera2d_ref = child
		
		_find_camera_2d(child)

func _find_markers(parent: Node, markers: Array):
	for child in parent.get_children():
		if child is NoahMarker2D:
			markers.append(child)
		
		_find_markers(child, markers)

func _draw_camera_view() -> void:
	if Engine.is_editor_hint() and _bounds_visible and visible:
		
		_find_camera_2d(get_tree().edited_scene_root)
		if not _camera2d_ref:
			return
		
		var rect := Rect2(global_position.x - _camera2d_ref.position.x * 0.5, \
			global_position.y - _camera2d_ref.position.y * 0.5, \
			window_size.x / _camera2d_ref.zoom.x, \
			window_size.y / _camera2d_ref.zoom.y)
		
		var viewport_rect: Vector2 = EditorInterface.get_editor_viewport_2d().global_canvas_transform.get_scale()
		
		_draw_helper.draw_set_transform(global_position, global_rotation)
		_draw_helper.draw_rect(Rect2(-rect.size / 2, rect.size), _bounds_colour, false, 1.0 / minf(viewport_rect.x, viewport_rect.y))
