extends RefCounted
const Atlas = preload("res://scripts/expedition/atlas.gd")
const Trails = preload("res://scripts/quests/guardian_trails.gd")
const SITES = Atlas.SITES
const PREFIX = "farshore_"
const AREAS = {"meadow":"triassic_basin","quarry":"basalt_caldera","grove":"sunlit_canopy","marsh":"amber_marsh","city":"epoch_lab","kiln":"basalt_caldera","lagoon":"tidepool_coast","snow":"obsidian_peak","royal":"epoch_citadel","fog":"amber_marsh","night":"epoch_lab","orchard":"sunlit_canopy","vault":"epoch_lab","storm":"obsidian_peak","deep":"abyssal_cave","walking":"sunlit_canopy"}
const WILD = {
	"strand":["ottebble","nautilore","tidalyx"], "stampede":["velorix","microrapt","tricerock"],
	"cistern":["sapshell","thalassor","lutrickle"], "cradle":["trilobug","ankylith","pyrodon"],
	"back":["cycadwing","nectaraptor","pteravolt"], "treaty":["archaoplume","cryodon","spinosurge"]
}
const PROJECTS = ["Lily pond","Fern garden","Den","Fossil lab","Trophy gallery","Guest cottage"]
# A relay on the jetty. Let Volt Switch bring in the shell, without a healing
# loop on the returning lead. The last flier can land through Stealth Rock.
const NIGHT_POST_TEAM = {
	"pteravolt": ["", ["thunder_shock", "aerial_ace", "air_slash", "volt_switch"]],
	"nautilore": ["sitrus_berry", ["water_pulse", "rock_slide", "iron_defense", "power_gem"]],
	"cycadwing": ["heavy_duty_boots", ["quick_attack", "air_slash", "bug_buzz", "tailwind"]],
}
const ROSTERS = {
	"postbag2":[43,["pteravolt","nautilore","cycadwing"]],
	"knit2":[52,["cryodon","sapshell","pteravolt","weavile"]],
	"stampede2":[73,["velorix","aggron","voltraptor","ashenmaw"]],
	"back2":[77,["volcarona","aerodactyl","monsoodon","haxorus","ankylosteel"]],
	"treaty1":[79,["nautilore","tentacruel","cycadwing","spinosurge"]],
	"treaty2":[81,["voltraptor","cryodon","ankylosteel","aerodactyl","pyrodon","spinosurge"]],
	"treaty3":[83,["lapras","cradily","fulgurops","volcarona","monsoodon","spinosurge"]],
	"meter2":[22,["magnemite","voltorb","pteravolt"]],
	"names2":[74,["cradily","ankylith","aerodactyl","lapras","spinosurge"]],
}
const INVITES = [
	["Scout Toby",["velorix","sapshell","microrapt","ashenmaw","cryodon","spinosurge"],"My first switch was pure luck. Now I can tell you exactly why it worked."],
	["Diver Nell",["nautilore","lapras","tentacruel","cycadwing","monsoodon","tidalyx"],"All my life I held my breath for the last wave. Then I learned to ride the first."],
	["Nana Nellie",["cryodon","weavile","verdalo","gildodon","aggron","ashenmaw"],"Who taught you to leave your chin open, dear?"],
	["Rory",["pteravolt","volcarona","aggron","haxorus","cryodon","spinosurge"],"Keep the title. I'm taking the replay."],
]
const GUESTS = [["mom","I packed you a lunch. Found the sandwiches in the nest and the eggs in your bag."],["vex","You going to keep staring? Fine. The little one's been asleep on my foot for an hour."],["professor","I used to count teeth. Now I keep a list of who brings whom breakfast."],["yara","I put a shell by your pond. Listen for it when the tide changes."]]

static func value(key:String, fallback = 0):
	return GameState.get_flag(PREFIX+key, fallback)

static func put(key:String, val, save := false):
	GameState.set_flag(PREFIX+key, val, save)

static func step(id:String) -> int:
	return clampi(int(value(id)),0,SITES[id][5].size())

static func done(id:String) -> bool:
	return id != "ranch" and step(id) == SITES[id][5].size()

static func champion() -> bool:
	return GameState.is_prime_sovereign or GameState.has_flag("champion_defeated")

static func lock(id:String, origin:String) -> String:
	var s = SITES[id]
	if GameState.party.is_empty(): return "Choose a starter first."
	if id=="names" and not done("negative"): return "Finish The missing negative at Port Nautilus."
	if id=="postbag" and not done("rattle"): return "Follow The empty car from Basalt Haven first."
	if id=="hush":
		if not done("postbag"): return "Deliver the night post at Port Nautilus first."
		if not done("treaty"): return "Earn the second key in the Lost Continent’s Open Court."
	if s[2] == 9:
		if not champion(): return "Win the League first."
	elif GameState.get_cleared_trials_count() < s[2]:
		return "Requires %d emblem%s." % [s[2],"s" if s[2]>1 else ""]
	if id=="sunday":
		if not QuestManager.is_quest_completed("side_last_ferry"): return "Finish The Last Ferry with Pip at the Bogstilt Mover."
		if not done("marsh"): return "Restore the low boardwalk."
	if id=="ranch" and not done("nursery"): return "Help the Professor at The warm shelf first."
	if id=="prints" and not OperationSynapseManager.has_hive_mind_master_emblem(): return "Return to the lab to finish Operation Synapse."
	var n = Atlas.MAINLAND.find(id)
	if n>0 and not done(Atlas.MAINLAND[n-1]): return "Complete "+SITES[Atlas.MAINLAND[n-1]][0]+"."
	if s[1]!=origin: return "Depart from "+Trails.town(s[1])+"."
	return ""

static func name(who:String) -> String:
	return GameState.get_rival_name() if who=="Rory" else who

static func goal(id:String) -> String:
	if id=="ranch":return "Visit your partners or work on the pasture."
	if done(id):
		if id=="rattle": return "Next, visit Port Nautilus for The night post."
		if id=="postbag": return "Take the second key to A quiet crossing."
		if id=="hush": return "The nursery is open. The lamp stays dark."
		if id=="back": return "The gardens are growing again." if value("consent")==1 else "The city's vault is sealed."
		if id=="treaty": return "Second key earned. Visit the ranch gallery."
		return "Complete. Revisit the site and talk to its residents."
	var row = SITES[id][5][step(id)]
	return "%d / 5   Find %s." % [step(id)+1,name(row[1])]

static func signal_note(id: String, index: int) -> String:
	if id=="hush" and index==1:
		if int(value("consent"))==1:
			return "The dockhands used the plans you shared to build a silent switch. You turn off the nursery alarm. A shell stirs."
		return "Pearl lifts the sealed vial from the city vault. Its glow works the lock without a siren. A shell stirs."
	if id=="rattle" and index==4 and GameState.get_cleared_trials_count()>=5:
		return "That call asks a parent to wait. Take the letter to Port Nautilus. Patty works the night post."
	return SITES[id][5][index][2]


static func partner_ready(kind: String) -> bool:
	for member in GameState.party:
		if member.get("is_egg",false):
			continue
		if kind == "fusion" and (member.get("is_fused",false) or member.get("is_triple_fused",false)):
			return true
		for t in member.get("types",GameState.get_species_data(member.species_id).get("types",[])):
			if str(t).to_lower() == kind:
				return true
	return false

static func stamp_count() -> int:
	var count := 0
	for request in Atlas.REQUESTS:
		if done(request):
			count += 1
	return count

static func payout(item: Array) -> String:
	if item[0] == "relic_shard":
		GameState.add_relic_shards(item[1],false)
	else:
		GameState.add_item(item[0],item[1],false,false)
	return "%d %s" % [item[1],item[2]]

static func stamp_note() -> String:
	var count := stamp_count()
	for milestone in Atlas.STAMPS:
		if count < milestone:
			var prize: Array = Atlas.STAMPS[milestone]
			return "%d/6 stamps. At %d jobs, earn %d %s." % [count,milestone,prize[1],prize[2]]
	return "Six stamps. Your field album is complete."

static func advance(id:String, expected:int) -> String:
	if id=="ranch" or done(id) or step(id)!=expected: return ""
	var row = SITES[id][5][expected]
	if row.size()>3 and row[3]=="fight" and not GameState.is_trainer_defeated("far_"+id+str(expected)):
		return ""
	if row.size()>3 and row[3]=="partner" and not partner_ready(row[4]):
		return ""
	put(id,expected+1)
	var reward = ""
	if done(id):
		var prize = 600 + 300*mini(SITES[id][2],8)
		GameState.add_currency(prize,false)
		GameState.add_party_friendship(2,false)
		put("lumber",int(value("lumber"))+1)
		if id=="baths": GameState.heal_full_party(false,false)
		if id=="prints": put("guest",1)
		if id=="treaty": put("second_team",team_card())
		reward = "   +%d credits and one ranch upgrade." % prize
		if id in Atlas.REQUESTS:
			var count := stamp_count()
			reward = "   +%d credits, 1 upgrade, %s." % [prize,payout(Atlas.PAY[id])]
			if Atlas.STAMPS.has(count):
				reward += "  %d stamps! +%s." % [count,payout(Atlas.STAMPS[count])]
		if id=="hush":
			GameState.add_relic_shards(5,false)
			reward += "  +5 Relic Shards."
	GameState.save_game()
	return signal_note(id,expected)+reward

static func team_card() -> Array:
	var result = []
	for m in GameState.party:
		if not m.get("is_egg",false): result.append(str(m.species_id))
	return result

static func upgrade(idx:int) -> bool:
	if idx<0 or idx>=PROJECTS.size() or value("build"+str(idx)) or value("lumber")<1: return false
	put("lumber",int(value("lumber"))-1)
	put("build"+str(idx),1,true)
	return true

static func critters() -> Array:
	var members = []
	for m in GameState.storage_box:
		if m.get("is_egg",false) or not m.has("species_id"): continue
		members.append(m)
	if members.is_empty():
		for m in GameState.party:
			if not m.get("is_egg",false):members.append(m)
	return members

static func habit(m:Dictionary) -> String:
	var nature = str(m.get("nature","")).to_lower()
	var trips = int(m.get("outings",0))
	if nature in ["timid","quiet","shy","bashful"]:
		return "goes ahead to check the path." if trips>=3 else "waits for you before crossing."
	if nature in ["brave","adamant","bold","proud"]:
		return "counts the team, then takes the lead."
	if nature in ["jolly","impish","naughty","hasty"]:
		return "has hidden your compass in the lunch tin again."
	return ["brings you a pebble worn smooth by the river.","copies the way you check your boots.","tucks a dry leaf in your pocket for the trip home.","leans against you and sighs."][absi(str(m.get("uid",m.species_id)).hash())%4]

static func outing(id:String) -> String:
	var pos = GameState.get_first_battle_ready_party_index()
	if pos<0: return ""
	var m = GameState.party[pos]
	var key = "walk_"+id
	if not value(key):
		put(key,1)
		m.outings=int(m.get("outings",0))+1
		GameState.add_creature_friendship(pos,2,false)
		if m.outings%3==0:
			GameState.add_item("potion",1,false)
			return str(m.display_name)+" found a Potion under a root."
	return str(m.display_name)+" "+habit(m)

static func trainer(key:String, who:String, roster:Array, lv:int, biome:String, reply:String) -> Dictionary:
	var team:Array[Dictionary] = []
	var held = ["sitrus_berry","heavy_duty_boots","leftovers","scope_lens","assault_vest","focus_sash"]
	var actor_name=who
	var ace = roster.duplicate()
	if who=="Rory":
		var last = str(value("lead",""))
		if last:
			var types = GameState.get_species_data(last).get("types",[])
			var counter = "aggron"
			if "Water" in types:counter="pteravolt"
			elif "Fire" in types:counter="spinosurge"
			elif "Grass" in types:counter="volcarona"
			elif "Flying" in types:counter="cryodon"
			var k = ace.find(counter)
			if k>0: ace[k]=ace[0]
			ace[0]=counter
		who=GameState.get_rival_name()
	var arch = CharacterArchetypeRegistry.resolve_archetype_id(who,"",who)
	for j in ace.size():
		var level = lv if key.begins_with("defence") else lv-mini(2,ace.size()-1-j)
		var mon = GameState.create_creature(ace[j],level)
		mon.held_item=held[j%held.size()]
		if key == "postbag2":
			var loadout: Array = NIGHT_POST_TEAM[ace[j]]
			mon.held_item = loadout[0]
			mon.moves.assign(loadout[1])
		team.append(mon)
	return {"mode":"trainer","trainer_id":"far_"+key,"trainer_name":who,"actor_name":actor_name,
		"dialogue_encounter_id":("rival_open_court" if key=="treaty2" else "rival_title_defence") if actor_name=="Rory" else "","party_roster":team,
		"trainer_archetype":arch,"archetype_id":arch,"trainer_battle_sprite":CharacterArchetypeRegistry.get_battle_sprite_path(arch),
		"arena_theme":AREAS[biome],"habitat_id":"storm_caverns" if biome in ["city","night","vault"] else AREAS[biome],"prize_money":lv*50,
		"in_battle_defeat_line":reply,"post_battle_lines":[reply],"far_key":key,"weather":GameState.Weather.RAIN if biome=="lagoon" else GameState.current_overworld_weather}

static func duel(id:String) -> Dictionary:
	if done(id):return {}
	var key = id+str(step(id))
	if not ROSTERS.has(key):return {}
	var spec = ROSTERS[key]
	var row = SITES[id][5][step(id)]
	return trainer(key,row[1],spec[1],spec[0],SITES[id][3],["I’ll handle the rope. You take the letters.","I was saving a chair for you.","You got me. Leave the beacon on.","Who decides which lives get saved?","You know which foot now.","I had you for a second there.","You've earned a key.","Safe to switch it on. Have a look up that pole.","Let Kit write the label."][ROSTERS.keys().find(key)])

static func defence() -> Dictionary:
	if not done("hall") or not champion():return {}
	var n = int(value("wins"))
	var guest = INVITES[n%INVITES.size()]
	var cap = maxi(70,GameState.get_lead_party_level())
	var roster = guest[1].duplicate()
	var rule = int(value("rules"))
	if rule==1:roster=roster.slice(3)
	if rule==2:cap=50
	var ctx = trainer("defence"+str(n),guest[0],roster,cap,"royal",guest[2])
	ctx.title_defence=n+1
	ctx.level_match=rule==2
	ctx.simulated=rule==2
	ctx.weather=[GameState.Weather.NONE,GameState.Weather.RAIN,GameState.Weather.SUN,GameState.Weather.SNOW][int(value("sky"))%4]
	return ctx

static func win(ctx:Dictionary):
	var key = str(ctx.get("far_key",""))
	if key.is_empty():return
	if key=="defence"+str(int(value("wins"))):
		put("wins",int(value("wins"))+1)
		put("defending_team",team_card())
	for id in SITES:
		if id+str(step(id))==key:
			advance(id,step(id))
			break

const FORMS = {"microrapt":"cycadwing","sapshell":"resinmaw"}
static func growth_target() -> String:
	if not done("cradle") or not value("build3") or GameState.party.is_empty():return ""
	var mon=GameState.party[0]
	if mon.get("is_fused",false) or mon.get("is_triple_fused",false) or mon.get("is_egg",false) or mon.level<38:return ""
	var target=FORMS.get(mon.species_id,"")
	if target==GameState.get_species_evolution_entry(mon.species_id).get("into",""):return ""
	return target

static func growth() -> String:
	var target=growth_target()
	if not target:return "Bring a Lv.38 or higher Microrapt or Sapshell as your lead. Remove any Everstone and separate fusions first."
	var result=GameState.evolve_party_member(0,true,false,"",target)
	if not result.get("ok",false):return "Evolution stopped. Check the held item."
	return "%s grew into %s in the island hatchery."%[result.old_display_name,result.display_name]

static func set_tag() -> String:
	if not champion():return "Finish the League to invite your rival."
	put("companion",not bool(value("companion")),true)
	return GameState.get_rival_name()+(" will join your next survey." if value("companion") else " is back in training.")

static func signal_hint() -> String:
	for id in Atlas.SIGNAL:
		if not done(id):
			return SITES[id][0]+"  /  "+Trails.town(SITES[id][1])+". "+(lock(id,SITES[id][1]) if lock(id,SITES[id][1]) else goal(id))
	return "The night mail is home. Visit Nell and the hatchlings again at Port Nautilus."


static func menu(p:String,town:String) -> Array:
	var rows=[]
	if p=="voyages":
		return [["postline","Three knocks",signal_hint()],["requests","Field requests",stamp_note()],["crossings","River crossings","Walk the old supply routes. Listen for signals from the first Grid."],["districts","Town projects","Take local jobs to change the town and earn ranch upgrades."],["afterhours","Strange places","Seven optional stories heard on the Mover."],["pasture","Your ranch",lock("ranch",town) if lock("ranch",town) else "Wander the pasture. Press B to build or browse storage groups."],["outing","First Footprints",lock("prints",town) if lock("prints",town) else goal("prints")],["crossing","Lost Continent","Six chapters. Sail from Port Nautilus after the League. Later chapters open as you finish the previous one."],["court","Champion's desk","Complete Champion's terrace at Camp Cretacea to welcome challengers."],["invite","Travel with "+GameState.get_rival_name(),"Your rival joins you on local projects after the League."],["matches","Battle records","Review recent bouts and the sequence of attacks."]]
	if p=="court":
		var guest=INVITES[int(value("wins"))%4]
		var who=name(guest[0])
		var rule=["Open six","Three challengers","Level 50"][int(value("rules"))]
		var sky=["Clear","Rain","Sun","Hail"][int(value("sky"))]
		var msg="Complete Champion's terrace first." if not done("hall") else ("Return to Camp Cretacea." if town!="rimwatch_camp" else "%d %s. %s will challenge you next."%[value("wins"),"win" if value("wins")==1 else "wins",who])
		return [["defend","Defend title",msg],["rule",rule,"E cycles a full team, a short challenger roster or a level 50 exhibition. Your team keeps its learned moves."],["weather","Sky / "+sky,"Set the stadium weather for the next defence."]]
	if p=="matches":
		for bout in value("bouts",[]):
			rows.append(["replay",bout.label,"%s • %s moves. Best hit %s. Press E to replay the recorded attacks."%[bout.result,bout.moves.size(),bout.high],bout])
		if not rows:rows.append(["empty","No recordings","Finish a battle with a trainer to start a record."])
		return rows
	var group=Atlas.SPANS if p=="crossings" else Atlas.TOWNS if p=="districts" else (Atlas.ODD if p=="afterhours" else Atlas.MAINLAND)
	if p=="postline":group=Atlas.SIGNAL
	if p=="requests":group=Atlas.REQUESTS
	for id in group:
		var condition=lock(id,town)
		var label=("+ " if done(id) else ("> " if not condition else ""))+SITES[id][0]
		var row=[id,label,Trails.town(SITES[id][1])+"\n"+(condition if condition else goal(id))]
		if p=="requests":
			var prize: Array = Atlas.PAY[id]
			var needs := str({"crumb":"Water partner","negative":"Fused partner","meter":"Lv.22 duel","names":"Lv.74 duel"}.get(id,""))
			row[2] += "\n" + (("Bring a " + needs + ". ") if id in ["crumb","negative"] else (needs + ". " if needs else "")) + ("%d %s" % [prize[1],prize[2]] if not done(id) else "Paid ✓")
		if p!="postline" and not condition and not done(id):rows.push_front(row)
		else:rows.append(row)
	return rows
