extends Node

# Capture actual playback at --fixed-fps 60, including the automatic handoff.
const INTRO = preload("res://ui/cinematic_intro.tscn")
const FRAMES = [50, 118, 196, 270, 334, 395, 444, 494, 544, 582, 634, 687, 736, 775, 806, 832]

func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var dir := "res://.godot/" + (args[0].validate_filename() if args.size() else "timeline")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var intro := INTRO.instantiate() as CinematicIntro
	intro.perform_scene_change = false
	var beats := []
	var ends := []
	intro.beat_started.connect(func(i): beats.append(i))
	intro.intro_finished.connect(func(path): ends.append(path))
	add_child(intro)
	var errors := 0
	for i in 1030:
		await RenderingServer.frame_post_draw
		if i in FRAMES:
			var frame := get_viewport().get_texture().get_image()
			if frame.save_png(dir+"/%03d.png" % i) != OK:
				errors += 1
			print("SHOT ", i, " ", intro.get_current_beat(), " ", intro._caption_label.text)
		if ends.size() > 0:
			print("HANDOFF ",i)
			break
	if beats != [1,2,3] or ends != ["res://ui/title_screen.tscn"]:
		errors += 1
	for beat in [1,2,3]:
		intro.start_cinematic()
		intro.set_showcase_frame(beat)
		ends.clear()
		intro.skip_intro()
		intro.skip_intro()
		for _i in 26:
			await get_tree().process_frame
		if ends != ["res://ui/title_screen.tscn"] or intro.has_active_tweens():
			errors += 1
	intro.queue_free()
	AudioManager.stop_all_audio(true)
	for _i in 45:
		await get_tree().process_frame
	print("INTRO TIMELINE ",errors," errors")
	get_tree().quit(1 if errors else 0)
