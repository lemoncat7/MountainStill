extends Node
# Runs under unmodified official Linux export template; not native platform QA.
var game
var boot
var case_dir=OS.get_environment("MOUNTAIN_QA_CASE")
var phase=0
var config:Dictionary
var checks=[]
func read_json(path):return JSON.parse_string(FileAccess.get_file_as_string(path))
func write_json(path,value):
 var f=FileAccess.open(path,FileAccess.WRITE);f.store_string(JSON.stringify(value));f.close()
func expect(value:bool,label:String):
 if not value:printerr("PROGRESS_FAIL ",label);write_json(case_dir+"/failure.json",{"phase":phase,"label":label});get_tree().quit(2);assert(value,label)
 checks.append(label)
func snap():
 var d=JSON.parse_string(JSON.stringify(game.state._snapshot()));d.erase("saved_at");return d
func tap(key, viewport=null):
 var w=get_tree().root if viewport==null else viewport
 if w is Window and w.is_embedded():w=get_tree().root
 var native=DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,w.get_window_id())
 var names={KEY_ENTER:"Return",KEY_HOME:"Home",KEY_END:"End",KEY_ESCAPE:"Escape",KEY_DOWN:"Down",KEY_M:"m",KEY_I:"i",KEY_SPACE:"space"}
 expect(OS.execute("python3",[OS.get_environment("MOUNTAIN_QA_KEY_HELPER"),str(native),names[key]])==0,"X11 keyboard input delivered")
 await get_tree().create_timer(.9).timeout

func send_exit(b):
 b.grab_focus()
 var w=b.get_window()
 if w.is_embedded():w=get_tree().root
 var native=DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,w.get_window_id())
 expect(OS.execute("python3",[OS.get_environment("MOUNTAIN_QA_KEY_HELPER"),str(native),"Return"])==0,"terminal keyboard confirmation")
func click(b):
 expect(is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled,"visible enabled action")
 b.grab_focus();await tap(KEY_ENTER,b.get_viewport())

func open_panel():
 await tap(KEY_M);await click(game.buttons.updates);await get_tree().process_frame
 expect(game.update_panel.visible,"manual mountain > version update entry")
 await RenderingServer.frame_post_draw
 get_tree().root.get_texture().get_image().save_png(case_dir+"/panel-%d.png"%phase)
func finish():
 write_json(case_dir+"/phase-%d.json"%phase,{"phase":phase,"version":boot.store.current_version(),"builtin":boot.store.BUILTIN_VERSION,"snapshot":snap(),"checks":checks,"pid":OS.get_process_id()})
 if is_instance_valid(game.update_panel):game.update_panel.hide()
 if not game.drawer_name.is_empty():await tap(KEY_ESCAPE)
 await tap(KEY_M);send_exit(game.buttons.quit)
func _ready():run.call_deferred()
func run():
 config=read_json(case_dir+"/config.json")
 phase=int(read_json(case_dir+"/phase.json"))
 print("QA_PROCESS phase=",phase," pid=",OS.get_process_id()," audio_setting=",ProjectSettings.get_setting("audio/driver/driver"))
 write_json(case_dir+"/started-%d.json"%phase,{"pid":OS.get_process_id(),"audio_setting":ProjectSettings.get_setting("audio/driver/driver")})
 expect(not OS.has_feature("editor"),"actual export-template lifecycle, no editor apply bypass")
 if phase==3 and FileAccess.file_exists(case_dir+"/snapshot-files.json"):
  var saved=read_json(case_dir+"/snapshot-files.json")
  for suffix in ["", ".bak"]:
   if saved.files.get(suffix,false):expect(FileAccess.get_sha256("user://cultivation_save.json"+suffix)==FileAccess.get_sha256("user://updates/"+saved.prefix+suffix),"rollback restores raw save snapshot "+suffix)
 expect(ProjectSettings.load_resource_pack(config.base_pack,true),"mount unchanged public installed payload")
 AudioServer.set_bus_layout(load("res://default_bus_layout.tres"))
 var adapter=load(OS.get_environment("MOUNTAIN_QA_TRANSPORT"))
 get_tree().root.child_entered_tree.connect(func(n):
  if n.name=="UpdateService":n.set_script(adapter)
  elif phase==1 and config.get("fail_boot",false) and n.get_script()!=null and n.get_script().resource_path=="res://scripts/cultivation.gd":
   var journal=read_json("user://updates/booting.json")
   expect(journal.phase=="launching","actual bootstrap entered launching before interruption")
   write_json(case_dir+"/snapshot-files.json",boot.store._read("previous.json").snapshot)
   write_json(case_dir+"/crash.json",{"pid":OS.get_process_id(),"journal":journal})
   OS.kill(OS.get_process_id()))
 boot=load("res://scripts/update_bootstrap.gd").new();boot.store.platform=OS.get_environment("MOUNTAIN_QA_PLATFORM");add_child(boot)
 for i in range(200):
  await get_tree().process_frame
  if get_tree().root.get_meta("update_gameplay_ready",false) and not FileAccess.file_exists("user://updates/booting.json"):break
 game=get_tree().current_scene
 expect(is_instance_valid(game) and get_tree().root.get_meta("update_gameplay_ready",false),"production gameplay healthy")
 expect(boot.store.error.is_empty(),"bootstrap no error")
 expect(boot.store.BUILTIN_VERSION==config.get("builtin",config.old_version),"installed bootstrap identity")
 if config.get("new_install",false) and not game.paused:await tap(KEY_SPACE)
 expect(game.paused,"saved or explicitly requested pause preserved")
 if config.get("new_install",false):expect(game.state.realm==0,"new installation starts at initial realm")
 if phase in [4,5]:
  expect(boot.store.current_version()==config.target and boot.store.BUILTIN_VERSION==config.target,"full final installation identity")
  expect(not FileAccess.file_exists("user://updates/active.json"),"fresh installation needs no update pointer")
  if phase==4:write_json(case_dir+"/baseline.json",snap())
  else:expect(snap()==read_json(case_dir+"/baseline.json"),"full package second startup preserves progress")
  await finish();return
 if phase==0:
  expect(boot.store.current_version()==config.old_version,"expected old gameplay version")
  write_json(case_dir+"/baseline.json",snap())
  await open_panel()
  var p=game.update_panel
  for idx in ([0] if OS.get_environment("MOUNTAIN_QA_STABLE_ONLY")=="1" else [0,1]):
   if idx==1:
    await click(p.selector)
    await tap(KEY_DOWN,p.selector.get_popup())
    await tap(KEY_ENTER,p.selector.get_popup())
   expect(p.service.channel==("stable" if idx==0 else "testing"),"keyboard channel selection")
   await click(p.check_button)
   for i in range(30):await get_tree().process_frame
   print("SELECTION ",p.service.channel," ",p.service.status," ",p.service.candidate)
   if idx==0 and "-" in str(config.target):
    expect(p.service.candidate.is_empty(),"stable excludes actual baseline prerelease")
   else:expect(p.service.candidate.get("version")==config.target,"channel chooses expected target with test8 listed")
   expect(p.store.current_version()==config.old_version,"checking does not activate")
  await click(p.download_button)
  for i in range(30):await get_tree().process_frame
  if OS.get_environment("MOUNTAIN_QA_CORRUPT")=="1":
   expect(p.store.pending().is_empty(),"corrupt download rejected")
   expect(snap()==read_json(case_dir+"/baseline.json"),"failed download retains progress")
   await finish();return
  expect(p.store.pending().get("version")==config.target,"real bytes staged by production service")
  expect(snap()==read_json(case_dir+"/baseline.json"),"check and download preserve all game state")
  await click(p.apply_button)
  expect(p.confirmation.visible and p.store.current_version()==config.old_version,"explicit confirmation before activation")
  write_json(case_dir+"/phase-0.json",{"checks":checks,"pid":OS.get_process_id()})
  write_json(case_dir+"/phase.json",1)
  send_exit(p.confirmation.get_ok_button())
 elif phase in [1,2]:
  expect(boot.store.current_version()==config.target,"final mounted after independent process restart")
  expect(snap()==read_json(case_dir+"/baseline.json"),"complete saved state preserved including equipped and pending/claimed rewards")
  expect(not FileAccess.file_exists("user://updates/booting.json"),"health committed")
  if phase==1:await finish();return
  # A real reward decision makes rollback distinguish old/new progress.
  await tap(KEY_I);await click(game.buttons.wardrobe_expedition);await click(game.buttons.expedition_opportunity);await click(game.buttons.opportunity_gather_gift)
  expect(game.state.opportunity_status().is_empty(),"post-update reward actually claimed")
  var newer=snap();var baseline=read_json(case_dir+"/baseline.json")
  expect(newer.herbs==baseline.herbs+4 and newer.dew==baseline.dew+8,"legitimate distinguishable newer progress")
  write_json(case_dir+"/newer.json",newer)
  await tap(KEY_ESCAPE)
  await open_panel();var p=game.update_panel
  await click(p.rollback_button)
  expect(p.confirmation.visible,"manual rollback confirmation")
  var previous=boot.store._read("previous.json")
  write_json(case_dir+"/snapshot-files.json",previous.snapshot)
  write_json(case_dir+"/phase-2.json",{"checks":checks,"pid":OS.get_process_id()})
  write_json(case_dir+"/phase.json",3)
  send_exit(p.confirmation.get_ok_button())
 else:
  expect(boot.store.current_version()==config.old_version,"rollback restores original gameplay version")
  expect(snap()==read_json(case_dir+"/baseline.json"),"rollback restores complete pre-update progress")
  if FileAccess.file_exists(case_dir+"/newer.json"):
   var found=false
   for n in DirAccess.get_files_at("user://updates"):
    if n.begins_with("recovered-newer-") and not n.ends_with(".bak"):
     var d=read_json("user://updates/"+n);d.erase("saved_at")
     if d==read_json(case_dir+"/newer.json"):found=true
   expect(found,"newer claimed progress retained in recovery copy")
  await finish()
