extends RefCounted

## Derived on opening the diary so old saves and new journeys need no separate log.
static func entries() -> Array:
	var chapter := maxi(GameState.get_current_story_act(), int(GameState.get_flag("story_act", 1)))
	var records := [["summary", "Field season %d" % chapter, "Regional Paleodex   %d / %d\nEmblems   %d / 8\n\nUse the Quest journal to pin the next stop on your route." % [
		GameState.get_regional_paleodex_caught_count(), GameState.get_regional_paleodex_total_count(), GameState.get_cleared_trials_count()]]]
	var earned := StoryFlags.get_trial_flags()
	for i in GameState.APEX_TRIALS.size():
		var gym: Dictionary = GameState.APEX_TRIALS[i]
		if GameState.get_flag(earned[i], false) or GameState.is_trial_cleared(gym.trial_id):
			var move := str(gym.reward_item_id).trim_prefix("tm_")
			records.append([gym.trial_id, gym.emblem_name, "%s • %s\n%s\n\n%s • Teach from Lv.%d." % [
				gym.location, gym.warden_name, gym.specialty, move.capitalize(), GameState.move_training_level(move)]])
	if GameState.get_flag("milestone_relic_kit_6", false):
		records.append(["milestone_relic_kit_6", "Six contracts", "Guild parcel received. Save the honey bait for trees with amber dripping down the bark."])
	if GameState.get_flag("milestone_mystery_egg_10", false):
		records.append(["milestone_mystery_egg_10", "The tenth job", "An egg for ten contracts. Even through the wrapping I could hear something tapping back."])
	if GameState.get_flag("postgame_ginkgo_radio_received", false):
		records.append(["postgame_ginkgo_radio_received", "Long wave", "The professor sent a radio. For a second I heard my own footsteps coming through it."])
	if GameState.get_flag("sun_plume_crest_unlocked", false):
		records.append(["sun_plume_crest_unlocked", "Sun Plume Crest", "Hold the crest against the sun and a feather appears inside the stone."])
	if GameState.get_flag("sun_plume_covenant_complete", false):
		records.append(["sun_plume_covenant_complete", "A promise kept", "We kept the Sun Plume Covenant. No one gets to lock that sky away again."])
	if GameState.get_flag("syndicate_act1_sparkcrag_cleared", false):
		records.append(["syndicate_act1_sparkcrag_cleared", "Galvona", "The Society left in a hurry. Someone had unplugged every clock in the room."])
	if GameState.get_flag("syndicate_act2_geyserwind_cleared", false):
		records.append(["syndicate_act2_geyserwind_cleared", "Geyserwind", "The pumps went quiet. You could hear the valley breathing again."])
	if GameState.get_flag("syndicate_act3_descent_cleared", false):
		records.append(["syndicate_act3_descent_cleared", "The descent", "Deep below the city our lights picked out roots growing straight through the cables."])
	if GameState.get_flag("director_kael_defeated", false):
		records.append(["director_kael_defeated", "The director", "His hands shook when he put the last Pokeball away. So did mine."])
	if GameState.get_flag("rimwatch_summit_cleared", false):
		records.append(["rimwatch_summit_cleared", "Rimwatch", "At the summit you can see where the old crater ends and the city starts."])
	if GameState.get_flag("anomaly_crystal_shrine_unlocked", false):
		records.append(["anomaly_crystal_shrine_unlocked", "A second shadow", "The crystal path is open. Count the shadows when a partner passes the light."])
	if GameState.get_flag("anomaly_unique_morph_claimed", false):
		records.append(["anomaly_unique_morph_claimed", "Crystal morph", "The field notes call it a unique morph. My sketch shows the same grin as before."])
	if GameState.get_flag("map_discovered_epoch_citadel_hub", false):
		records.append(["map_discovered_epoch_citadel_hub", "Epoch Citadel", "First sight of the Citadel. The towers were in the clouds long before I saw the gates."])
	if GameState.get_flag("act1_bedroom_tv_seen", false):
		records.append(["act1_bedroom_tv_seen", "Channel three", "I left the television on at home. I wonder if anyone down there has seen me on it yet."])
	if GameState.get_flag("act1_vex_outside_seen", false):
		records.append(["act1_vex_outside_seen", "First impressions", "My rival was waiting outside. Claimed it was a coincidence. Had already picked a spot for a battle."])
	if GameState.get_flag("act3_chimera_defeated", false):
		records.append(["act3_chimera_defeated", "After the chimera", "We had to sit for a while after that one. I counted six heartbeats in my pack."])
	if GameState.get_flag("act1_ignisaur_roar_seen", false):
		records.append(["act1_ignisaur_roar_seen", "The first roar", "I felt Ignisaur through the soles of my shoes before I heard it."])
	if GameState.get_flag("has_grand_accord_crown", false):
		records.append(["has_grand_accord_crown", "Grand Accord", "The crown belongs with the other stories in the museum. Check the trophy wing."])
	if GameState.get_flag("orin_grand_accord_unlocked", false):
		records.append(["orin_grand_accord_unlocked", "An archivist’s offer", "Visit the archivist in the Kindle Museum to ask about the Grand Accord."])
	if GameState.get_flag("has_tricore_splicer", false):
		records.append(["has_tricore_splicer", "Three strands", "Visit Guardian trails in the Field Kit for Tri-Core training and signature moves."])
	if GameState.get_flag("red_gyarados_resolved", false):
		records.append(["red_gyarados_resolved", "The red wake", "Even after the lagoon settled, the fishers were arguing over the length of that tail."])
	if GameState.get_flag("has_red_scale", false):
		records.append(["has_red_scale", "Red scale", "The scale from the lagoon is translucent. Every scratch shows up in the sun."])
	if GameState.get_flag("alder_cottage_defeated", false):
		records.append(["alder_cottage_defeated", "Alder’s cottage", "Alder put the kettle on before we battled. It boiled over three times."])
	if GameState.get_flag("volo_sanctum_defeated", false):
		records.append(["volo_sanctum_defeated", "Volo’s challenge", "I copied the pattern of the plates after our battle, just in case."])
	if GameState.get_flag("shiny_haxorus_resolved", false):
		records.append(["shiny_haxorus_resolved", "Black tusks", "The Preserve guardian left a clean cut in the rock beside the trail."])
	if GameState.get_flag("ruin_volcarona_caught", false):
		records.append(["ruin_volcarona_caught", "Pocket sun", "Volcarona came out of the ruins with us. I can read my map at night now."])
	if GameState.get_flag("ruin_volcarona_fled_or_ko", false):
		records.append(["ruin_volcarona_fled_or_ko", "Sun in the ruins", "Volcarona slipped away. Check Legendary habitats for another lead."])
	if GameState.get_flag("sleeping_snorlax_resolved", false):
		records.append(["sleeping_snorlax_resolved", "An open road", "We finally got past Snorlax. Someone had been using its belly as a picnic table."])
	if GameState.get_flag("spiritomb_cairn_resolved", false):
		records.append(["spiritomb_cairn_resolved", "The cairn", "The last voice in the stone sounded very much like mine."])
	if GameState.get_flag("primordial_shelf_unlocked", false):
		records.append(["primordial_shelf_unlocked", "Below the shelf", "The shelf is open. The deeper you go, the older the shells get."])
	if GameState.get_flag("deep_dive_module_unlocked", false):
		records.append(["deep_dive_module_unlocked", "Deep water", "Module online. Dive at Port Nautilus with a Water partner after the fourth gym."])
	if GameState.get_flag("act2_jurassic_complete", false):
		records.append(["act2_jurassic_complete", "End of the Jurassic", "The Jurassic survey is complete. Keep an eye on the storm over the ridge."])
	if GameState.get_flag("act3_circuit_council_cleared", false):
		records.append(["act3_circuit_council_cleared", "The council", "The council chamber emptied at last. The microphones were still on."])
	if GameState.get_flag("synapse_act1_briefed", false):
		records.append(["synapse_act1_briefed", "Operation Synapse", "The briefing warned us about a common pulse. Listen for insects falling silent all at once."])
	if GameState.get_flag("megalo_tower_necrozma_cleared", false):
		records.append(["megalo_tower_necrozma_cleared", "Returned light", "For the first time since we climbed the tower I can see the stars through the glass."])
	if GameState.get_flag("chonk_2_0_caught", false):
		records.append(["chonk_2_0_caught", "Weight limit", "A shiny Chonk came with us. The bridge rose a good inch when we got off."])
	for id in GameState.KEY_ITEMS_CATALOG:
		var item: Dictionary = GameState.KEY_ITEMS_CATALOG[id]
		if GameState.get_flag(str(item.get("flag", "")), false) or int(GameState.bag.get(id, 0)) > 0:
			records.append([id, item.display_name, item.desc])
	return records
