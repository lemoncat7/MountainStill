extends SceneTree
## Presentation boundaries use synthetic checkpoints, not earned play evidence.
const Adventure=preload("res://scripts/adventure_pages.gd")
var failures:=0
var checks:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures+=1;printerr("FAIL: "+label)
func run():
	var scene=load("res://main.tscn").instantiate()
	scene.state.save_path="user://resume_action_%d.json"%OS.get_process_id()
	root.add_child(scene);await process_frame;scene.set_process(false)
	var snapshot:Dictionary=scene.state._snapshot()
	var rows:Array=[]
	for id in scene.state.Content.CHAPTER_ORDER:
		var monsters:Array=scene.state.Content.STAGES[id].monsters
		for i in range(monsters.size()):
			var status={"kills":i,"next_monster":monsters[i]}
			var before:Dictionary=status.duplicate(true)
			var action:Dictionary=Adventure._resume_action(status)
			check(action.label=="出发 · 第 %d 位守灵"%(i+1),"explicit next uncompleted enemy "+str(id))
			check(str(action.next).contains(str(monsters[i].name)),"actual enemy name "+str(id))
			check(status==before,"description does not mutate checkpoint")
			rows.append(action)
	var corpse=Adventure._resume_action({"kills":3,"corpse_pending":true,"opportunity_pending":true})
	check(corpse.label=="出发 · 继续搜寻" and str(corpse.next).contains("保留原搜寻进度"),"earned corpse takes precedence even after final enemy")
	rows.append(corpse)
	var choice=Adventure._resume_action({"kills":2,"opportunity_pending":true})
	check(choice.label=="出发 · 回应机缘" and str(choice.next).contains("亲手择取"),"choice remains manual before boss")
	rows.append(choice)
	var font=Adventure.SERIF
	for action in rows:
		check(font.get_string_size(action.label,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<=186,"action fits existing button")
		check(font.get_string_size(action.next,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x<=371,"next action fits existing footer")
	check(font.get_string_size("查看原程 · 不出发",HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<=186,"navigation-only label fits")
	var after:Dictionary=scene.state._snapshot();snapshot.erase("saved_at");after.erase("saved_at")
	check(snapshot==after,"all descriptions preserve save and RNG")
	scene.queue_free();await process_frame;await process_frame
	print("Resume action UI: %d checks, %d failures"%[checks,failures]);quit(0 if failures==0 else 1)
