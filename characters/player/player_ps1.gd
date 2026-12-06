extends Node3D
## Attach this to the root node of the imported player.glb scene
## (e.g. make a new inherited scene from player.glb and put this script on its root).
##
## - Replaces the imported materials with the PS1 shader, keeping the atlas texture.
## - Loops the "idle" and "walk" animations that are baked into the .glb.
## - The model faces +Z (glTF convention). If it walks backwards in your game,
##   set `face_forward_fix` to true to turn it 180 degrees around Y.

@export var ps1_shader: Shader                    ## drag ps1.gdshader here
@export var snap_resolution := Vector2(320, 240)  ## lower = more vertex wobble
@export_range(0.0, 1.0) var affine_amount := 1.0  ## 0 = off, 1 = full texture warping
@export_range(2.0, 64.0) var color_levels := 32.0
@export var face_forward_fix := false

var _anim: AnimationPlayer
var _idle: StringName = &""
var _walk: StringName = &""


func _ready() -> void:
	if face_forward_fix:
		rotate_y(PI)
	_apply_ps1_material()
	_setup_animation()
	play_idle()


func _apply_ps1_material() -> void:
	if ps1_shader == null:
		push_warning("player_ps1.gd: assign ps1_shader (ps1.gdshader) in the inspector.")
		return
	var meshes := find_children("*", "MeshInstance3D", true, false)
	var tex: Texture2D = null
	for mi in meshes:
		var m := (mi as MeshInstance3D).get_active_material(0)
		if m is BaseMaterial3D and m.albedo_texture != null:
			tex = m.albedo_texture
			break
	var mat := ShaderMaterial.new()
	mat.shader = ps1_shader
	mat.set_shader_parameter("albedo_tex", tex)
	mat.set_shader_parameter("snap_resolution", snap_resolution)
	mat.set_shader_parameter("affine_amount", affine_amount)
	mat.set_shader_parameter("color_levels", color_levels)
	for mi in meshes:
		var mesh_inst := mi as MeshInstance3D
		mesh_inst.material_override = mat
		# Hanya sembunyikan kepala dari kamera FPS; badan, tangan, dan kaki tetap tampil utuh
		if mesh_inst.name.contains("Head"):
			mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func _setup_animation() -> void:
	_anim = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim == null:
		return
	for n in _anim.get_animation_list():
		var a := _anim.get_animation(n)
		a.loop_mode = Animation.LOOP_LINEAR
		var s := String(n)
		if s.contains("idle"):
			_idle = n
		elif s.contains("walk"):
			_walk = n


func play_idle() -> void:
	if _anim and _idle != &"" and _anim.current_animation != String(_idle):
		_anim.play(_idle, 0.15)


func play_walk(speed_scale := 1.0) -> void:
	if _anim and _walk != &"":
		_anim.speed_scale = speed_scale
		if _anim.current_animation != String(_walk):
			_anim.play(_walk, 0.15)


## Call from your movement code, e.g. set_moving(velocity.length() > 0.1)
func set_moving(moving: bool, speed_scale := 1.0) -> void:
	if moving:
		play_walk(speed_scale)
	else:
		_anim.speed_scale = 1.0
		play_idle()
