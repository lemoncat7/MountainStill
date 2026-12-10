extends SceneTree
## Explicit short boundary fixtures; real earned-save keyboard replay is separate.
const Ink=preload("res://scripts/ink_pages.gd")
var h
var checks:=0
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
 checks+=1
 if not ok:failures+=1;push_error(label)
func press(id:String):
 var b=h.buttons.get(id)
 check(is_instance_valid(b) and not b.disabled,"enabled control "+id)
 if is_instance_valid(b) and not b.disabled:b.pressed.emit()
func advance(seconds:float):
 h.state.settings.paused=false
 h.state.step(seconds)
 h.state.settings.paused=true
 h._refresh_drawer()
func snapshot()->Dictionary:
 var s:Dictionary=h.state._snapshot().duplicate(true);s.erase("saved_at");return s
func run():
 h=load("res://main.tscn").instantiate();h.state.save_path="user://alchemy-browse-fixture.json";root.add_child(h);await process_frame
 h.set_process(false);h.paused=true;h.state.realm=1;h.state.herbs=50;h.state.dew=20
 h._toggle_drawer("alchemy");await create_timer(.5).timeout
 press("recipe_spring");press("start_brew")
 advance(5.0/h.state.brew_multiplier())
 h._save_loadout()
 var before:Dictionary=snapshot();var disk:String=FileAccess.get_file_as_string(h.state.save_path)
 for id in ["qi","clarity","spring","qi"]:
  press("recipe_"+id)
  check(str(Ink._recipe_selected(h).id)==id,"preview selects "+id)
  check(snapshot()==before,"preview preserves entire state "+id)
  check(FileAccess.get_file_as_string(h.state.save_path)==disk,"preview does not write save "+id)
  if id=="clarity":check(h.buttons.start_brew.disabled,"locked preview cannot brew")
 check(h.state.recipe=="spring" and is_equal_approx(h.state._brew_clock,5.0),"original furnace remains at five seconds")
 press("start_brew")
 check(h.state.recipe=="qi" and is_equal_approx(h.state.brew_progresses.spring,5.0),"explicit switch preserves prior formula progress")
 check(h.state.herbs==50 and h.state.dew==20,"switch consumes no ingredients")
 advance(20.0/h.state.brew_multiplier())
 check(h.state.pill_stocks.qi==1 and h.state.herbs==47 and h.state.dew==19,"explicit qi furnace produces and charges only qi formula")
 press("recipe_spring");press("start_brew")
 check(is_equal_approx(h.state._brew_clock,5.0),"explicit return resumes saved spring progress")
 advance(24.75/h.state.brew_multiplier())
 before=snapshot();press("recipe_qi")
 check(snapshot()==before,"last quarter-second browse preserves furnace")
 advance(.25/h.state.brew_multiplier())
 check(h.state.pill_stocks.spring==1 and h.state.herbs==42 and h.state.dew==17,"boundary completion remains original spring formula")
 check(h.state.pill_stocks.qi==1,"browse never creates qi pill")
 press("use_pill")
 check(h.state.pill_stocks.qi==0 and h.state.pill_stocks.spring==1 and h.state.recipe=="spring","explicit use targets browsed pill without switching furnace")
 h.state.herbs=0;before=snapshot();press("recipe_clarity")
 check(snapshot()==before,"blocked furnace browse remains nonmutating")
 h.state.herbs=50;h.state.pill_stocks.spring=h.state.MAX_RESOURCE
 before=snapshot();press("recipe_qi")
 check(snapshot()==before,"full pill stock browse remains nonmutating")
 h._close_drawer();await create_timer(.5).timeout;h.queue_free();await process_frame;await process_frame
 print("ALCHEMY_BROWSE_FIXTURE checks=",checks," failures=",failures);quit(1 if failures else 0)
