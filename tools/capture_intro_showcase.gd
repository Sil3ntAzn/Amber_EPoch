extends Node

## GPU Visual Verification Capture: Atmospheric HD-2D Spotlight Professor Von Valencius Intro
## Saves: _visual_check/00c_intro_professor_showcase.png
## Shows Professor Von Valencius + ArchaeoPlume in the warm radial spotlight, rotating Amber-Helix
## Fossil Crest watermark, golden dust motes, cinematic letterbox bars, and hammered-gold filigree box.

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/00c_intro_professor_showcase.png"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	call_deferred("_run_capture")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run_capture() -> void:
	var win := get_window()
	if win != null:
		win.size = Vector2i(1280, 720)
	await _wait_frames(3)

	var ps := load("res://ui/professor_intro.tscn") as PackedScene
	var intro := ps.instantiate() as ProfessorIntro
	intro.auto_start = false
	intro.perform_scene_change = false
	intro.auto_save_on_complete = false
	add_child(intro)
	await _wait_frames(4)

	intro.set_showcase_preview_beat_3()
	await get_tree().create_timer(0.65).timeout
	await _wait_frames(6)

	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_PATH)
	print("[CAPTURE] Saved %s (%dx%d)" % [OUT_PATH, img.get_width(), img.get_height()])

	intro.queue_free()
	await _wait_frames(3)
	get_tree().quit(0)
