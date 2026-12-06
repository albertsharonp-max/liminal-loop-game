extends Node3D

const OFFSET_LORONG := Vector3(10.0, 0.0, -16.0)
const TOTAL_ANOMALI := 5
const TELEPORT_COOLDOWN_MSEC := 150

var lantai_sekarang: int = 0
var ada_anomali: bool = false
var arah_maju: bool = true
var sudah_keluar: bool = false
var _terakhir_teleport_msec: int = -TELEPORT_COOLDOWN_MSEC

@onready var player: CharacterBody3D = $Player
@onready var lorong_belakang: Node3D = $Lorong_Belakang
@onready var lorong_tengah: Node3D = $Lorong_Tengah
@onready var lorong_depan: Node3D = $Lorong_Depan
@onready var semua_lorong := [lorong_belakang, lorong_tengah, lorong_depan]
@onready var exit_depan: Node3D = $ExitDepan
@onready var exit_belakang: Node3D = $ExitBelakang
@onready var layar_putih: ColorRect = $LayarTamat/ColorRect

func _ready() -> void:
	reset_permainan()

func _process(delta: float) -> void:
	if sudah_keluar:
		layar_putih.modulate.a = move_toward(layar_putih.modulate.a, 1.0, delta * 0.8)
		if player and player.has_method("set_progress_tamat"):
			player.set_progress_tamat(layar_putih.modulate.a)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: paksa_anomali(0)
			KEY_2: paksa_anomali(1)
			KEY_3: paksa_anomali(2)
			KEY_4: paksa_anomali(3)
			KEY_5: paksa_anomali(4)
			KEY_0:
				if lantai_sekarang >= 8 or sudah_keluar:
					print("[DEMO] Lantai 8 sudah terbuka, tekan R untuk reset")
					return
				ada_anomali = false
				sinkronkan_lorong(-1)
				print("[DEMO] Dipaksa Normal")
			KEY_8:
				lantai_sekarang = 8
				ada_anomali = false
				sudah_keluar = false
				layar_putih.visible = false
				layar_putih.modulate.a = 0.0
				if player.has_method("set_terkunci"):
					player.set_terkunci(false)
				if player.has_method("set_progress_tamat"):
					player.set_progress_tamat(0.0)
				sinkronkan_lorong(-1)
				aktifkan_pintu_keluar()
				print("[DEMO] Lompat ke Lantai 8 (Pintu Keluar Terbuka)")
			KEY_R:
				reset_permainan()
				print("[DEMO] Reset ke Lantai 0")

# Mengatur tampilan, collision, sekaligus sensor Area3D pintu keluar
func set_status_exit(exit_node: Node3D, aktif: bool) -> void:
	exit_node.visible = aktif
	for child in exit_node.get_children():
		if child is CSGBox3D:
			child.use_collision = aktif
		elif child is Area3D:
			child.set_deferred("monitoring", aktif)

func reset_permainan() -> void:
	lantai_sekarang = 0
	ada_anomali = false
	arah_maju = true
	sudah_keluar = false
	
	# Sembunyikan layar tamat 2D (Desktop) & 3D (VR)
	layar_putih.visible = false
	layar_putih.color = Color(1.0, 1.0, 1.0, 1.0)
	layar_putih.modulate.a = 0.0
	if player and player.has_method("set_progress_tamat"):
		player.set_progress_tamat(0.0)
	
	# Kembalikan posisi, rotasi, kontrol, dan animasi idle karakter ke titik awal
	player.global_position = Vector3(0.0, 0.5, -1.5)
	if player.has_method("reset_kondisi"):
		player.reset_kondisi()
	else:
		player.rotation = Vector3.ZERO
	
	# Aktifkan kembali visual & collision lorong depan dan belakang
	if $Lorong_Depan.has_method("set_lorong_aktif"):
		$Lorong_Depan.set_lorong_aktif(true)
		$Lorong_Belakang.set_lorong_aktif(true)
	else:
		$Lorong_Depan.visible = true
		$Lorong_Belakang.visible = true
		
	set_status_exit(exit_depan, false)
	set_status_exit(exit_belakang, false)
	sinkronkan_lorong(-1)

func aktifkan_pintu_keluar() -> void:
	lorong_depan.set_lorong_aktif(not arah_maju)
	lorong_belakang.set_lorong_aktif(arah_maju)
	set_status_exit(exit_depan, arah_maju)
	set_status_exit(exit_belakang, not arah_maju)

func _on_trigger_keluar_body_entered(body: Node3D) -> void:
	if sudah_keluar or body != player or lantai_sekarang < 8:
		return
	var target_exit := exit_depan if arah_maju else exit_belakang
	if target_exit.visible and player.global_position.distance_to(target_exit.global_position) < 3.0:
		sudah_keluar = true
		player.set_terkunci(true)
		layar_putih.visible = true

func paksa_anomali(index: int) -> void:
	if lantai_sekarang >= 8 or sudah_keluar:
		print("[DEMO] Lantai 8 sudah terbuka, tekan R untuk reset")
		return
	ada_anomali = true
	sinkronkan_lorong(index)
	print("[DEMO] Dipaksa Anomali #", index + 1)

func _on_trigger_maju_body_entered(body: Node3D) -> void:
	if body == player:
		_proses_teleportasi(true)

func _on_trigger_mundur_body_entered(body: Node3D) -> void:
	if body == player:
		_proses_teleportasi(false)

func _proses_teleportasi(menuju_maju: bool) -> void:
	if sudah_keluar:
		return

	# Di Lantai 8, jangan teleportasi jika pemain berjalan menuju pintu keluar yang sedang aktif
	if lantai_sekarang >= 8 and menuju_maju == arah_maju:
		return

	var waktu_sekarang := Time.get_ticks_msec()
	if waktu_sekarang - _terakhir_teleport_msec < TELEPORT_COOLDOWN_MSEC:
		return
	_terakhir_teleport_msec = waktu_sekarang

	if menuju_maju:
		player.global_position -= OFFSET_LORONG
	else:
		player.global_position += OFFSET_LORONG

	var pemain_lanjut := (arah_maju == menuju_maju)
	arah_maju = menuju_maju

	if lantai_sekarang >= 8:
		aktifkan_pintu_keluar()
		return

	evaluasi_pilihan(pemain_lanjut)

func evaluasi_pilihan(pemain_lanjut: bool) -> void:
	if lantai_sekarang >= 8:
		return

	var pilihan_benar := (pemain_lanjut and not ada_anomali) or (not pemain_lanjut and ada_anomali)
	
	if pilihan_benar:
		lantai_sekarang += 1
	else:
		lantai_sekarang = 0
		
	acak_lorong_berikutnya()

func acak_lorong_berikutnya() -> void:
	if lantai_sekarang == 0:
		ada_anomali = false
		sinkronkan_lorong(-1)
		return

	if lantai_sekarang >= 8:
		ada_anomali = false
		sinkronkan_lorong(-1)
		aktifkan_pintu_keluar()
		print("Lantai 8 -> PINTU KELUAR TERBUKA!")
		return

	if randf() < 0.6:
		ada_anomali = true
		var index_acak := randi() % TOTAL_ANOMALI
		sinkronkan_lorong(index_acak)
		print("Lantai ", lantai_sekarang, " -> ANOMALI #", index_acak + 1)
	else:
		ada_anomali = false
		sinkronkan_lorong(-1)
		print("Lantai ", lantai_sekarang, " -> NORMAL")

func sinkronkan_lorong(index_anomali: int) -> void:
	for lorong in semua_lorong:
		lorong.set_status_lorong(index_anomali, lantai_sekarang, lorong == lorong_tengah)
