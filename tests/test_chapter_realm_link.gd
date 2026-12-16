extends SceneTree
## Synthetic boundary coverage; earned UI navigation is recorded separately.
const A=preload("res://scripts/adventure_pages.gd")
var checks=0
var failures=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
 checks+=1
 if not ok:failures+=1;printerr("FAIL "+label)
func run():
 var h=load("res://main.tscn").instantiate()
 h.state.save_path="user://realm_link_%d.json"%OS.get_process_id()
 root.add_child(h);await process_frame;h.set_process(false)
 h.state.realm=1;h.state.stage_clears={"bamboo_pass":1,"creek_bridge":1};h.state.arrival_seen=true
 h.drawer_name="wardrobe";h.wardrobe_tab="expedition";h.set_meta("ink_stage_id","cloud_slope");h.set_meta("ink_stage_page",0)
 var chosen=A.selected_chapter(h)
 check(A._needs_realm_link(h,chosen,{}),"only realm missing offers navigation")
 for field in ["active","paused"]:
  check(not A._needs_realm_link(h,chosen,{field:true}),"preserve "+field+" route")
 h.encounter_active=true;check(not A._needs_realm_link(h,chosen,{}),"live encounter guarded");h.encounter_active=false
 h.state.stage_clears.erase("creek_bridge");check(not A._needs_realm_link(h,chosen,{}),"missing prerequisite retains old link")
 h.state.stage_clears.creek_bridge=1
 var exempt=chosen.duplicate();exempt.unlocked=true
 check(not A._needs_realm_link(h,exempt,{}),"unlocked legacy row never redirected")
 h.state.realm=3;check(not A._needs_realm_link(h,chosen,{}),"sufficient realm retains old link");h.state.realm=1
 h.state.qi=0;h.state.herbs=0
 check(A._needs_realm_link(h,chosen,{}),"may inspect costs without resources")
 h._refresh_drawer();await process_frame
 check(h.buttons.has("expedition_realm") and not h.buttons.has("expedition_meridian"),"context link replaces same slot")
 var generation=h.drawer_generation
 var before=h.state._snapshot();before.erase("saved_at")
 for mode in ["stale","wrong_chapter","closing","update","other_tab"]:
  h.closing=mode=="closing";h.set_meta("update_transaction",mode=="update")
  h.wardrobe_tab="equipment" if mode=="other_tab" else "expedition"
  A._open_realm_link(h,"bamboo_pass" if mode=="wrong_chapter" else "cloud_slope",generation-1 if mode=="stale" else generation)
  check(h.drawer_name=="wardrobe","reject "+mode)
 h.closing=false;h.set_meta("update_transaction",false);h.wardrobe_tab="expedition"
 h.state.realm=3;A._open_realm_link(h,"cloud_slope",generation)
 check(h.drawer_name=="wardrobe","click rechecks changed realm");h.state.realm=1
 h.encounter_active=true;A._open_realm_link(h,"cloud_slope",generation)
 check(h.drawer_name=="wardrobe","click rechecks newly started encounter");h.encounter_active=false
 h.practice_session=RefCounted.new();A._open_realm_link(h,"cloud_slope",generation)
 check(h.drawer_name=="wardrobe","trial session blocks navigation");h.practice_session=null
 h.set_meta("ink_journal_tab","ending")
 A._open_realm_link(h,"cloud_slope",generation)
 check(h.drawer_name=="practice" and h.get_meta("ink_journal_tab")=="practice","explicit practice destination overrides previous journal tab")
 check(h.buttons.has("breakthrough") and h.buttons.breakthrough.disabled,"actual unavailable cost action remains disabled")
 check(h.get_meta("ink_stage_id")=="cloud_slope" and h.get_meta("ink_stage_page")==0,"retain chosen chapter/page")
 var after=h.state._snapshot();after.erase("saved_at")
 check(before==after,"navigation preserves resources realm RNG rewards and checkpoint")
 h._toggle_drawer("wardrobe");await process_frame
 check(h.wardrobe_tab=="expedition" and A.selected_chapter(h).id=="cloud_slope","return retains original chapter")
 check(not h.encounter_active and h.buttons.depart_stage.disabled,"return does not depart")
 check(A.SERIF.get_string_size("修行突破 ↗",HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<=103,"label fits existing slot")
 h.queue_free();await process_frame;await process_frame
 print("Chapter realm link: %d checks, %d failures"%[checks,failures]);quit(0 if failures==0 else 1)
