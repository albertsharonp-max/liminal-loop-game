extends CharacterBody3D

@export var speed: float = 3.5
@export var mouse_sensitivity: float = 0.002

const AR_SUDUT_DETEKSI_COS := 0.85
const AR_JARAK_MAKS := 13.5

var bob_freq: float = 2.4
var bob_amp: float = 0.04
var t_bob: float = 0.0
var bisa_melangkah: bool = true
var ar_aktif: bool = false
var vr_aktif: bool = false
var terkunci: bool = false
var _default_camera_y: float = 0.0

var _layar_tamat_3d: MeshInstance3D
var _mat_tamat_3d: StandardMaterial3D
var _label_tamat_3d: Label3D

@onready var head: Node3D = $Head
@onready var camera: XRCamera3D = $Head/XROrigin3D/XRCamera3D
@onready var step_sound: AudioStreamPlayer3D = $StepSound
@onready var ar_hud: CanvasLayer = $AR_HUD
@onready var ar_label_2d: Label = get_node_or_null("AR_HUD/Label")
@onready var ar_hud_3d: Label3D = get_node_or_null("Head/XROrigin3D/XRCamera3D/AR_HUD_3D")
@onready var player_model: Node3D = get_node_or_null("PlayerModel")

func _ready() -> void:
	_default_camera_y = camera.position.y
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_siapkan_hud_vr()
	set_mode_ar(false)

	if ProjectSettings.get_setting("xr/openxr/enabled", false):
		var openxr := XRServer.find_interface("OpenXR")
		if openxr and (openxr.is_initialized() or openxr.initialize()):
			get_viewport().use_xr = true
			vr_aktif = true
			set_mode_ar(ar_aktif)

func _siapkan_hud_vr() -> void:
	if ar_hud_3d:
		ar_hud_3d.position = Vector3(0.0, 0.28, -1.4)
		ar_hud_3d.pixel_size = 0.0022

	_layar_tamat_3d = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(4.0, 4.0)
	_layar_tamat_3d.mesh = quad
	_layar_tamat_3d.position = Vector3(0.0, 0.0, -0.35)
	_layar_tamat_3d.visible = false

	_mat_tamat_3d = StandardMaterial3D.new()
	_mat_tamat_3d.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_tamat_3d.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_tamat_3d.no_depth_test = true
	_mat_tamat_3d.render_priority = 100
	_mat_tamat_3d.albedo_color = Color(1.0, 1.0, 1.0, 0.0)
	_layar_tamat_3d.material_override = _mat_tamat_3d
	camera.add_child(_layar_tamat_3d)

	_label_tamat_3d = Label3D.new()
	_label_tamat_3d.text = "ANDA BERHASIL KELUAR DARI LOOP\n(Tekan R untuk mengulang)"
	_label_tamat_3d.position = Vector3(0.0, 0.0, -0.30)
	_label_tamat_3d.pixel_size = 0.0014
	_label_tamat_3d.no_depth_test = true
	_label_tamat_3d.render_priority = 101
	_label_tamat_3d.modulate = Color(0.08, 0.08, 0.08, 0.0)
	_label_tamat_3d.outline_size = 0
	_label_tamat_3d.visible = false
	camera.add_child(_label_tamat_3d)

func set_progress_tamat(alpha: float) -> void:
	var tampil := alpha > 0.001 and vr_aktif
	if _layar_tamat_3d:
		_layar_tamat_3d.visible = tampil
		_mat_tamat_3d.albedo_color.a = alpha
	if _label_tamat_3d:
		_label_tamat_3d.visible = tampil
		_label_tamat_3d.modulate.a = alpha

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if event.is_action_pressed("scan_ar"):
		set_mode_ar(not ar_aktif)

	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_V:
		toggle_mode_vr()

	if terkunci:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		if not vr_aktif:
			head.rotate_x(-event.relative.y * mouse_sensitivity)
			head.rotation.x = clamp(head.rotation.x, deg_to_rad(-80), deg_to_rad(80))

func set_mode_ar(aktif: bool) -> void:
	ar_aktif = aktif
	camera.set_cull_mask_value(2, aktif)
	if ar_hud:
		ar_hud.visible = aktif and not vr_aktif
	if ar_hud_3d:
		ar_hud_3d.visible = aktif and vr_aktif
	if aktif:
		_perbarui_label_ar(_cek_deteksi_anomali())
	else:
		_perbarui_label_ar(false)

func toggle_mode_vr() -> void:
	if not vr_aktif:
		var xr_interface: XRInterface = null
		if ProjectSettings.get_setting("xr/openxr/enabled", false):
			var openxr := XRServer.find_interface("OpenXR")
			if openxr and (openxr.is_initialized() or openxr.initialize()):
				xr_interface = openxr
		if xr_interface == null:
			var mobile_vr := XRServer.find_interface("Native mobile")
			if mobile_vr and (mobile_vr.is_initialized() or mobile_vr.initialize()):
				mobile_vr.set("eye_height", 0.0)
				xr_interface = mobile_vr
		if xr_interface != null:
			XRServer.primary_interface = xr_interface
			get_viewport().use_xr = true
			vr_aktif = true
			head.rotation.x = 0.0
			camera.position.y = _default_camera_y
			set_mode_ar(ar_aktif)
			if _mat_tamat_3d:
				set_progress_tamat(_mat_tamat_3d.albedo_color.a)
			print("[XR] Mode Stereoscopic VR Aktif")
	else:
		get_viewport().use_xr = false
		var active_xr := XRServer.get_primary_interface()
		if active_xr:
			active_xr.uninitialize()
		XRServer.primary_interface = null

		vr_aktif = false
		camera.current = true
		camera.keep_aspect = Camera3D.KEEP_HEIGHT
		camera.fov = 75.0
		camera.position.y = _default_camera_y
		camera.rotation = Vector3.ZERO

		# Paksa Window menghitung ulang ukuran render buffer agar kembali ke rasio 16:9
		var win := get_window()
		var skala_awal := win.content_scale_factor
		win.content_scale_factor = skala_awal + 0.001
		win.content_scale_factor = skala_awal

		set_mode_ar(ar_aktif)
		set_progress_tamat(0.0)
		print("[XR] Kembali ke Mode Desktop")

func set_terkunci(nilai: bool) -> void:
	terkunci = nilai
	if terkunci:
		velocity = Vector3.ZERO
		if player_model and player_model.has_method("set_moving"):
			player_model.set_moving(false)

func reset_kondisi() -> void:
	terkunci = false
	velocity = Vector3.ZERO
	rotation = Vector3.ZERO
	head.rotation = Vector3.ZERO
	t_bob = 0.0
	camera.position.y = _default_camera_y
	bisa_melangkah = true
	set_progress_tamat(0.0)
	if player_model and player_model.has_method("set_moving"):
		player_model.set_moving(false)

func _process(_delta: float) -> void:
	if ar_aktif:
		_perbarui_label_ar(_cek_deteksi_anomali())

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta

	if terkunci:
		velocity.x = move_toward(velocity.x, 0.0, speed)
		velocity.z = move_toward(velocity.z, 0.0, speed)
		move_and_slide()
		if player_model and player_model.has_method("set_moving"):
			player_model.set_moving(false)
		return

	var input_dir := Input.get_vector("kiri", "kanan", "maju", "mundur")
	var direction := _hitung_arah_gerak(input_dir)

	if direction != Vector3.ZERO:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed)
		velocity.z = move_toward(velocity.z, 0.0, speed)

	move_and_slide()

	var kecepatan_datar := Vector2(velocity.x, velocity.z).length()
	if player_model and player_model.has_method("set_moving"):
		player_model.set_moving(kecepatan_datar > 0.1 and is_on_floor())

	if kecepatan_datar > 0.1 and is_on_floor():
		t_bob = wrapf(t_bob + delta * kecepatan_datar, 0.0, TAU / bob_freq)
		var gelombang_sinus := sin(t_bob * bob_freq)
		if not vr_aktif:
			camera.position.y = _default_camera_y + gelombang_sinus * bob_amp

		if gelombang_sinus < -0.9 and bisa_melangkah:
			step_sound.pitch_scale = randf_range(0.9, 1.1)
			step_sound.play()
			bisa_melangkah = false
		elif gelombang_sinus > 0.0:
			bisa_melangkah = true
	else:
		if not vr_aktif:
			camera.position.y = move_toward(camera.position.y, _default_camera_y, delta * 2.0)
		bisa_melangkah = true

func _hitung_arah_gerak(input_dir: Vector2) -> Vector3:
	if input_dir == Vector2.ZERO:
		return Vector3.ZERO
	if vr_aktif:
		var cam_basis := camera.global_transform.basis
		var forward := -cam_basis.z
		forward.y = 0.0
		var right := cam_basis.x
		right.y = 0.0
		if forward.length_squared() > 0.0001 and right.length_squared() > 0.0001:
			return (right.normalized() * input_dir.x + forward.normalized() * (-input_dir.y)).normalized()
	return (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

func _cek_deteksi_anomali() -> bool:
	var cam_pos := camera.global_position
	var arah_pandang := -camera.global_transform.basis.z.normalized()
	var kanan_cam := camera.global_transform.basis.x.normalized()
	var space_state := get_world_3d().direct_space_state

	for lorong in get_tree().get_nodes_in_group("lorong"):
		if lorong.name != "Lorong_Tengah":
			continue
		if not lorong.visible or not lorong.has_method("get_info_deteksi_anomali"):
			continue
		var info: Dictionary = lorong.get_info_deteksi_anomali()
		if info.is_empty() or not info.get("aktif", true):
			continue

		var base_pos: Vector3 = info.get("posisi", Vector3.ZERO)
		var node_anomali: Node = info.get("node_anomali", null)

		var titik_cek: Array[Vector3] = [
			base_pos,
			base_pos - kanan_cam * 0.35,
			base_pos + kanan_cam * 0.35,
			base_pos + Vector3(0.0, 0.45, 0.0),
			base_pos - Vector3(0.0, 0.45, 0.0)
		]

		var exclude_list: Array[RID] = [get_rid()]
		var collider_tunggal = info.get("collider", null)
		if collider_tunggal is CollisionObject3D:
			exclude_list.append(collider_tunggal.get_rid())
		for col in info.get("colliders", []):
			if col is CollisionObject3D:
				exclude_list.append(col.get_rid())

		for target_pos in titik_cek:
			var vektor_target := target_pos - cam_pos
			var jarak := vektor_target.length()
			if jarak <= 0.001 or jarak > AR_JARAK_MAKS:
				continue

			if arah_pandang.dot(vektor_target / jarak) < AR_SUDUT_DETEKSI_COS:
				continue

			var query := PhysicsRayQueryParameters3D.create(cam_pos, target_pos)
			query.exclude = exclude_list

			var hasil := space_state.intersect_ray(query)
			if hasil.is_empty():
				return true
			if node_anomali != null and (hasil.collider == node_anomali or node_anomali.is_ancestor_of(hasil.collider)):
				return true
			if hasil.position.distance_to(target_pos) < 0.75:
				return true

	return false

func _perbarui_label_ar(terdeteksi: bool) -> void:
	var teks := "[ AR VISOR: AKTIF - SPEKTRUM ANOMALI TERDETEKSI ]" if terdeteksi else "[ AR VISOR: AKTIF - TIDAK TERDETEKSI ANOMALI ]"
	var warna := Color(1.0, 0.25, 0.25, 1.0) if terdeteksi else Color(0.0, 0.94, 1.0, 1.0)

	if ar_label_2d:
		ar_label_2d.text = teks
		ar_label_2d.add_theme_color_override("font_color", warna)
	if ar_hud_3d:
		ar_hud_3d.text = teks
		ar_hud_3d.modulate = warna
