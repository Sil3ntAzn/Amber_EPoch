extends Node

## Visual Verification Capture for DialogueBox Classic Instant-Reveal, 2.5x Fast-Forward & Instant Text Option
## Saves crisp 2310x720 side-by-side capture to:
##   D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/83g_dialogue_instant_advance.png
##   Left:  Basalt Haven + SettingsUI GAMEPLAY tab showing Dialogue Speed = INSTANT (Slow / Normal / Fast / Instant)
##   Right: Basalt Haven + AmberDialogueBox after Instant-Reveal showing full line, glowing amber [E] ▾ caret & carved-bronze choice modal!

const OUT_PATH: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/83g_dialogue_instant_advance.png"


func _ready() -> void:
	call_deferred("_run")


func _wait_frames(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _grab() -> Image:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	if img.get_width() != 1152 or img.get_height() != 720:
		img.resize(1152, 720, Image.INTERPOLATE_NEAREST)
	return img


func _stitch(a: Image, b: Image) -> Image:
	var dw := 6
	var out := Image.create(a.get_width() + dw + b.get_width(), maxi(a.get_height(), b.get_height()), false, Image.FORMAT_RGBA8)
	out.fill(Color("#111216"))
	out.blit_rect(a, Rect2i(0, 0, a.get_width(), a.get_height()), Vector2i(0, 0))
	for y in range(out.get_height()):
		out.set_pixel(a.get_width() + 0, y, Color("#1A120A"))
		out.set_pixel(a.get_width() + 1, y, Color("#8C6239"))
		out.set_pixel(a.get_width() + 2, y, Color("#F4A236"))
		out.set_pixel(a.get_width() + 3, y, Color("#F4A236"))
		out.set_pixel(a.get_width() + 4, y, Color("#8C6239"))
		out.set_pixel(a.get_width() + 5, y, Color("#1A120A"))
	out.blit_rect(b, Rect2i(0, 0, b.get_width(), b.get_height()), Vector2i(a.get_width() + dw, 0))
	return out


func _run() -> void:
	var orig_speed := TrainerSettings.text_speed
	var ow_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var ow := ow_ps.instantiate()
	add_child(ow)
	await _wait_frames(6)

	# LEFT: SettingsUI GAMEPLAY tab showing Dialogue Speed = INSTANT (Slow / Normal / Fast / Instant)
	TrainerSettings.set_text_speed("instant", false)
	var settings_ps := load("res://ui/SettingsUI.tscn") as PackedScene
	var sui := settings_ps.instantiate() as OptionsMenu
	add_child(sui)
	sui.open_on_tab(OptionsMenu.Tab.GAMEPLAY)
	await _wait_frames(5)
	var img_left := await _grab()
	sui.queue_free()
	await _wait_frames(3)

	# RIGHT: DynamicLoreNPC carved-bronze dialogue box over Basalt Haven showing Instant-Reveal + pulsing amber [E] ▾
	var dlg_npc := DynamicLoreNPC.new()
	dlg_npc.npc_name = "Prof. Ginkgo"
	dlg_npc.archetype_id = "paleo_tech_guy"
	dlg_npc.dialogue_by_act = {
		1: ["Every fossil in the Kindle Isles hums with primordial resonance — press [E] while typing to snap-reveal, or hold [Shift] to skim at 2.5×!"],
	}
	ow.add_child(dlg_npc)
	dlg_npc.interact(null)
	await _wait_frames(5)
	var img_right := await _grab()
	dlg_npc._close_dialogue(false)
	dlg_npc.queue_free()
	ow.queue_free()

	TrainerSettings.set_text_speed(orig_speed, false)
	var stitched := _stitch(img_left, img_right)
	stitched.save_png(OUT_PATH)
	print("[CAPTURE 83G] Saved %s (%dx%d)" % [OUT_PATH, stitched.get_width(), stitched.get_height()])
	get_tree().quit(0)
