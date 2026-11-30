extends SceneTree
## Pending-reward/capacity fixtures, activated through real keyboard GUI input.
## This checks selection state, not rendered or native-platform appearance.
var h
var checks:=0
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures+=1;printerr("FAIL: "+label)
func tap(key:Key):
	for down in [true,false]:
		var event=InputEventKey.new();event.keycode=key;event.pressed=down
		root.push_input(event,true);await process_frame
func press(key:String):
	var b=h.buttons.get(key)
	check(is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled,"available button "+key)
	if not is_instance_valid(b):return
	b.grab_focus();await tap(KEY_ENTER);await create_timer(.9).timeout
func run():
	for full in [false,true]:
		h=load("res://main.tscn").instantiate();h.state.save_path="user://deferred_reward_%d_%s.json"%[OS.get_process_id(),str(full)]
		root.add_child(h);await process_frame
		h.state.new_game();h.state.settings.paused=true;h.paused=true;h.state.arrival_seen=true
		for i in range(100 if full else 4):h.state.gear.add_item_spec({"template_id":"chest_blue","rarity":"common","level":1})
		h.state.stage_clears.bamboo_pass=1 # Persisted pending first-clear fixture.
		h.selected_item=int(h.state.inventory[0].id);h.selected_slot="chest";h.inventory_page=0
		var old_selection:int=h.selected_item
		var equipped:Dictionary=h.state.equipped.duplicate(true)
		await tap(KEY_I);await create_timer(.7).timeout
		await press("wardrobe_expedition");await press("stage_bamboo_pass");await press("chapter_reward")
		if full:
			check(h.drawer_name=="capacity" and h.selected_item==old_selection and h.inventory_page==0,"failed claim does not move selection")
			# Free one slot in fixture; existing capacity-flow test covers actual salvage confirmation.
			h.state.gear.remove_item(int(h.state.inventory[-1].id));h._refresh_drawer();await create_timer(.7).timeout
			await press("capacity_retry")
		var gift:Dictionary=h.state.inventory[-1]
		check(gift.template_id=="weapon_sword","actual first-clear sword appended")
		check(h.selected_item==int(gift.id) and h.selected_slot=="weapon","new deferred sword selected")
		check(h.inventory_page==(h.state.inventory.size()-1)/3,"selected reward page located")
		check(h.state.equipped==equipped,"claim never auto-equips")
		check(h.drawer_name=="wardrobe" and h.wardrobe_tab=="expedition","claim stays on original chapter")
		await press("expedition_gear")
		check(h.wardrobe_tab=="equipment" and h.selected_item==int(gift.id),"equipment link keeps new reward selected")
		check(not h.buttons.equip_selected.disabled,"new reward is ready for explicit equip")
		var before:Dictionary=h.state.gear.to_dict().duplicate(true)
		var repeated:Dictionary=h.state.claim_chapter_reward("bamboo_pass")
		check(not bool(repeated.get("ok",false)) and h.state.gear.to_dict()==before,"repeat claim adds nothing")
		await press("equip_selected")
		check(int(h.state.equipped.get("weapon",-1))==int(gift.id),"only explicit equip wears reward")
		h.queue_free();await process_frame
	print("Deferred chapter selection: %d checks, %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)
