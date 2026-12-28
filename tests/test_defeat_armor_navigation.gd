extends SceneTree
## Synthetic boundary fixtures; player-entry evidence uses the real defeat save separately.
const Pages = preload("res://scripts/adventure_pages.gd")
var scene
var checks := 0
var failures := 0
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures+=1;printerr("FAIL: "+label)
func press(key:String):
	var b=scene.buttons.get(key)
	check(is_instance_valid(b) and not b.disabled,"enabled "+key)
	if is_instance_valid(b) and not b.disabled:b.pressed.emit()
func route():
	scene.wardrobe_tab="expedition"
	if scene.drawer_name!="wardrobe":scene._toggle_drawer("wardrobe")
	else:scene._refresh_drawer()
func snapshot()->Dictionary:
	var data:Dictionary=scene.state._snapshot().duplicate(true)
	data.erase("saved_at") # Wall-clock serialization timestamp, not gameplay state.
	return data
func run():
	scene=load("res://main.tscn").instantiate()
	scene.state.save_path="user://defeat_navigation_%d.json"%OS.get_process_id()
	root.add_child(scene);await process_frame
	scene.state.new_game();scene.paused=true;scene.state.settings.paused=true
	var boots:int=scene.state.gear.add_item_spec({"template_id":"feet_boots","rarity":"rare","level":6}).item.id
	var crown:int=scene.state.gear.add_item_spec({"template_id":"head_crown","rarity":"rare","level":12}).item.id
	route()
	check(scene.buttons.expedition_gear.text=="整理衣冠 ↗","normal route retains generic entry")
	scene.state.stage_run={"id":"bamboo_pass","kills":1,"failed":true,"run_id":1,"travel_checkpoint":1}
	route()
	check(scene.buttons.expedition_gear.text=="空位防具 ↗","defeat reveals owned empty-slot armor")
	# Detached controls must not navigate after the page or transaction changes.
	var original_selected=scene.selected_item
	var generation:int=scene.drawer_generation
	for guard in ["page","closed","generation","closing","update","practice"]:
		if guard=="page":scene.wardrobe_tab="equipment"
		if guard=="closed":scene.drawer_name=""
		if guard=="generation":scene.drawer_generation+=1
		if guard=="closing":scene.closing=true
		if guard=="update":scene.set_meta("update_transaction",true)
		if guard=="practice":scene.practice_session=RefCounted.new()
		Pages._open_defeat_armor(scene,boots,generation)
		check(scene.selected_item==original_selected,"stale callback rejects "+guard)
		scene.wardrobe_tab="expedition";scene.drawer_name="wardrobe";scene.drawer_generation=generation
		scene.closing=false;scene.set_meta("update_transaction",false);scene.practice_session=null
	var inventory_copy:Array=scene.state.inventory.duplicate(true)
	scene.state.inventory.reverse()
	Pages._open_defeat_armor(scene,boots,generation)
	check(scene.selected_item==original_selected,"old candidate rejected after inventory reorder")
	scene.state.gear.inventory=inventory_copy.duplicate(true)
	for index in range(scene.state.inventory.size()-1,-1,-1):
		if int(scene.state.inventory[index].id)==boots:scene.state.inventory.remove_at(index)
	Pages._open_defeat_armor(scene,boots,generation)
	check(scene.selected_item==original_selected,"removed candidate rejected")
	scene.state.gear.inventory=inventory_copy.duplicate(true)
	# Empty-slot weapons and zero-defense armor must not be suggested.
	for item in scene.state.inventory:
		if int(item.id)==boots or int(item.id)==crown:item.defense=0
	check(Pages._defeat_armor_candidate(scene,scene.state.stage_status()).is_empty(),"zero defense and non-armor excluded")
	scene.state.gear.inventory=inventory_copy.duplicate(true)
	route()
	# Existing crafting-return navigation takes precedence over the shortcut.
	scene.set_meta("craft_supply_trail",[{"recipe":"training_sword","material":"moss_fiber"}]);route()
	check(scene.buttons.has("craft_supply_return") and not scene.buttons.has("expedition_gear"),"crafting return entry preserved")
	scene.set_meta("craft_supply_trail",[]);route()
	# Candidate remains findable when its inventory position is beyond page one.
	for i in range(4):
		var filler:Dictionary=inventory_copy[0].duplicate(true)
		filler.id=900+i;filler.slot="weapon";filler.defense=99
		scene.state.gear.inventory.push_front(filler)
	route();press("expedition_gear")
	check(scene.inventory_page>=1 and scene.selected_item==boots,"candidate on later page is located")
	press("comparison_back");press("wardrobe_expedition")
	scene.state.gear.inventory=inventory_copy.duplicate(true);route()
	var before=snapshot()
	press("expedition_gear")
	check(scene.wardrobe_tab=="equipment" and scene.InkPages.EquipmentComparison.is_open(scene),"existing comparison reused")
	check(scene.selected_item==boots,"inventory order deterministic, no best-build score")
	var quote:Dictionary=scene.get_meta("equipment_comparison_quote",{})
	check(bool(quote.get("ok",false)) and quote.equipped_item.is_empty(),"real quote against empty slot")
	check(quote.after.defense>quote.before.defense,"real defense difference shown")
	check(snapshot()==before,"opening comparison changes no game state")
	press("comparison_back");press("wardrobe_expedition")
	check(snapshot()==before,"cancel and return preserve resources RNG checkpoint gear")
	check(not scene.encounter_active,"return does not depart")
	var stale=scene.buttons.expedition_gear
	scene.encounter_active=true;stale.pressed.emit()
	check(scene.wardrobe_tab=="expedition","stale click blocked after combat begins")
	scene.encounter_active=false;route();stale=scene.buttons.expedition_gear
	scene.state.equip_item(boots);var filled=snapshot()
	stale.pressed.emit()
	check(scene.wardrobe_tab=="expedition" and snapshot()==filled,"stale item rechecked after slot filled")
	route();press("expedition_gear")
	check(scene.selected_item==crown,"next empty armor available after explicit equip")
	press("comparison_equip")
	check(scene.state.gear.equipped_item("head").id==crown,"only explicit existing equip button equips")
	press("comparison_back");press("wardrobe_expedition")
	check(scene.buttons.expedition_gear.text=="整理衣冠 ↗","no eligible empty slot retains generic entry")
	scene.state.unequip_slot("feet");scene.state.stage_run.failed=false;route()
	check(scene.buttons.expedition_gear.text=="整理衣冠 ↗","ordinary retreat is not defeat advice")
	scene.state.stage_run.failed=true;scene.encounter_active=true;route()
	check(scene.buttons.expedition_gear.text=="整理衣冠 ↗","live encounter retains generic read-only navigation")
	scene.encounter_active=false
	scene.queue_free();await process_frame
	print("Defeat armor navigation: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
