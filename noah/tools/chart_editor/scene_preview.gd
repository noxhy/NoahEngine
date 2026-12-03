extends Window

var chart_editor: ChartEditor
var current_scene: BasicSong

@onready var texture_rect: TextureRect = $TextureRect
@onready var sub_viewport: SubViewport = $SubViewportContainer/SubViewport

func load_scene(path: String):
	if !visible:
		if current_scene:
			current_scene.queue_free()
	
	if !current_scene and ResourceLoader.exists(path):
		GameManager.current_song = EditorResources.song
		GameManager.difficulty = EditorResources.difficulty
		sub_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		current_scene = load(path).instantiate()
		current_scene.is_preview = true
		sub_viewport.add_child(current_scene)
		current_scene.playstate.is_preview = true
		current_scene.playstate.current_note = EditorResources.chart.notes.size()
	else:
		if current_scene:
			current_scene.queue_free()

func _process(delta: float) -> void:
	if visible and current_scene and current_scene.get_viewport():
		if !chart_editor.music.playing:
			current_scene.playstate.current_event = 0
		
		texture_rect.texture = current_scene.get_viewport().get_texture()

func _on_about_to_popup() -> void:
	SoundManager.tool_open_window.play()
	load_scene(EditorResources.song.scene)


func _on_close_requested() -> void:
	hide()
