class_name DialogueUI
extends Object

## Static carved-bronze multi-line dialogue runner facade backed by SyndicateStoryDirector
## (shared carved aged-bronze 9-slice UI, TEXTURE_FILTER_NEAREST, 0 StyleBoxFlat).


static func play_lines(lines: Array, line_hold_sec: float = 0.08, pin_last: bool = false) -> void:
	if lines.is_empty():
		return
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		var root: Window = (ml as SceneTree).root
		if root != null:
			var director: Variant = root.get_node_or_null("SyndicateStoryDirector")
			if director != null and (director as Object).has_method("_play_dialogue_lines"):
				await director._play_dialogue_lines(lines, line_hold_sec, pin_last)
				return
			# Fallback wait frame so callers awaiting play_lines always yield cleanly
			await (ml as SceneTree).process_frame
