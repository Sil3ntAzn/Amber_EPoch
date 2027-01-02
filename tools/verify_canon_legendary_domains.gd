extends Node

const CanonDomainAssemblerScript := preload("res://scripts/world/canon_domain_assembler.gd")
const OfficialAudioLoaderScript := preload("res://scripts/audio/official_audio_loader.gd")
const DOMAIN_SCENE_PATH := "res://scenes/overworld/CanonLegendaryDomain.tscn"

var _passed: int = 0
var _failed: int = 0


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		push_error("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	await get_tree().process_frame
	print("=== AMBER EPOCH: CANON LEGENDARY DOMAIN SYSTEM VERIFICATION ===")

	# 1. Verify legendary_canon_domains.json uniqueness, audio schema & completeness
	var all_bp: Dictionary = CanonDomainAssemblerScript.load_all_domain_blueprints(true)
	var seen_names: Dictionary = {}
	var dupes: Array[String] = []
	var audio_schema_ok := true
	for sid in all_bp.keys():
		var bp_d := all_bp[sid] as Dictionary
		var dn := str(bp_d.get("domain_name", ""))
		if seen_names.has(dn):
			dupes.append(dn)
		seen_names[dn] = true
		var aud: Variant = bp_d.get("audio", null)
		if not (aud is Dictionary):
			audio_schema_ok = false
		else:
			var ad := aud as Dictionary
			for ak: String in ["cry_file", "domain_bgm", "battle_bgm", "encounter_sfx"]:
				if not ad.has(ak):
					audio_schema_ok = false
	_check(
		all_bp.size() >= 100 and dupes.is_empty() and audio_schema_ok,
		"legendary_canon_domains.json loaded %d unique canon blueprints with complete audio config (0 duplicate domain names)" % all_bp.size(),
		"dupes=%s audio_ok=%s" % [str(dupes), str(audio_schema_ok)]
	)

	# Verify all 16 Original/Fossil Legendaries are present
	var orig_ok := true
	for oid: String in [
		"ignition_fossil", "conduit_fossil", "extinction_fossil",
		"pyrotitan", "zephyrodon", "kretaclaw", "glaciopleur", "fulguiraptor",
		"mireloth", "sylvasaur", "bronzolith", "aetherwing", "ochregeist",
		"ambrix", "chicxulux", "accordia",
	]:
		if not all_bp.has(oid):
			orig_ok = false
	_check(orig_ok, "All 16 Amber Epoch Original & Fossil Legendaries have canon domain blueprints")

	for fossil in [["ignition_fossil", "Ignisaur Prime"], ["conduit_fossil", "Voltrax Prime"], ["extinction_fossil", "K-Pg Apex"]]:
		var site := CanonDomainAssemblerScript.get_blueprint(fossil[0])
		_check(site.get("display_name") == fossil[1], "Domain identifies " + fossil[1])

	# 2. Boot & test Giratina, Rayquaza, Arceus, and Mewtwo in CanonLegendaryDomain.tscn!
	var domain_ps := load(DOMAIN_SCENE_PATH) as PackedScene
	_check(domain_ps != null, "CanonLegendaryDomain.tscn loads cleanly")
	if domain_ps == null:
		get_tree().quit(1)
		return

	var showcase_specs: Array[Dictionary] = [
		{ "id": "giratina", "name": "Distortion World", "layout": "floating_islands", "vfx": "void_swoop", "level": 75, "shiny": false, "out": "res://_visual_check/canon_domain_giratina.png" },
		{ "id": "rayquaza", "name": "Sky Pillar Summit", "layout": "ruined_pillars", "vfx": "emerald_dive", "level": 78, "shiny": false, "out": "res://_visual_check/canon_domain_rayquaza.png" },
		{ "id": "arceus", "name": "Hall of Origin", "layout": "glass_staircase", "vfx": "plate_pillar", "level": 80, "shiny": true, "out": "res://_visual_check/canon_domain_arceus.png" },
		{ "id": "mewtwo", "name": "Cerulean Cave", "layout": "cavern_pier", "vfx": "psychic_levitate", "level": 75, "shiny": false, "out": "res://_visual_check/canon_domain_mewtwo.png" },
		{ "id": "groudon", "name": "Cave of Origin — Magma Core", "layout": "narrow_bridge", "vfx": "magma_breach", "level": 76, "shiny": false, "out": "res://_visual_check/canon_domain_groudon.png" },
	]

	var seen_layouts: Dictionary = {}
	var seen_palettes: Dictionary = {}
	var seen_vfx: Dictionary = {}

	for spec in showcase_specs:
		var sid := str(spec["id"])
		var expected_lvl := int(spec["level"])
		GameState.reset_for_new_game(false)
		GameState.party = [GameState.create_creature("kindlony", 70)]
		GameState.pending_legendary_level = expected_lvl
		await GameState.enter_canon_legendary_domain(
			sid,
			"res://scenes/overworld/sparkcrag_city.tscn",
			Vector2(180.0, 210.0),
			Vector2.DOWN,
			false
		)

		var dom := domain_ps.instantiate() as CanonDomainAssemblerScript
		dom.launch_battle_on_complete = false
		add_child(dom)
		for _f in range(5):
			await get_tree().process_frame

		var pre_fov := dom.camera.fov if is_instance_valid(dom.camera) else 40.0
		var anchor_trigger_ok := (
			is_instance_valid(dom.boss_anchor)
			and is_instance_valid(dom.entrance_trigger)
			and dom.entrance_trigger.body_entered.is_connected(dom._on_player_reached_summit)
		)
		var pre_mat_tiles := dom.get_materialized_tile_count()
		var hud_visible_during_entrance := [true]
		var out_path := str(spec["out"])

		var bctx := await dom.trigger_canon_grand_entrance({
			"fast_mode": true,
			"skip_battle_launch": true,
			"force_shiny": bool(spec["shiny"]),
			"on_climax_capture": func() -> void:
				hud_visible_during_entrance[0] = is_instance_valid(dom._hud_layer) and dom._hud_layer.visible
				if DisplayServer.get_name() != "headless":
					await RenderingServer.frame_post_draw
					var img := get_viewport().get_texture().get_image()
					if img != null:
						img.save_png(out_path)
						print("[CAPTURE] Saved %s (%dx%d)" % [out_path, img.get_width(), img.get_height()])
		})

		var post_fov := dom.camera.fov if is_instance_valid(dom.camera) else 40.0
		var fov_zoomed_ok := post_fov < pre_fov - 4.0 and post_fov >= 28.0
		var post_mat_tiles := dom.get_materialized_tile_count()
		var b_spr := dom.boss_sprite
		var sh := b_spr.get_node_or_null("ContactShadow") as Sprite3D if is_instance_valid(b_spr) else null
		var grounded_ok := (
			is_instance_valid(b_spr)
			and b_spr.texture != null
			and b_spr.billboard == BaseMaterial3D.BILLBOARD_FIXED_Y
			and absf(b_spr.modulate.a - 1.0) < 0.01
			and b_spr.scale.is_equal_approx(Vector3.ONE)
			and sh != null
			and sh.axis == Vector3.AXIS_Y
			and absf(sh.position.y - 0.02) < 0.01
		)
		var ret_ok := str(GameState.return_overworld_state.get("scene_path", "")) == "res://scenes/overworld/sparkcrag_city.tscn"
		var aud_cfg: Dictionary = bctx.get("audio", {}) as Dictionary
		var payload_ok := (
			str(bctx.get("species_id", "")) == sid
			and int(bctx.get("level", 0)) == expected_lvl
			and bool(bctx.get("is_static", false))
			and str(bctx.get("source", "")) == "canon_legendary_domain"
			and not str(bctx.get("habitat", "")).is_empty()
			and not str(bctx.get("domain_bgm", "")).is_empty()
			and not str(bctx.get("battle_bgm", "")).is_empty()
			and not str(bctx.get("encounter_sfx", "")).is_empty()
			and str(aud_cfg.get("encounter_sfx", "")) == ("vfx_" + str(spec["vfx"]))
			and bool(bctx.get("is_shiny", false)) == bool(spec["shiny"])
		)
		var tiles_ok := true
		if str(spec["layout"]) in ["floating_islands", "glass_staircase"]:
			tiles_ok = post_mat_tiles > pre_mat_tiles

		# Confirm zero blocky BoxMesh placeholders remain inside the domain geometry or props!
		var box_mesh_count := _count_box_meshes(dom)
		var zero_boxes_ok := (box_mesh_count == 0)

		# Confirm deterministic official cry_<dex_id>.ogg triggered via AudioManager.play_cry(dex_id)
		var cry_hook_ok := (dom.last_played_cry_dex_id > 0 and dom.last_played_cry_source == ("cry_%d.ogg" % dom.last_played_cry_dex_id))

		_check(
			dom.domain_name == str(spec["name"])
			and dom.floor_layout == str(spec["layout"])
			and dom.entrance_vfx_id == str(spec["vfx"])
			and dom.get_spawned_prop_count() >= 3
			and anchor_trigger_ok
			and fov_zoomed_ok
			and not bool(hud_visible_during_entrance[0])
			and grounded_ok
			and tiles_ok
			and ret_ok
			and payload_ok
			and zero_boxes_ok
			and cry_hook_ok,
			"%s (%s) HD-2D non-blocky (boxes=%d), props=%d, cry=%s, Lv.%d, FOV %.0f->%.0f, grounded shadow & payload" % [
				sid.capitalize(), dom.domain_name, box_mesh_count, dom.get_spawned_prop_count(), dom.last_played_cry_source, expected_lvl, pre_fov, post_fov
			],
			"anchor=%s fov=%.1f->%.1f grounded=%s tiles=%d->%d ret=%s payload=%s boxes=%d cry=%s(%d)" % [str(anchor_trigger_ok), pre_fov, post_fov, str(grounded_ok), pre_mat_tiles, post_mat_tiles, str(ret_ok), str(payload_ok), box_mesh_count, dom.last_played_cry_source, dom.last_played_cry_dex_id]
		)

		seen_layouts[dom.floor_layout] = true
		seen_palettes[str(dom.palette)] = true
		seen_vfx[dom.entrance_vfx_id] = true

		dom.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame

	_check(
		seen_layouts.size() == 5 and seen_palettes.size() == 5 and seen_vfx.size() == 5,
		"All 5 showcase legendaries loaded 5 distinct layouts, 5 distinct palettes & 5 distinct entrance VFX (all 4 arrival trajectories)"
	)

	# 3. Verify OfficialAudioLoader bundled loading & user://custom_audio runtime drop-in override
	var bundled_stream: AudioStream = OfficialAudioLoaderScript.load_stream("legendaries", "bgm_shrine_volcanic")
	var sample_wav_bytes: PackedByteArray = FileAccess.get_file_as_bytes("res://assets/audio/sfx/shiny_chime.wav")
	var tmp_dir := "user://custom_audio/bgm"
	var tmp_name := "_verify_official_loader_override"
	var tmp_path := "%s/%s.wav" % [tmp_dir, tmp_name]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(tmp_dir))
	var wf := FileAccess.open(tmp_path, FileAccess.WRITE)
	if wf != null:
		wf.store_buffer(sample_wav_bytes)
		wf.close()
	OfficialAudioLoaderScript.clear_cache()
	var override_path: String = OfficialAudioLoaderScript.resolve_stream_path("bgm", tmp_name)
	var override_stream: AudioStream = OfficialAudioLoaderScript.load_stream("bgm", tmp_name)
	var bgm_loop_ok: bool = (override_stream is AudioStreamWAV and (override_stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD)
	var am_sees_override: bool = AudioManager != null and AudioManager._has_registered_bgm_cue(tmp_name)
	var stream_play_ok := false
	var sfx_stream_ok := false
	var cry_stream: AudioStream = OfficialAudioLoaderScript.load_stream("cries", "giratina")
	var cry_noloop_ok: bool = (cry_stream is AudioStreamOggVorbis and not (cry_stream as AudioStreamOggVorbis).loop) or (cry_stream is AudioStreamWAV and (cry_stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_DISABLED)
	var async_cry_hit := [false]
	OfficialAudioLoaderScript.fetch_cry_async(self, "giratina", func(s: AudioStream) -> void:
		async_cry_hit[0] = (s != null)
	)
	if override_stream != null and AudioManager != null:
		AudioManager.play_bgm(override_stream, true)
		var deck: AudioStreamPlayer = AudioManager.get_active_bgm_deck()
		stream_play_ok = deck != null and deck.stream == override_stream
		var sfx_p: AudioStreamPlayer = AudioManager.play_sfx(override_stream)
		sfx_stream_ok = sfx_p != null and sfx_p.stream == override_stream
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
	OfficialAudioLoaderScript.clear_cache()
	_check(
		bundled_stream != null and cry_stream != null and bgm_loop_ok and cry_noloop_ok and bool(async_cry_hit[0]) and override_path == tmp_path and override_stream != null and am_sees_override and stream_play_ok and sfx_stream_ok,
		"OfficialAudioLoader (bgm auto-loop / cries no-loop / fetch_cry_async / user://custom_audio) + AudioManager",
		"bundled=%s bgm_loop=%s cry_noloop=%s async_cry=%s am_hook=%s bgm_play=%s sfx_play=%s" % [str(bundled_stream != null), str(bgm_loop_ok), str(cry_noloop_ok), str(async_cry_hit[0]), str(am_sees_override), str(stream_play_ok), str(sfx_stream_ok)]
	)

	# 4. Verify deterministic cry_<dex_id>.ogg (loop=false) for #150, #384, #487, #493 + user://custom_sfx/ override priority
	var det_cries_ok := true
	for dex_id: int in [150, 384, 487, 493]:
		var cp := "res://assets/audio/cries/cry_%d.ogg" % dex_id
		if not ResourceLoader.exists(cp):
			det_cries_ok = false
			break
		var st := ResourceLoader.load(cp) as AudioStream
		if st == null or (st is AudioStreamOggVorbis and (st as AudioStreamOggVorbis).loop):
			det_cries_ok = false
			break
		AudioManager.play_cry(dex_id)
		if not bool(AudioManager.last_cry_info.get("external", false)):
			det_cries_ok = false
			break
	# Verify user://custom_sfx/ override priority for cry_384
	var custom_sfx_dir := "user://custom_sfx"
	var custom_cry_path := "%s/cry_384.wav" % custom_sfx_dir
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(custom_sfx_dir))
	var cf := FileAccess.open(custom_cry_path, FileAccess.WRITE)
	if cf != null:
		cf.store_buffer(sample_wav_bytes)
		cf.close()
	var override_cry_p := AudioManager.play_cry(384)
	var custom_sfx_priority_ok := (override_cry_p != null and override_cry_p.stream is AudioStreamWAV)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(custom_cry_path))
	_check(
		det_cries_ok and custom_sfx_priority_ok,
		"Deterministic cry_<dex_id>.ogg (#150/#384/#487/#493, loop=false) + user://custom_sfx/ override priority",
		"det_cries=%s custom_sfx_override=%s" % [str(det_cries_ok), str(custom_sfx_priority_ok)]
	)

	print("CANON DOMAINS SUMMARY: %d passed | %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _count_box_meshes(root: Node) -> int:
	var c := 0
	if root is MeshInstance3D and (root as MeshInstance3D).mesh is BoxMesh:
		c += 1
	for ch in root.get_children():
		c += _count_box_meshes(ch)
	return c
