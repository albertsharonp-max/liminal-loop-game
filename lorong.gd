extends Node3D

var _flicker_timer: float = 0.0
var anomali_aktif_index: int = -1

@onready var struktur_lorong: CSGCombiner3D = $CSGCombiner3D
@onready var label_lantai: Label3D = $LabelLantai
@onready var anomali_1: Node3D = $AnomaliContainer/Anomali1
@onready var lampu_merah: OmniLight3D = $AnomaliContainer/Anomali1/LampuMerah
@onready var siluet_tubuh: Node3D = $AnomaliContainer/Anomali2/CSGCylinder3D
@onready var siluet_mata: Node3D = $AnomaliContainer/Anomali2/CSGSphere3D
@onready var label_anomali_3: Label3D = $AnomaliContainer/Anomali3/Label3D
@onready var anomali_5: Node3D = $AnomaliContainer/Anomali5
@onready var daftar_anomali: Array[Node] = $AnomaliContainer.get_children()
@onready var suara_anomali: AudioStreamPlayer3D = $SuaraAnomali
@onready var collider_anomali_4: CSGBox3D = $AnomaliContainer/Anomali4/CSGBox3D

func _ready() -> void:
	add_to_group("lorong")
	set_status_lorong(-1, 0, false)

func _process(delta: float) -> void:
	if anomali_1.visible:
		_flicker_timer -= delta
		if _flicker_timer <= 0.0:
			lampu_merah.light_energy = randf_range(0.2, 4.0)
			_flicker_timer = randf_range(0.05, 0.12)
		
	if anomali_5.visible:
		anomali_5.rotate_y(delta * 1.2)

func set_lorong_aktif(aktif: bool) -> void:
	visible = aktif
	struktur_lorong.use_collision = aktif
	if not aktif:
		collider_anomali_4.use_collision = false
		suara_anomali.stream_paused = true

func set_status_lorong(index_anomali: int, nomor_lantai: int, izinkan_suara: bool = true) -> void:
	anomali_aktif_index = index_anomali
	if nomor_lantai >= 8:
		label_lantai.text = "LANTAI 8\nANDA BEBAS"
	else:
		label_lantai.text = "LANTAI " + str(nomor_lantai)
		
	for i in range(daftar_anomali.size()):
		if daftar_anomali[i] is Node3D:
			daftar_anomali[i].visible = (i == index_anomali)
		
	# Aktifkan collision balok penyempit HANYA jika Anomali 4 (index 3) sedang muncul
	collider_anomali_4.use_collision = visible and (index_anomali == 3)
	
	if izinkan_suara and index_anomali != -1:
		if not suara_anomali.playing:
			suara_anomali.play()
		suara_anomali.stream_paused = false
	else:
		suara_anomali.stream_paused = true

func get_info_deteksi_anomali() -> Dictionary:
	if anomali_aktif_index < 0:
		return {}
	var nama_anomali := "Anomali" + str(anomali_aktif_index + 1)
	var node_anomali := get_node_or_null("AnomaliContainer/" + nama_anomali)
	if node_anomali == null or not node_anomali.visible:
		return {}

	var info := _cari_info_visual_anomali(node_anomali)
	info["aktif"] = true
	info["node_anomali"] = node_anomali
	return info

func _cari_info_visual_anomali(root_anomali: Node3D) -> Dictionary:
	var titik_valid: Array[Vector3] = []
	var daftar_collider: Array[CollisionObject3D] = []

	for anak in root_anomali.find_children("*", "", true, false):
		if anak is CollisionObject3D:
			daftar_collider.append(anak)

		if anak is VisualInstance3D and anak.visible:
			var aabb: AABB = anak.get_aabb()
			if aabb.size.length_squared() > 0.0001:
				var pusat_lokal := aabb.position + aabb.size * 0.5
				titik_valid.append(anak.global_transform * pusat_lokal)
			else:
				titik_valid.append(anak.global_position)
		elif anak is Light3D and anak.visible:
			titik_valid.append(anak.global_position)

	var pusat := root_anomali.global_position
	if not titik_valid.is_empty():
		var total := Vector3.ZERO
		for p in titik_valid:
			total += p
		pusat = total / float(titik_valid.size())

	return {
		"posisi": pusat,
		"colliders": daftar_collider
	}
