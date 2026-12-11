extends SceneTree
## Boundary fixtures: live presentation values must not replace book controls.
const Ink=preload("res://scripts/ink_pages.gd")
var h
var checks:=0
var failures:=0
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize():call_deferred("run")
func run():
	h=load("res://main.tscn").instantiate()
	h.state.save_path="user://drawer_refresh_%d.json"%OS.get_process_id()
	root.add_child(h);await process_frame;h.set_process(false);h.demo=true
	h.state.new_game();h.state.auto_advance=false;h.paused=false;h.state.settings.paused=false
	var run_id:int=h.state.start_stage().run_id
	var original:Dictionary=h.state.stage_status()
	var signature:String=Ink._stage_control_signature(original)
	var changed:Dictionary=original.duplicate(true)
	changed.battle_resources.qi=1.25;changed.battle_resources.cooldowns={"mist":1.75}
	check(Ink._stage_control_signature(changed)==signature,"Qi and cooldown do not rebuild controls")
	check(original==h.state.stage_status(),"Projection never mutates live state")
	for field in ["active","paused","failed","opportunity_pending","corpse_pending","retry_available"]:
		changed=original.duplicate(true);changed[field]=not bool(changed[field])
		check(Ink._stage_control_signature(changed)!=signature,"Discrete gate retained: "+field)
	for field in ["id","run_id","kills","travel_checkpoint","locked_reason"]:
		changed=original.duplicate(true);changed[field]="changed"
		check(Ink._stage_control_signature(changed)!=signature,"Identity/checkpoint retained: "+field)
	h.state.begin_stage_corpse(run_id,0)
	original=h.state.stage_status();signature=Ink._stage_control_signature(original)
	h.state.advance_stage_search(run_id,0,.5)
	check(Ink._stage_control_signature(h.state.stage_status())==signature,"Search time advances without control rebuild")
	check(h.state.stage_corpse_status().search_progress>0.0,"Live search progress remains available to draw")
	for field in ["search_ready","search_required","monster_index","run_id","rewards"]:
		changed=original.duplicate(true);changed.corpse[field]="changed"
		check(Ink._stage_control_signature(changed)!=signature,"Corpse control data retained: "+field)
	h.state.advance_stage_search(run_id,0,1.5)
	check(Ink._stage_control_signature(h.state.stage_status())!=signature,"Search completion changes signature")
	signature=Ink._stage_control_signature(h.state.stage_status())
	check(h.state.complete_stage_search(run_id,0).ok,"Real search reward transaction succeeds")
	check(Ink._stage_control_signature(h.state.stage_status())!=signature,"Claim and next enemy change signature")
	h.wardrobe_tab="expedition";h._toggle_drawer("wardrobe");h._refresh_drawer()
	await create_timer(.9).timeout;h._sync_drawer_visuals()
	var button=h.buttons.stage_bamboo_pass;button.grab_focus();await process_frame
	var stable:String=Ink.state_signature(h)
	for index in range(30):
		h.state.update_stage_battle_resources(run_id,{"qi":float(index)/10.0,"cooldowns":{}})
		if Ink.state_signature(h)!=h.panel_last_values:h._refresh_drawer()
	check(h.buttons.stage_bamboo_pass==button,"Continuous resource updates preserve actual button instance")
	check(root.gui_get_focus_owner()==button,"Continuous resource updates preserve keyboard focus")
	check(Ink.state_signature(h)==stable,"All nonresource controls remain stable")
	h.paused=true
	check(Ink.state_signature(h)!=stable,"Global pause is distinct from retained route pause")
	h._refresh_drawer();check(h.buttons.depart_stage.disabled,"Paused departure is disabled")
	h.paused=false;h._refresh_drawer();check(not h.buttons.depart_stage.disabled,"Resume restores departure")
	h.encounter_active=true;h.encounter_run_id=run_id;h.encounter_phase="travel";h._refresh_drawer()
	stable=Ink.state_signature(h);h.set_meta("update_transaction",true)
	check(Ink.state_signature(h)!=stable,"Retreat eligibility changes refresh controls")
	h._refresh_drawer();check(h.buttons.depart_stage.disabled,"Transaction blocks retreat control")
	h.set_meta("update_transaction",false);h.encounter_phase="fight"
	check(Ink.state_signature(h)!=stable,"Fight boundary preserves live loadout gate")
	var path:String=h.state.save_path
	h.queue_free();await process_frame;await process_frame
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix):DirAccess.remove_absolute(path+suffix)
	print("Drawer refresh signature: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
