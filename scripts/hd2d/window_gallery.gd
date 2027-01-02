extends RefCounted

## Signed projection, front return, bevel, roof, object, note and display title.
## Pixel coordinates are shared by the room walls, the walkable floor and the set.
const LOTS := {
	"bellwick_shop": [-62, 54, 18, "kiln", "mart_field_gear_rack", "The sinkers bear teeth marks. Our best customer pays in fish.", "Bitten Sinkers"],
	"bellwick_archive": [88, 70, 30, "beacon", "lab_fossil_vitrine", "A cast of paired tracks runs west from Rib Pier. The label reads “Dome Fossil, low tide.”", "Rib Pier Tracks"],
	"bellwick_loft": [-76, 66, 31, "sail", "study_desk_oak", "Mend the top row in yellow so hatchlings can find the gap. Leave the bottom row open.", "Net Mender's Note"],
	"amberlink_skyrail_tower_nw": [96, 74, 12, "relay", "lab_revival_console", "The first train waited nine minutes for a nesting pair to cross the rail. We still allow nine minutes.", "Nine Minute Rule"],
	"amberlink_amber_tower_ne": [-80, 68, 16, "crown", "lab_cryo_cyan", "One grain of amber powered this whole floor for a week. Then someone plugged in the kettle.", "Amber Power Log"],
	"amberlink_radio_tower": [68, 48, 28, "relay", "tv_console_retro", "Dead air at 4 a.m. every day. Only the little receiver in the window picks up the song.", "Dawn Receiver"],
	"ashcradle_ember_smith": [-68, 58, 10, "kiln", "gym3_forge_valve", "I made the first handle from a shed horn. My granddaughter made the one that doesn't burn you.", "Smith's Handle"],
	"ashcradle_cottage_west": [72, 56, 14, "beacon", "gym3_magma_crucible", "A bent survey pin from the vent east of the springs. A young Tyrunt tried it for lunch.", "Bent Survey Pin"],
	"ashcradle_cottage_east": [-60, 50, 16, "relay", "retro_fridge_cream", "The town's first cold cupboard still runs on steam from the laundry next door.", "Cold Cupboard"],
	"ashcradle_herb_apothecary": [78, 65, 24, "garden", "herb_wall_shelf", "If the leaves taste of pennies, pick farther uphill. The old forge drains here.", "Gatherer's Warning"],
	"basalt_cottage_nw": [-70, 64, 22, "garden", "potted_cycad_fern", "One fern survived the lava. All the ferns on this street are cuttings from that one.", "Lava Fern"],
	"basalt_cottage_ne": [58, 52, 8, "kiln", "stone_fireplace_hearth", "Three small prints cross the hearthstones. Someone got here before the clay dried.", "Hearth Tracks"],
	"basalt_cottage_cove": [80, 58, 36, "sail", "lab_cryo_ammonite", "Hold this shell to your ear. That clicking is the buoy chain half a mile out.", "Clicking Shell"],
	"basalt_cottage_east": [-84, 72, 28, "beacon", "study_desk_oak", "The old survey marks a stream through our kitchen. Water still sings under the boards.", "Kitchen Survey"],
	"basalt_cottage_green": [68, 50, 12, "garden", "cafe_table_round", "Every Sunday a little grass type orders the usual. A saucer of sun, no milk.", "Sunday Order"],
	"basalt_rival_house": [-78, 54, 20, "crown", "dojo_training_dummy", "The tally starts with nineteen losses. Someone kept carving until the wins caught up.", "Practice Tally"],
	"bogstilt_herbalist_hut": [64, 58, 16, "garden", "potted_bonsai_amber", "A hook turned up in the black shale near the western angler. It had a joint. A Claw Fossil!", "Black Shale Hook"],
	"bogstilt_stilt_west": [-76, 64, 8, "sail", "gym4_bayou_lantern", "Green means it's safe to pole home. Two greens means you're looking at a reflection.", "Poleboat Signals"],
	"bogstilt_stilt_center": [88, 61, 41, "sail", "mart_field_gear_rack", "Little boots hang from the flood line. Their owner grew up to put this house on taller legs.", "Flood Line Boots"],
	"bogstilt_stilt_east": [-82, 51, 32, "garden", "gym4_alchemy_cauldron", "We've been simmering this stock for twenty years. Mind the ladle. It bites.", "Twenty Year Broth"],
	"cycad_treehouse_west": [-72, 59, 30, "garden", "potted_monstera_celadon", "Tie the rope loosely every spring. A growing tree once took the whole pantry upstairs.", "Spring Knots"],
	"cycad_treehouse_center": [86, 74, 20, "beacon", "gym7_solar_mirror", "On clear days we send flashes to the lookout. One short, one long means supper.", "Lookout Signals"],
	"cycad_treehouse_east": [-64, 48, 20, "garden", "bedroom_plushies_shelf", "No one will admit to sewing the little wings onto every last toy.", "Sewn Wings"],
	"drakeperch_citadel_c": [94, 68, 26, "crown", "gym8_dragon_crest", "Resin caught a wing on the bluff west of the sky gate. Look there for Old Amber.", "Wing in Resin"],
	"drakeperch_citadel_e": [-88, 70, 36, "crown", "dojo_weapon_rack", "The smallest shield here was carried by a courier who crossed the peak in a whiteout.", "Courier's Shield"],
	"fernhollow_player_house": [62, 62, 24, "garden", "bedroom_plushies_shelf", "The stitched seam down its back hides a spare key. You remember putting it there.", "Hidden Seam"],
	"fernhollow_rival_house": [-68, 54, 28, "kiln", "dojo_sandbag_stand", "The bag is a school satchel full of gravel. Inside the flap someone wrote “Again.”", "Gravel Satchel"],
	"fernhollow_campfire_overlook": [78, 53, 16, "beacon", "stone_fireplace_hearth", "We found a little shield pressed under a fern west of the gym. The lab calls it an Armor Fossil.", "Fern Imprint"],
	"frosthearth_council_outpost": [80, 68, 8, "crown", "lab_fossil_vitrine", "The glacier brought us a thin blue sail. Search the moraine for a Sail Fossil.", "Blue Sail Cast"],
	"frosthearth_longhouse_w": [-74, 60, 10, "kiln", "retro_fridge_cream", "A cupboard full of snow. A note requests that visitors stop asking where the plug goes.", "Snow Cupboard"],
	"frosthearth_longhouse_c": [-94, 70, 18, "beacon", "gym6_aurora_prism", "Turn it a little. The light on the wall is the color the sky turned the night you arrived.", "Arrival Prism"],
	"frosthearth_longhouse_e": [68, 60, 26, "kiln", "nightstand_lamp", "Every winter we leave this light on until the last sled comes home.", "Winter Vigil"],
	"frosthearth_alpine_teahouse": [-88, 52, 38, "garden", "cafe_table_round", "Two cups, one saucer. The cup with the chip is for the guide. The saucer is for the guide's nose.", "Chipped Teacup"],
	"splice_ribbon_syndicate": [94, 65, 16, "relay", "lab_server_mainframe", "The ribbon machine still remembers our first winner. It prints her name on the back of every spool.", "First Ribbon"],
	"splice_battle_cafe": [-76, 55, 14, "crown", "game_corner_card_table", "Kitchen rules. Winner does the dishes. Loser tells the story.", "Kitchen Rules"],
	"worldhearth_accord_sanctum": [100, 74, 34, "crown", "gym_guardian_statue", "Two rival masons carved one hand each. You can feel the join in the handshake.", "Masons' Pact"],
	"ochrebasin_excavation_guildhouse": [-96, 68, 20, "kiln", "gym_strength_boulder", "See the round break? That's a Skull Fossil. Follow the seam back to the quarry.", "Skull Cast"],
	"ochrebasin_fossil_appraiser": [86, 55, 12, "beacon", "lab_fossil_vitrine", "A genuine fossil and a very good biscuit. Both have catalog numbers now.", "Appraisal Tray"],
	"ochrebasin_apricorn_smithy": [-72, 47, 18, "kiln", "gym3_magma_crucible", "Heat the hinge alone. A whole roasted Apricorn makes the workshop smell delicious for all the wrong reasons.", "Hinge Tongs"],
	"rimwatch_camp_cabin": [60, 52, 12, "sail", "mart_field_gear_rack", "The last patrol left one dry pair of socks. Please replace them before the next storm.", "Patrol Socks"],
	"sparkcrag_amber_exchange_tower": [-94, 61, 24, "crown", "lab_cryo_cyan", "The counter stopped at one million trades. For the next trade, two kids just shook hands.", "Trade Counter"],
	"sparkcrag_stormglass_tower_ne": [80, 59, 12, "relay", "gym2_volt_switch", "The meter runs backward six minutes before a storm. The roof crew swears by it.", "Storm Meter"],
	"sparkcrag_condo_tower_sw": [-72, 65, 34, "garden", "arcade_cabinet_retro", "Top score belongs to the elevator mechanic. Most of her initials are on the ground floor.", "High Scores"],
	"sparkcrag_wind_wheel_generator": [70, 48, 10, "relay", "gym2_tesla_coil", "A hand crank for the calm days. Judging by the dust, it's been a while.", "Backup Crank"],
	"tideglass_maritime_museum": [-100, 74, 30, "sail", "lab_fossil_vitrine", "Blue grains in a Helix Fossil match the marl below the lighthouse. That's how we traced the old shore.", "Helix Sample"],
	"tideglass_ferry_dock": [88, 69, 9, "sail", "gym5_tide_sluice", "A ticket dated tomorrow. The ferryman says to keep it dry until yesterday.", "Tomorrow's Ticket"],
	"tideglass_paleo_fan_club": [-78, 66, 14, "beacon", "lab_cryo_ammonite", "Our youngest member spotted a Root Fossil in the west pool on Coral Atoll. She gets the big chair.", "Youngest Scout"],
	"amberlink_med_bay": [-84, 78, 18, "relay", "lab_server_mainframe", "The backup system has a separate battery for every bed. The little one is for the incubator.", "Reserve Battery"],
	"ashcradle_med_bay": [72, 72, 24, "kiln", "retro_fridge_cream", "Cold packs on the top shelf. Lunch on the bottom. Whoever put the two together owes the nurse a sandwich.", "Cold Pack Shelf"],
	"bogstilt_med_bay": [-78, 74, 24, "sail", "gym4_alchemy_cauldron", "A tiny ferry bell once hung over this pot. The nurse took it down after the frogs learned to ring it.", "Ferry Bell"],
	"drakeperch_med_bay": [90, 69, 14, "crown", "gym_guardian_statue", "Mountaineers rub the worn foot for luck. The brass toe is a replacement.", "Lucky Foot"],
	"drakeperch_summit_med_bay": [-88, 80, 44, "beacon", "gym6_aurora_prism", "When clouds cover the summit we bounce a violet beam down the trail to guide the stretchers up.", "Summit Beacon"],
	"citadel_approach_med_bay": [-96, 78, 28, "crown", "medbay_bench_crimson", "A dozen champions have sat here. Every one of them asked the same thing. Will my partner be okay?", "Champions' Bench"],
	"fernhollow_med_bay": [68, 64, 18, "garden", "potted_monstera_celadon", "The leaves fold when a patient falls asleep. Even the children whisper around this pot.", "Sleeping Leaves"],
	"frosthearth_med_bay": [76, 70, 30, "kiln", "stone_fireplace_hearth", "Wet mittens hang in pairs. Underneath them, four tiny socks hang in a row.", "Drying Mittens"],
	"fusion_abyssal_med_bay": [-92, 66, 30, "sail", "lab_cryo_cyan", "Bring the pressure down slowly. A patient from the depths may spend all night in this tank.", "Pressure Gauge"],
	"fusion_apex_med_bay": [104, 84, 42, "crown", "gym7_solar_mirror", "This mirror angles the first morning light onto the recovery beds. The last light goes to the flowers.", "Sunrise Mirror"],
	"fusion_splice_med_bay": [88, 80, 24, "relay", "lab_revival_console", "Two heartbeats on one trace. The technician penciled in a third line for the anxious trainer.", "Twin Pulse Trace"],
	"fusion_verdant_med_bay": [-84, 62, 34, "garden", "herb_wall_shelf", "The leaves on the left can soothe a sting. The ones on the right are the reason for the sign.", "Sting Remedy"],
	"worldhearth_healing_shrine": [94, 78, 32, "kiln", "gym3_magma_crucible", "The bowls never cool. Under each one, a warm stone bears the name of someone who recovered here.", "Warm Bowls"],
	"ochrebasin_med_bay": [-76, 65, 18, "kiln", "mart_medicine_shelf", "The clay splints come in twenty sizes. The last drawer is labeled “tails, assorted.”", "Clay Splints"],
	"rimwatch_med_bay": [78, 64, 10, "sail", "mart_field_gear_rack", "The rescue packs are packed in the dark every Friday. Out on the rim you find things by touch.", "Rescue Packs"],
	"rh_canopy_tent": [-62, 58, 12, "garden", "potted_cycad_fern", "A shift chart for watering the fern. The night shift is signed with a muddy little foot.", "Fern Rota"],
	"rh_mirewatch_cabin": [64, 60, 24, "sail", "gym4_bayou_lantern", "The lamp burns blue when the marsh rises. A coil of rope waits under the sill.", "Marsh Lamp"],
	"sparkcrag_med_bay": [-94, 74, 16, "relay", "gym2_tesla_coil", "The coils gather stray sparks from nervous patients. Enough today to toast six slices of bread.", "Grounding Coils"],
	"stormcrest_med_bay": [86, 62, 26, "beacon", "lab_cryo_cyan", "The glass is pitted on the outside. Someone took this tank through a hailstorm to save an egg.", "Storm Window"],
	"tideglass_med_bay": [-80, 76, 12, "sail", "lab_cryo_ammonite", "A tiny shell taps the glass twice at feeding time. Watch the nurse tap twice in reply.", "Feeding Bell"],
	"amberlink_tech_mart": [88, 63, 14, "relay", "arcade_cabinet_retro", "Free play until the train comes. The record holder missed three trains in a row.", "Station Arcade"],
	"cycad_rare_relic_trader": [-80, 70, 32, "garden", "gym7_solar_mirror", "The handle grew around the glass over forty summers. The maker planted it as a child.", "Living Mirror"],
	"drakeperch_elite_mart": [100, 76, 38, "crown", "mart_orb_showcase", "A little brass sign reads “For display only.” The display case is full of tiny escape holes.", "Empty Display"],
	"drakeperch_tech_mart": [-74, 57, 12, "beacon", "mart_field_gear_rack", "The hooks face down. On the peak, wind can lift a pack clean off the ground.", "Summit Hooks"],
	"citadel_approach_tech_mart": [92, 72, 22, "crown", "dojo_weapon_rack", "Every practice blade has a name. Only one is sharp. It's the letter opener.", "Practice Blades"],
	"fusion_splice_tech_mart": [-90, 66, 16, "relay", "lab_cryo_cyan", "Two price tags. One is for the spare parts, the other for teaching you how to fit them.", "Repair Tags"],
	"ochrebasin_tech_mart": [76, 56, 20, "kiln", "mart_field_gear_rack", "Chisels returned with a story get sharpened free. The wall behind the till is covered in stories.", "Chisel Exchange"],
	"rimwatch_supply_tent": [-64, 56, 16, "sail", "retro_fridge_cream", "A hand-lettered warning. Whoever keeps thawing the bait beside my tea, I know who you are.", "Bait Notice"],
	"sparkcrag_tech_mart": [-80, 67, 28, "relay", "gym2_volt_switch", "The switch has three settings. Off, on, and ask the manager first.", "Third Setting"],
	"sparkcrag_commerce_tower_se": [96, 76, 34, "crown", "game_corner_marquee", "Old bids scroll past on the sign. Someone once offered the whole tower for one perfect shell.", "Auction Ticker"],
	"tideglass_harbor_mart": [84, 68, 20, "sail", "lab_fossil_vitrine", "The sailor who sold us this coil carried it across two oceans. She found it behind the shop.", "Sailor's Coil"],
	"fernhollow_battle_dojo": [-94, 86, 36, "garden", "dojo_training_dummy", "The first lesson is to help the dummy up. The instructor doesn't smile when you laugh.", "First Lesson"],
	"tideglass_battle_dojo": [104, 92, 18, "sail", "dojo_sandbag_stand", "At high tide the bag swings on its own. The children practice dodging until the water turns.", "Tide Bag"],
	"drakeperch_veteran_lodge": [-104, 90, 30, "crown", "dojo_weapon_rack", "The captain's old whistle still hangs here. One blast meant retreat. Two meant the soup was ready.", "Captain's Whistle"],
	"rimwatch_tournament_tent": [82, 74, 18, "beacon", "game_corner_marquee", "Every name gets the same size letters. Even the volunteer who swept the ring.", "Honour Roll"],
}
const TINT := {"garden":"528756", "sail":"26838b", "kiln":"aa5036", "crown":"68437c", "beacon":"bc7837", "relay":"346387"}
const Env = preload("res://scripts/hd2d/hd2d_environment.gd")
const Kit = preload("res://scripts/hd2d/hd2d_furniture_kit.gd")

var lot: Array
var side: float
var edge: PackedVector2Array
var exhibit: Vector2
var paint: Color

var room_id: String
var panes: Array[StandardMaterial3D] = []

func _init(address: String, size: Vector2) -> void:
	room_id = address
	lot = LOTS[address]
	side = signf(lot[0])
	paint = Color(TINT[lot[3]])
	var half := size * 0.5
	var w := absf(lot[0])
	var front: float = lot[1]
	var bevel: float = lot[2]
	var start := -half.y
	var outline := [Vector2(0,start)]
	match lot[3]:
		"garden", "beacon":
			# Bow window with splayed shoulders.
			outline.append_array([Vector2(w*0.58,start),Vector2(w,start+bevel),Vector2(w,front-bevel),Vector2(w*0.58,front)])
		"relay", "kiln":
			# L-shaped machine room with a shallow service recess.
			outline.append_array([Vector2(w,start),Vector2(w,front-bevel*1.5),Vector2(w*0.62,front-bevel*1.5),Vector2(w*0.62,front)])
		"crown":
			outline.append_array([Vector2(w,start),Vector2(w,front-bevel),Vector2(w-bevel,front)])
		"sail":
			outline.append_array([Vector2(w-bevel,start),Vector2(w,start+bevel),Vector2(w,front)])
	outline.append(Vector2(0,front))
	for v: Vector2 in outline:
		edge.append(Vector2(side * (half.x + v.x), v.y))
	exhibit = Vector2(side * (half.x + w * 0.56), start + 49)


func build_bounds(room: Node, body: StaticBody2D) -> void:
	var points := edge.duplicate()
	points.append(Vector2(edge[0].x,room.room_size.y * 0.5 + 16))
	for i in range(1, points.size()):
		var shape := SegmentShape2D.new()
		shape.a = points[i-1]
		shape.b = points[i]
		var col := CollisionShape2D.new()
		col.shape = shape
		body.add_child(col)


func furnish(root: Node, font: Font) -> void:
	var item := FlavorPropInteractable.new()
	item.name = "WindowExhibit"
	item.position = exhibit
	item.prop_kind = "custom"
	item.custom_lines = PackedStringArray([lot[5]])
	item.speaker_title = str(lot[6]).to_upper()
	item.collider_size = Vector2(27,16)
	item.pixel_font = font
	root.add_child(item)

func build_stage(stage: Node3D) -> void:
	# Retain the rear wall and its furnishings. Replace the gallery side's
	# existing plaster, chair rail and wall hangings before fitting the new ones.
	var seam := absf(edge[0].x)/32.0
	for child in stage.get_children():
		if not child is Node3D or child.position.x * side < seam - 0.11:
			continue
		if child is MeshInstance3D and child.mesh is BoxMesh:
			var sz: Vector3 = child.mesh.size
			if sz.x < 0.45 and sz.z > 4.6:
				child.free()
				continue
		if child.position.y > 1.28 and child.position.z > edge[0].y/32.0+0.42 and child.position.z < edge[-1].y/32.0:
			child.free()
	var root := Node3D.new()
	root.name = "WindowGallery"
	stage.add_child(root)
	var wood := Env.make_interior_wood_mat(Color("#5f3927"), Vector3(2,1,1))
	var wall := Env.make_interior_plaster_mat(paint.lightened(0.54))
	var trim := Env.make_interior_wood_mat(paint, Vector3(1,2,1))
	var brass := Env.make_interior_wood_mat(Color("#dfa961"))
	var tech: bool = lot[3] == "relay"
	var light := Color("#76ebfc") if tech else Color("#ffcf83")
	# The glazing wraps one panorama around the bay, even at splayed corners.
	panes.clear()
	if not TimeOfDayManager.phase_changed.is_connected(_tint_window):
		TimeOfDayManager.phase_changed.connect(_tint_window)
	var length:=0.
	var cursor:=0.
	for k in range(1,edge.size()):
		var a:=edge[k-1]/32.
		var b:=edge[k]/32.
		if (b.x-a.x)*side>=0. and a.y<=0. and a.distance_to(b)>.74:
			length+=a.distance_to(b)
	var tex := "lab_center_stone_tile" if lot[3] in ["kiln","crown","relay"] else "house_soft_oak_floor"
	var boards := Env.make_pixel_mat("res://assets/interiors/"+tex+".png",paint.lightened(0.69),Vector3.ONE,0.86,false)
	boards.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in Geometry2D.triangulate_polygon(edge):
		var p := edge[i]/32.0
		st.set_uv(p * 0.67)
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(p.x,0.006,p.y))
	var floor_piece := MeshInstance3D.new()
	floor_piece.mesh = st.commit()
	floor_piece.material_override = boards
	root.add_child(floor_piece)
	for i in range(1,edge.size()):
		var a := edge[i-1]/32.0
		var b := edge[i]/32.0
		var mid := (a+b)*0.5
		var w := a.distance_to(b)
		var panel := Node3D.new()
		panel.position = Vector3(mid.x,0,mid.y)
		panel.rotation.y = -(b-a).angle()
		root.add_child(panel)
		Env.add_box(panel,Vector3(w+.035,.265,.20),Vector3(0,-.122,0),wood)
		Env.add_box(panel,Vector3(w+.038,.046,.217),Vector3(0,-.196,0),trim)
		var low := (b.x-a.x)*side < 0.0 or a.y > 0.0
		var h := 0.42 if low else 3.16
		Env.add_box(panel, Vector3(w+0.04,h,0.14),Vector3(0,h*0.5,0),wall)
		var base := 0.34 if low else 0.78
		Env.add_box(panel,Vector3(w+0.04,base,0.18),Vector3(0,base*0.5,0),trim)
		for y in [0.045,base,h]:
			Env.add_box(panel,Vector3(w+0.08,0.085,0.22),Vector3(0,y,0),wood)
		Env.add_box(panel,Vector3(w+0.06,0.022,0.23),Vector3(0,base-0.09,0),brass)
		Env.add_box(panel,Vector3(0.13,h,0.21),Vector3(-w*0.5,h*0.5,0),wood)
		if not low and w > 0.74:
			var n := maxi(1,roundi(w/0.54))
			var start := cursor/length if side>0 else 1.-(cursor+w)/length
			var view := _view_material(start,w/length)
			cursor+=w
			panes.append(view)
			Env.add_quad_screen(panel,Vector2(w-.04,1.49),Vector3(0,1.85,side*.09),view,Vector3(0,180 if side<0 else 0,0))
			for j in range(1,n):
				Env.add_box(panel,Vector3(.041,1.54,.119),Vector3(w*j/n-w*.5,1.85,side*.103),wood)
			Env.add_box(panel,Vector3(w+.025,.08,.32),Vector3(0,1.07,side*.115),wood)
			Env.add_box(panel,Vector3(w,.018,.323),Vector3(0,1.08,side*.115),brass,false)
			for y in [1.07,2.15,2.61]:
				Env.add_box(panel,Vector3(w,0.067,0.11),Vector3(0,y,side*0.104),wood)
			if lot[3] in ["garden","crown","beacon"]:
				for j in n:
					var stud := Env.add_box(panel,Vector3(0.20,0.20,0.08),Vector3((j+0.5)*w/n-w*0.5,2.37,side*0.115),trim)
					stud.rotation.z = PI*0.25
	var spot := Vector3(exhibit.x,0,exhibit.y)/32.0
	Kit.make_hd2d_flat_rug(root,"rug_emerald_runner.png" if lot[3] in ["garden","sail","relay"] else "rug_tapestry_ornate.png",spot+Vector3(0,0.025,0.43),Vector2(1.30,1.82))
	match lot[4]:
		"study_desk_oak": _trade_table(root,spot,wood,brass,trim)
		"herb_wall_shelf": _herb_cabinet(root,spot,wood,brass,trim)
		_: Kit.make_hd2d_prop_sprite(root,lot[4]+".png",spot,1.35,1.55,-10,false,Vector2(1.08,0.52))
	Env.add_omni_glow(root,spot+Vector3(0,1.77,0),light,0.68,3.3)
	Env.add_box(root,Vector3(0.1,0.025,(edge[-1].y-edge[0].y)/32.0),Vector3(side*seam,0.013,(edge[-1].y+edge[0].y)/64.0),brass,false)

func _view_material(start:float,span:float) -> StandardMaterial3D:
	var scene := "flower_paradise"
	if lot[3]=="sail" or room_id.begins_with("tideglass"):scene="southern_island"
	elif lot[3]=="relay":scene="ultra_megalopolis_poipole"
	elif lot[3]=="garden":scene="forest_of_focus"
	elif lot[3]=="kiln":scene="ultra_forest"
	elif room_id.begins_with("frosthearth"):scene="wishmaker_hill"
	var glass := StandardMaterial3D.new()
	glass.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_texture=load("res://assets/tiles/legendary_domains/bg_"+scene+".png")
	glass.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	glass.uv1_scale=Vector3(.81*span,.69,1)
	glass.uv1_offset=Vector3((absi(room_id.hash())%17)*.01+start*.81,.061,0)
	glass.albedo_color=_daylight(TimeOfDayManager.get_phase_for_hour(TimeOfDayManager.get_world_time_hours()))
	return glass


func _tint_window(phase:String) -> void:
	for pane in panes:
		pane.albedo_color=_daylight(phase)


func _daylight(phase:String) -> Color:
	return Color({"night":"5579b6","dusk":"fd9566","dawn":"f9b392"}.get(phase,"fff7ec"))


func _trade_table(root:Node3D,p:Vector3,wood:Material,brass:Material,trim:Material) -> void:
	Env.add_ground_shadow_decal(root,p,Vector2(1.54,.94))
	for x in [-.54,.54]:
		for z in [-.26,.26]:
			Env.add_box(root,Vector3(.091,.71,.091),p+Vector3(x,.36,z),wood)
			Env.add_box(root,Vector3(.11,.056,.11),p+Vector3(x,.09,z),brass)
		Env.add_box(root,Vector3(.082,.075,.53),p+Vector3(x,.19,0),wood)
	Env.add_box(root,Vector3(1.28,.14,.65),p+Vector3(0,.637,0),trim)
	Env.add_box(root,Vector3(1.4,.08,.77),p+Vector3(0,.74,0),wood)
	Env.add_box(root,Vector3(1.4,.014,.78),p+Vector3(0,.735,0),brass)
	if room_id=="bellwick_loft":
		# A partially mended net. Leave an opening along the bottom for the hatchlings.
		for i in [-1,1]:
			Env.add_box(root,Vector3(.07,.95,.07),p+Vector3(.58*i,1.22,-.16),wood)
		for i in 9:
			Env.add_box(root,Vector3(.019,.62,.015),p+Vector3((i-4)*.128,1.29,-.16),brass)
		for i in 6:
			Env.add_box(root,Vector3(1.18,.022,.022),p+Vector3(0,1.61-i*.106,-.149),brass if i<2 else trim)
	else:
		# Chart easel rests on the work surface, with a rolled survey alongside.
		var chart := Env.make_pixel_mat("res://assets/interiors/house_2f/map_kindle_isles.png",Color.WHITE)
		var board := Env.add_box(root,Vector3(1.15,.74,.057),p+Vector3(0,1.114,-.097),wood)
		board.rotation_degrees.x=-26
		Env.add_quad_screen(board,Vector2(1.08,.67),Vector3(0,0,.034),chart)
		Env.add_box(root,Vector3(.64,.08,.095),p+Vector3(-.19,.82,.25),brass)
		Env.add_box(root,Vector3(.061,.087,.103),p+Vector3(-.17,.82,.25),trim)


func _herb_cabinet(root:Node3D,p:Vector3,wood:Material,brass:Material,trim:Material) -> void:
	Env.add_ground_shadow_decal(root,p,Vector2(1.54,.88))
	Env.add_box(root,Vector3(1.29,.58,.56),p+Vector3(0,.29,0),wood)
	Env.add_box(root,Vector3(1.40,.079,.64),p+Vector3(0,.61,0),brass)
	for side_x in [-1,1]:
		Env.add_box(root,Vector3(.565,.44,.05),p+Vector3(side_x*.31,.30,.289),trim)
		Env.add_box(root,Vector3(.07,.072,.085),p+Vector3(side_x*.14,.35,.34),brass)
		Env.add_box(root,Vector3(.068,.99,.08),p+Vector3(side_x*.604,1.135,-.124),wood)
	Env.add_box(root,Vector3(1.27,.96,.078),p+Vector3(0,1.119,-.165),trim)
	Kit.make_hd2d_prop_sprite(root,"herb_wall_shelf.png",p+Vector3(0,.633,-.066),1.27,1.,0)
