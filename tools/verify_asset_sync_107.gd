extends Node

var _passed: int = 0
var _failed: int = 0


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		printerr("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _make_tiny_pcm_wav_bytes() -> PackedByteArray:
	var rate: int = 22050
	var num_samples: int = 1102 # ~0.05s
	var data_size: int = num_samples * 2
	var buf := PackedByteArray()
	buf.resize(44 + data_size)
	# RIFF header
	var hdr := "RIFF".to_ascii_buffer()
	for i in range(4):
		buf[i] = hdr[i]
	buf.encode_u32(4, 36 + data_size)
	var wave_fmt := "WAVEfmt ".to_ascii_buffer()
	for i in range(8):
		buf[8 + i] = wave_fmt[i]
	buf.encode_u32(16, 16) # fmt chunk size
	buf.encode_u16(20, 1)  # PCM
	buf.encode_u16(22, 1)  # mono
	buf.encode_u32(24, rate)
	buf.encode_u32(28, rate * 2)
	buf.encode_u16(32, 2)
	buf.encode_u16(34, 16)
	var d_hdr := "data".to_ascii_buffer()
	for i in range(4):
		buf[36 + i] = d_hdr[i]
	buf.encode_u32(40, data_size)
	for s in range(num_samples):
		var val: int = 10000 if ((s % 20) < 10) else -10000
		buf.encode_s16(44 + s * 2, val)
	return buf


func _write_bytes(abs_path: String, bytes: PackedByteArray) -> void:
	var dir_p := abs_path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir_p):
		DirAccess.make_dir_recursive_absolute(dir_p)
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	if f != null:
		f.store_buffer(bytes)
		f.close()


func _remove_if_exists(abs_path: String) -> void:
	if FileAccess.file_exists(abs_path):
		DirAccess.remove_absolute(abs_path)


func _ready() -> void:
	await get_tree().process_frame
	print("=== VERIFY ASSET SYNC & EXTERNAL IMPORTER (107) ===")

	# 1. BootValidator 0 errors
	var bv := get_node_or_null("/root/BootValidator")
	_check(is_instance_valid(bv), "BootValidator autoload active")
	if is_instance_valid(bv):
		var bv_ok: bool = bv.run_all_checks()
		var bv_errs: Array = bv.errors if "errors" in bv else []
		_check(bv_ok and bv_errs.is_empty(), "BootValidator 0 errors", "errors=%d" % bv_errs.size())

	# 2. AssetSyncManager autoload & protected originals guard
	var sync_mgr := get_node_or_null("/root/AssetSyncManager")
	_check(is_instance_valid(sync_mgr), "AssetSyncManager autoload registered")
	if is_instance_valid(sync_mgr):
		var orig_protected: bool = (
			bool(sync_mgr.call("is_protected_original", "kindlony"))
			and bool(sync_mgr.call("is_protected_original", "finnyx"))
			and bool(sync_mgr.call("is_protected_original", "cycylo"))
			and bool(sync_mgr.call("is_protected_original", "pyrotitan"))
			and bool(sync_mgr.call("is_protected_original", "fossil_apex_triassic"))
			and bool(sync_mgr.call("is_protected_original", "accordia"))
			and not bool(sync_mgr.call("is_protected_original", "pikachu"))
		)
		_check(orig_protected, "Protected Amber Epoch originals guard intact")

		# 3. ensure_species_cry on existing packaged cry
		var pika_cry: AudioStream = await sync_mgr.call("ensure_species_cry", "pikachu", 25)
		_check(pika_cry != null, "ensure_species_cry('pikachu', 25) resolves stream", pika_cry.get_class() if pika_cry != null else "null")

		# 4. Runtime import_from_local_pif_folder() into user://custom_sfx & user://cached_audio
		var tmp_pif := ProjectSettings.globalize_path("user://_tmp_mock_pif_107")
		var wav_bytes := _make_tiny_pcm_wav_bytes()
		_write_bytes(tmp_pif.path_join("Audio/SE/Shiny.wav"), wav_bytes)
		_write_bytes(tmp_pif.path_join("Audio/SE/Battle recall.wav"), wav_bytes)
		_write_bytes(tmp_pif.path_join("Audio/SE/Cries/999999Cry.wav"), wav_bytes)
		_write_bytes(tmp_pif.path_join("Audio/SE/Cries/kindlony.wav"), wav_bytes)
		_write_bytes(tmp_pif.path_join("Audio/SE/Cries/pyrotitan.wav"), wav_bytes)
		_write_bytes(tmp_pif.path_join("Audio/BGM/Battle Legendary Test.wav"), wav_bytes)

		var summary: Dictionary = sync_mgr.call("import_from_local_pif_folder", tmp_pif)
		_check(bool(summary.get("ok", false)), "import_from_local_pif_folder ok=true")
		_check(bool(summary.get("shiny_chime_imported", false)), "PIF Shiny.wav mapped to user://custom_sfx/shiny_sparkle_chime.wav")
		_check(int(summary.get("sfx_copied", 0)) >= 2, "PIF core SFX copied", "sfx=%d" % int(summary.get("sfx_copied", 0)))
		_check(int(summary.get("cries_copied", 0)) == 1, "Non-protected cry copied", "cries=%d" % int(summary.get("cries_copied", 0)))
		_check(int(summary.get("skipped_protected", 0)) == 2, "Protected kindlony & pyrotitan cries skipped", "skipped=%d" % int(summary.get("skipped_protected", 0)))
		_check(int(summary.get("bgm_copied", 0)) == 1, "PIF battle BGM copied", "bgm=%d" % int(summary.get("bgm_copied", 0)))

		# 5. MesozoicVFXManager.play_shiny_chime_sfx() seamlessly picks up user://custom_sfx override!
		var shiny_player := MesozoicVFXManager.play_shiny_chime_sfx(0.0, self)
		var tel: Dictionary = MesozoicVFXManager.last_shiny_chime_telemetry
		_check(shiny_player != null and str(tel.get("source", "")) == "external_override", "MesozoicVFXManager plays user://custom_sfx override", str(tel))

		# 6. AudioManager resolves runtime-cached cry & BGM with correct loop flags
		var cached_cry: AudioStream = sync_mgr.call("get_cached_cry_stream", "dex_999999")
		_check(cached_cry != null, "Runtime-cached cry loads via get_cached_cry_stream")
		var cached_bgm: AudioStream = sync_mgr.call("get_runtime_cached_bgm_stream", "battle_legendary_test")
		var bgm_loops := (cached_bgm is AudioStreamWAV and (cached_bgm as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD)
		_check(cached_bgm != null and bgm_loops, "Runtime-cached BGM loads with loop enabled")

		# 7. Cleanup temporary mock files and confirm packaged shiny chime restores cleanly
		_remove_if_exists(ProjectSettings.globalize_path("user://custom_sfx/shiny_sparkle_chime.wav"))
		_remove_if_exists(ProjectSettings.globalize_path("user://custom_sfx/pif_battle_recall.wav"))
		_remove_if_exists(ProjectSettings.globalize_path("user://cached_audio/cries/dex_999999.wav"))
		_remove_if_exists(ProjectSettings.globalize_path("user://cached_audio/bgm/pif_battle_legendary_test.wav"))
		_remove_if_exists(tmp_pif.path_join("Audio/SE/Shiny.wav"))
		_remove_if_exists(tmp_pif.path_join("Audio/SE/Battle recall.wav"))
		_remove_if_exists(tmp_pif.path_join("Audio/SE/Cries/999999Cry.wav"))
		_remove_if_exists(tmp_pif.path_join("Audio/SE/Cries/kindlony.wav"))
		_remove_if_exists(tmp_pif.path_join("Audio/SE/Cries/pyrotitan.wav"))
		_remove_if_exists(tmp_pif.path_join("Audio/BGM/Battle Legendary Test.wav"))
		sync_mgr.call("clear_runtime_caches")
		MesozoicVFXManager.reload_shiny_chime_sfx()
		MesozoicVFXManager.play_shiny_chime_sfx(0.0, self)
		var tel_after: Dictionary = MesozoicVFXManager.last_shiny_chime_telemetry
		_check(str(tel_after.get("source", "")) == "packaged_asset", "Packaged shiny_sparkle_chime restores cleanly after cleanup", str(tel_after))

	# 8. Settings UI instantiates cleanly with IMPORT PIF hook
	var settings_popup := TrainerSettingsPopup.new()
	add_child(settings_popup)
	await get_tree().process_frame
	_check(is_instance_valid(settings_popup) and settings_popup.has_method("_open_pif_import_dialog"), "TrainerSettingsPopup includes IMPORT PIF hook")
	settings_popup.queue_free()

	print("----------------------------------------------------------------------")
	print("VERIFY 107 COMPLETE — %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
