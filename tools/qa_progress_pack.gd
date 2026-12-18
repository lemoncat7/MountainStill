extends SceneTree
func _initialize():
 var p=PCKPacker.new();assert(p.pck_start(OS.get_environment('MOUNTAIN_QA_ROOT')+'/harness.pck')==OK)
 for n in ['project.godot','harness.tscn','harness.gd']:assert(p.add_file('res://'+n,OS.get_environment('MOUNTAIN_QA_ROOT')+'/harness-src/'+n)==OK)
 assert(p.add_file("res://.godot/global_script_class_cache.cfg",OS.get_environment("MOUNTAIN_QA_ROOT")+"/harness-src/global_script_class_cache.cfg")==OK)
 assert(p.flush()==OK);quit()
