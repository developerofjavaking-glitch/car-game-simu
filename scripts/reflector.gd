class_name Reflector
extends SubViewport
# planar reflection: render the scene again from a camera mirrored in the water plane

const HIDDEN_LAYER := 2     # water, beach and particles are not drawn into the mirror
var cam := Camera3D.new()
var plane_y := 0.0
var active := false
var scale_factor := 0.4

func _ready():
	add_child(cam)
	cam.cull_mask = 0xFFFFF & ~(1 << (HIDDEN_LAYER - 1))
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	msaa_3d = Viewport.MSAA_DISABLED
	positional_shadow_atlas_size = 0

func follow(main: Camera3D, on: bool):
	active = on
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if not on:
		return
	var want := Vector2i(get_parent().get_viewport().get_visible_rect().size * scale_factor)
	if size != want:
		size = want
	var t := main.global_transform
	var flip := Vector3(1, -1, 1)
	cam.global_transform = Transform3D(Basis(t.basis.x * flip, -(t.basis.y * flip), t.basis.z * flip),
		Vector3(t.origin.x, 2.0 * plane_y - t.origin.y, t.origin.z))
	cam.fov = main.fov
	cam.far = minf(main.far, 500.0)
