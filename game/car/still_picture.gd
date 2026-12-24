class_name StillPicture
extends Control
## Something drawn once and then used as a texture. Letters need a few frames to
## load, so it redraws for a moment before it switches itself off.

var frames := 0


func _process(_delta: float) -> void:
	queue_redraw()
	frames += 1
	if frames > 12:
		(get_viewport() as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
		set_process(false)


## Puts the picture in a small hidden view under `parent` and returns its texture.
func texture(parent: Node, pixels: Vector2i) -> Texture2D:
	var view := SubViewport.new()
	view.size = pixels
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	size = pixels
	view.add_child(self)
	parent.add_child(view)
	return view.get_texture()
