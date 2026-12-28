extends RefCounted
## Finite, player-started expeditions and branched meridians, on ink paper.
const SERIF=preload("res://assets/fonts/NotoSerifCJK-Regular.ttc")
const INK=Color("343b32")
const FADED=Color("707365")
const RED=Color("a44434")
const JADE=Color("6e876b")

static func txt(h,t:String,p:Vector2,s:int,a:float,c:Color=INK):
	h._text(t,p,s,Color(c,a),SERIF)
static func rule(h,p:Vector2,q:Vector2,a:float):h.draw_line(p,q,Color(FADED,a*.28),1.0,true)
static func wrapped(h,t:String,p:Vector2,w:float,s:int,a:float,c:Color=FADED,n:int=3):h.InkPages._wrap(h,t,p,w,s,a,c,n)
static func button(h,key:String,label:String,r:Rect2,fn:Callable,hint:String="",accent=false,selected=false)->Button:
	return h._qbutton(h.drawer,key,label,r,fn,hint,accent,selected)

const CHAPTERS_PER_PAGE := 3

static func chapter_status(h) -> Dictionary:
	if h.state.has_method("chapter_status"):return h.state.chapter_status()
	var rows:Array=h.state.stage_rows()
	var done:int=0
	for row in rows:
		if int(row.get("clears",0))>0:done+=1
	return {"completed":done,"total":rows.size(),"story_resolved":done==rows.size(),"epilogue_ready":false,"ending_complete":false}

static func selected_chapter(h) -> Dictionary:
	var rows:Array=h.state.stage_rows()
	var selected:String=str(h.get_meta("ink_stage_id",h.state.selected_stage))
	for row in rows:
		if str(row.id)==selected:return row
	for row in rows:
		if bool(row.get("selected",false)):return row
	return rows[0] if not rows.is_empty() else {}

static func _chapter_page(h,rows:Array) -> int:
	var pages:int=maxi(1,ceili(rows.size()/float(CHAPTERS_PER_PAGE)))
	var page:int=clampi(int(h.get_meta("ink_stage_page",0)),0,pages-1)
	h.set_meta("ink_stage_page",page)
	return page

static func _inspect_chapter(h,id:String,rows:Array):
	h.set_meta("ink_stage_id",id);h.set_meta("expedition_view","guide" if str(h.get_meta("expedition_view","route"))=="guide" else "route");h.set_meta("ink_abandon_confirm","")
	for i in range(rows.size()):
		if str(rows[i].id)==id:h.set_meta("ink_stage_page",i/CHAPTERS_PER_PAGE);break
	var status:Dictionary=h.state.stage_status()
	# Browsing must never discard a saved checkpoint or change a live route.
	if not bool(status.get("active",false)) and not bool(status.get("paused",false)):
		if h.state.select_stage(id):h._save_loadout()
	h._refresh_drawer()

static func _chapter_gate(h,row:Dictionary) -> String:
	if not bool(row.get("unlocked",false)):
		var requirements:Array[String]=[]
		var level:int=clampi(int(row.get("unlock_realm",0)),0,h.state.REALM_NAMES.size()-1)
		if h.state.realm<level:requirements.append("需达 "+str(h.state.REALM_NAMES[level]))
		var prerequisite:String=str(row.get("prerequisite",""))
		if not prerequisite.is_empty() and int(h.state.stage_clears.get(prerequisite,0))<=0:
			for previous in h.state.stage_rows():
				if str(previous.id)==prerequisite:requirements.append("先通 "+str(previous.name));break
		if not requirements.is_empty():return " · ".join(requirements)
		return str(row.get("locked_reason","山路尚未开启"))
	return "已通关 · 可重游，首通心意只领一次" if int(row.get("clears",0))>0 else "已可出发 · 亲点后才进入这一章"

static func _chapter_objective(h,chosen:Dictionary,status:Dictionary) -> String:
	# Presentation only. The campaign already resolves the first unfinished
	# chapter and its real gates, including old-route rereads and the epilogue.
	# Never use the authored post-clear prose as a live breakthrough instruction.
	if h.encounter_active or bool(status.get("active",false)) or bool(status.get("paused",false)):
		var prefix:String="行程进行中 · " if h.encounter_active or bool(status.get("active",false)) else ("败退留有余地 · " if bool(status.get("failed",false)) else "上次停在 · ")
		var progress:String="已过 %d / %d 敌"%[int(status.get("kills",0)),int(status.get("total",3))]
		if bool(status.get("corpse_pending",false)):progress="遗物尚未搜取"
		elif bool(status.get("opportunity_pending",false)):progress="机缘待回应"
		return prefix+str(status.get("name",""))+" · "+progress
	# A retained legacy/abandoned-route choice can outlive stage_run. The
	# actual paper offers that choice before the selected chapter's reward.
	var opportunity:Dictionary=h.state.opportunity_status()
	if not opportunity.is_empty():return "机缘待回应 · "+str(opportunity.get("name","山间机缘"))+" · 可亲手择取。"
	if bool(chosen.get("reward_pending",false)):
		return "首通心意待领 · 可亲手收下；容量不足可稍后领取。"
	if not bool(chosen.get("unlocked",false)):return _chapter_gate(h,chosen)
	if int(chosen.get("clears",0))>0:
		return "后续目标 · "+str(chapter_status(h).get("next_objective","这段山路已写入归途，可随心重游。"))
	return "本章目标 · 走过两场交锋，击退守关者。"

static func _resume_action(status:Dictionary) -> Dictionary:
	# Describe the saved checkpoint, without advancing or resolving it.
	if bool(status.get("corpse_pending",false)):
		return {"label":"出发 · 继续搜寻","next":"继续搜取已击退守灵的遗物，保留原搜寻进度。"}
	if bool(status.get("opportunity_pending",false)):
		return {"label":"出发 · 回应机缘","next":"回到待回应的机缘，仍由你亲手择取。"}
	var enemy:Dictionary=status.get("next_monster",{})
	return {"label":"出发 · 第 %d 位守灵"%(int(status.get("kills",0))+1),"next":"续行将面对：%s。"%str(enemy.get("name","下一位守灵"))}

static func _depart(h,expected_run_id:int=-1):
	# Read fresh state at click time: stale controls never overwrite a checkpoint.
	if h.practice_session!=null or h.closing or h.get_meta("update_transaction",false):return
	if not h.is_inside_tree() or h.get_tree().paused:return
	if expected_run_id>=0 and (not h.encounter_active or h.encounter_run_id!=expected_run_id):return
	if h.encounter_active:
		h._retreat_encounter();h._refresh_drawer();return
	if h.paused:return
	var chosen:Dictionary=selected_chapter(h)
	var status:Dictionary=h.state.stage_status()
	if bool(status.get("paused",false)) and str(chosen.get("id",""))!=str(status.get("id","")):
		_inspect_chapter(h,str(status.id),h.state.stage_rows());return
	if not bool(chosen.get("unlocked",false)):
		h._notice(_chapter_gate(h,chosen));return
	if not bool(status.get("paused",false)) and not h.state.select_stage(str(chosen.id)):return
	h._start_encounter()
	if not h.drawer_name.is_empty():h._refresh_drawer()

static func _can_abandon_for_chapter(h,chosen:Dictionary,status:Dictionary) -> bool:
	return not h.encounter_active and bool(status.get("paused",false)) and str(chosen.get("id",""))!=str(status.get("id",""))

static func _abandon_key(h,chosen:Dictionary,status:Dictionary) -> String:
	# Closing the book, changing chapter, or a new run invalidates confirmation.
	return "%d:%s:%d"%[int(status.get("run_id",0)),str(chosen.get("id","")),int(h.drawer_generation)]

static func _abandon_for_chapter(h):
	var status:Dictionary=h.state.stage_status()
	var chosen:Dictionary=selected_chapter(h)
	if not _can_abandon_for_chapter(h,chosen,status):return
	# Earned, unsearched loot has a durable owner. Browsing another chapter
	# offers a return to that body, never a misleading abandonment promise.
	if bool(status.get("corpse_pending",false)):
		_return_to_unsearched_corpse(h,status);return
	var key:String=_abandon_key(h,chosen,status)
	if str(h.get_meta("ink_abandon_confirm",""))!=key:
		h.set_meta("ink_abandon_confirm",key);h._refresh_drawer();return
	var result:Dictionary=h.state.cancel_stage()
	h.set_meta("ink_abandon_confirm","")
	if bool(result.get("ok",false)):
		if str(result.get("reason",""))=="corpse_preserved":
			_return_to_unsearched_corpse(h,status);return
		if bool(chosen.get("unlocked",false)):h.state.select_stage(str(chosen.id))
		h._save_loadout();h._notice("已放下「%s」 · 已得收获保留，未完路段重来。"%str(status.get("name","旧程")))
	h._refresh_drawer()

static func _return_to_unsearched_corpse(h,status:Dictionary):
	_inspect_chapter(h,str(status.get("id",h.state.selected_stage)),h.state.stage_rows())
	h._save_loadout()
	h._notice("遗物尚未搜取 · 回到「%s」继续此程，原有搜寻进度已保留。"%str(status.get("name","旧程")))

static func _chapter_guide(h,chapter:Dictionary)->Dictionary:
	if not h.state.has_method("chapter_field_guide"):return {}
	return h.state.chapter_field_guide(str(chapter.get("id","")))

static func _guide_hint(guide:Dictionary)->String:
	return "守灵 · "+str(guide.get("monster_name",""))+"\n"+str(guide.get("identity",""))+"\n备行 · "+str(guide.get("preparation",""))+"\n山材 · "+str(guide.get("material_name",""))+"\n百工 · "+str(guide.get("crafting_goal",""))

static func _guide_recipe(h):
	var guide:Dictionary=_chapter_guide(h,selected_chapter(h))
	var id:String=str(guide.get("recipe_id",""))
	if id.is_empty():return
	# Navigation only: inspect a recipe without selecting, starting, cancelling
	# or otherwise changing the current expedition/checkpoint.
	var material:String=str(guide.get("material_id",""))
	var quote:Dictionary=h.state.crafting_quote(id)
	if material!="spirit_jade" and material in quote.get("alternatives",[]):
		h.set_meta("craft_material_"+id,material)
	h.wardrobe_tab="bag";h.set_meta("bag_view","craft")
	h.InkPages.inspect_craft(h,id)

static func _open_chapter_enemies(h,id:String,generation:int):
	# A detached/rapidly clicked control must never replace newer navigation.
	if h.drawer_name!="wardrobe" or h.wardrobe_tab!="expedition":return
	if h.drawer_generation!=generation or h.practice_session!=null:return
	if str(selected_chapter(h).get("id",""))!=id:return
	h.InkPages.CombatInsight.open_chapter(h,id)

static func _needs_realm_link(h,chosen:Dictionary,status:Dictionary) -> bool:
	if bool(chosen.get("unlocked",false)):return false
	if h.encounter_active or bool(status.get("active",false)) or bool(status.get("paused",false)):return false
	if h.state.realm>=int(chosen.get("unlock_realm",0)):return false
	var prerequisite:String=str(chosen.get("prerequisite",""))
	return prerequisite.is_empty() or int(h.state.stage_clears.get(prerequisite,0))>0

static func _open_realm_link(h,id:String,generation:int):
	if h.drawer_name!="wardrobe" or h.wardrobe_tab!="expedition" or h.drawer_generation!=generation:return
	if h.practice_session!=null or h.closing or h.get_meta("update_transaction",false):return
	var chosen:Dictionary=selected_chapter(h)
	if str(chosen.get("id",""))!=id or not _needs_realm_link(h,chosen,h.state.stage_status()):return
	h.set_meta("ink_journal_tab","practice");h._toggle_drawer("practice")

## After a defeat, make an already-owned empty-slot armor item discoverable.
## Inventory order is intentional: this is a navigation aid, not a best-build score.
static func _defeat_armor_candidate(h,status:Dictionary) -> Dictionary:
	if h.encounter_active or bool(status.get("active",false)) or not bool(status.get("failed",false)):return {}
	for item in h.state.inventory:
		var slot:String=str(item.get("slot",""))
		if slot not in ["head","chest","legs","feet"] or int(item.get("defense",0))<=0:continue
		if h.state.gear.equipped_item(slot).is_empty():return item
	return {}

static func _open_defeat_armor(h,id:int,generation:int):
	if h.drawer_name!="wardrobe" or h.wardrobe_tab!="expedition" or h.drawer_generation!=generation:return
	if h.closing or h.practice_session!=null or h.get_meta("update_transaction",false):return
	var current:Dictionary=_defeat_armor_candidate(h,h.state.stage_status())
	if int(current.get("id",-1))!=id:return
	if not h.InkPages.select_received_equipment(h,{"item":current}):return
	h.wardrobe_tab="equipment"
	h.InkPages.EquipmentComparison.open(h)

static func build_expedition(h,x:float,y:float):
	var status:Dictionary=h.state.stage_status()
	var rows:Array=h.state.stage_rows()
	var chosen:Dictionary=selected_chapter(h)
	var page:int=_chapter_page(h,rows)
	var pages:int=maxi(1,ceili(rows.size()/float(CHAPTERS_PER_PAGE)))
	for i in range(CHAPTERS_PER_PAGE):
		var index:int=page*CHAPTERS_PER_PAGE+i
		if index>=rows.size():break
		var row:Dictionary=rows[index]
		var id:String=str(row.id)
		var hint:String=str(row.get("summary",row.get("description","")))+"\n"+_chapter_gate(h,row)+"\n首通："+str(row.get("first_clear_reward_text","关底收获")).replace("灵气","功德" if h.state.realm==h.state.MAX_REALM else "灵气")+"\n"+_chapter_objective(h,row,status)+"\n"+str(row.get("rewards",""))
		var b:Button=button(h,"stage_"+id,str(row.name),Rect2(x,y+68+i*43,202,41),func():_inspect_chapter(h,id,h.state.stage_rows()),hint,false,str(chosen.get("id",""))==id)
		b.set_meta("ink_region",true)
	button(h,"stage_prev","‹",Rect2(x,y+203,31,25),func():
		h.set_meta("ink_stage_page",maxi(0,int(h.get_meta("ink_stage_page",0))-1));h.set_meta("ink_abandon_confirm","");h._refresh_drawer(),"前三章").disabled=page<=0
	button(h,"stage_next","›",Rect2(x+171,y+203,31,25),func():
		h.set_meta("ink_stage_page",mini(pages-1,int(h.get_meta("ink_stage_page",0))+1));h.set_meta("ink_abandon_confirm","");h._refresh_drawer(),"后三章").disabled=page>=pages-1
	var label:String="整装出发"
	var hint:String="只出发这一章；两场交锋与守关者，途中机缘不限时。通关后回山，不自动连关。"
	if h.encounter_active:
		label="归山暂歇";hint="归山调息，已过路段与收获都保留。暂停时也可归山，不会恢复修行或交锋。下一次亲点继续，从尚未击退的敌人开始，恢复气血。"
	elif bool(status.get("paused",false)):
		var action:Dictionary=_resume_action(status)
		var original:bool=str(chosen.get("id",""))==str(status.get("id",""))
		label=str(action.label) if original else "查看原程 · 不出发"
		hint=("亲点后出发，"+str(action.next) if original else "只翻到「%s」，不会出发；查看后再亲点出发。"%str(status.get("name","山路")))+"\n已通过 %d / %d 敌；已获奖励不会重复发放。"%[int(status.get("kills",0)),int(status.get("total",3))]
	elif not bool(chosen.get("unlocked",false)):
		label="尚待机缘";hint=_chapter_gate(h,chosen)
	var retreat_run_id:int=h.encounter_run_id if h.encounter_active else -1
	var depart:Button=button(h,"depart_stage",label,Rect2(x,y+237,202,30),func():_depart(h,retreat_run_id),hint,true)
	depart.disabled=not h._can_retreat_encounter() if h.encounter_active else (h.paused or (not bool(status.get("paused",false)) and not bool(chosen.get("unlocked",false))))
	if h.InkPages.CraftSupply.has_return(h):h.InkPages.CraftSupply.build_return(h,Rect2(x+225,y+240,119,27))
	else:
		var armor:Dictionary=_defeat_armor_candidate(h,status)
		if armor.is_empty():
			button(h,"expedition_gear","整理衣冠 ↗",Rect2(x+225,y+240,119,27),func():h.wardrobe_tab="equipment";h._refresh_drawer(),"穿上已拥有的装备，或用草露淬炼旧物")
		else:
			var armor_id:int=int(armor.id)
			var armor_generation:int=h.drawer_generation
			button(h,"expedition_gear","空位防具 ↗",Rect2(x+225,y+240,119,27),func():_open_defeat_armor(h,armor_id,armor_generation),"已有「%s」可填补空着的%s。\n查看当前与候选属性；只打开比较，不自动穿戴或出发。"%[str(armor.name),str(h.InkPages.SLOT_NAMES.get(str(armor.slot),"部位"))])
	if _needs_realm_link(h,chosen,status):
		var realm_chapter:String=str(chosen.id)
		var realm_generation:int=h.drawer_generation
		button(h,"expedition_realm","修行突破 ↗",Rect2(x+354,y+240,119,27),func():_open_realm_link(h,realm_chapter,realm_generation),"查看下一境所需灵气与灵草；仅翻页，不自动突破或出发。\n返回衣冠中的历练，仍可查看这一章。")
	else:
		button(h,"expedition_meridian","疏通经脉 ↗",Rect2(x+354,y+240,119,27),func():h.wardrobe_tab="meridian";h._refresh_drawer(),"有限的永久成长；经脉不阻挡境界突破")
	button(h,"expedition_chest","木箱 · %d"%h.state.chest_count,Rect2(x+483,y+240,121,27),h._open_treasure,"启封现有木箱；不会自动穿戴",true).disabled=h.state.chest_count<=0
	var opportunity:Dictionary=h.state.opportunity_status()
	var guide:Dictionary=_chapter_guide(h,chosen)
	var guide_open:bool=str(h.get_meta("expedition_view","route"))=="guide"
	if not guide.is_empty() and (str(h.get_meta("expedition_view","route"))!="opportunity" or opportunity.is_empty()):
		button(h,"chapter_guide","山路" if guide_open else "备行",Rect2(x+534,y+67,70,26),func():
			h.set_meta("expedition_view","route" if str(h.get_meta("expedition_view","route"))=="guide" else "guide");h._refresh_drawer(),_guide_hint(guide),false,guide_open)
		if guide_open and not str(guide.get("recipe_id","")).is_empty():
			button(h,"chapter_recipe","查看配方 ↗",Rect2(x+403,y+67,123,26),func():_guide_recipe(h),"百工 · "+str(guide.get("crafting_goal",""))+"\n只翻阅配方；不出发、不换路线、不自动制作。")
		elif not guide_open:
			var enemy_chapter:String=str(chosen.get("id",""))
			var generation:int=h.drawer_generation
			var enemy_link:Button=button(h,"chapter_enemies","本章敌情 ↗",Rect2(x+403,y+67,123,26),func():_open_chapter_enemies(h,enemy_chapter,generation),"先看本章守灵与应对提示，再自愿镜中试招。\n仅翻页，不出发；试招无消耗、无奖励。未完历练仍须保留或正常结束。")
			enemy_link.add_theme_font_size_override("font_size",14)
	if _can_abandon_for_chapter(h,chosen,status):
		if bool(status.get("corpse_pending",false)):
			button(h,"abandon_stage","遗物尚未搜取 · 回到「%s」"%str(status.get("name","未完之程")),Rect2(x+225,y+207,379,26),func():_abandon_for_chapter(h),"倒地守灵与搜寻进度保留。先返回原章、亲点继续搜取遗物，再选择另一章；不会重打已击退守灵。",true)
		else:
			var confirming:bool=str(h.get_meta("ink_abandon_confirm",""))==_abandon_key(h,chosen,status)
			button(h,"abandon_stage","确认放下 · 收获保留，未完路段重来" if confirming else "放下「%s」…"%str(status.get("name","未完之程")),Rect2(x+225,y+207,379,26),func():_abandon_for_chapter(h),"放下「%s」的未完路段。已得收获保留，再走此路需从头开始。第一次点击只预览，再确认才放下。"%str(status.get("name","旧程")),confirming)
	elif not opportunity.is_empty():
		button(h,"expedition_opportunity",str(opportunity.get("name","山间机缘"))+" · 回应机缘 ↗",Rect2(x+225,y+207,379,26),func():h.set_meta("expedition_view","opportunity");h._refresh_drawer(),str(opportunity.get("description",""))+"\n这份机缘会一直等待；合书或退出后仍然保留",true)
	elif bool(chosen.get("reward_pending",false)) and h.state.has_method("claim_chapter_reward"):
		button(h,"chapter_reward","收下本章首通心意",Rect2(x+225,y+207,379,26),func():
			var result:Dictionary=h.state.claim_chapter_reward(str(selected_chapter(h).get("id","")))
			if bool(result.get("ok",false)):
				var selected:bool=h.InkPages.select_received_equipment(h,result)
				h._save_loadout();h._notice("首通心意已收入行囊。"+("衣冠页已选中新物，需亲手穿戴。" if selected else ""),"loot");h._refresh_drawer()
			else:h.CapacityPages.open(h,"chapter",{"id":str(selected_chapter(h).get("id",""))},str(result.get("reason",""))),"背包满时保留首通奖励；可以稍后领取",true)
	elif bool(chapter_status(h).get("story_resolved",false)):
		button(h,"chapter_ending","翻阅归山终章 ↗",Rect2(x+225,y+207,379,26),func():h.set_meta("ink_journal_tab","ending");h._toggle_drawer("practice"),"六章之后，回望这一路；归真后可亲手写下结语",true)
	if str(h.get_meta("expedition_view","route"))=="opportunity" and not opportunity.is_empty():
		button(h,"opportunity_back","看山路",Rect2(x+534,y+67,70,26),func():h.set_meta("expedition_view","route");h._refresh_drawer(),"机缘继续保留\n"+str(opportunity.get("description","")))
		for i in range(opportunity.get("choices",[]).size()):
			var choice:Dictionary=opportunity.choices[i]
			var id:String=str(choice.id)
			button(h,"opportunity_"+id,str(choice.get("label",choice.get("name",id)))+" · "+h.InkPages._reward_text(choice.get("rewards",{})).replace("灵气",str(opportunity.get("energy_name","灵气"))),Rect2(x+225,y+153+i*39,379,32),func():
				var result:Dictionary=h.state.choose_opportunity(id)
				if bool(result.get("ok",false)):
					h._save_loadout();h._notice(str(result.get("name","这一段山缘"))+" · "+h.InkPages._reward_text(result.get("rewards",{})).replace("灵气",str(opportunity.get("energy_name","灵气"))),"loot");h.set_meta("expedition_view","route");h._refresh_drawer()
					if h.encounter_phase=="opportunity":h._close_drawer()
				elif str(result.get("reason",""))=="resource_full":h.CapacityPages.open(h,"opportunity",{"id":id,"run_id":int(opportunity.get("run_id",-1)),"stage_id":str(opportunity.get("stage_id",""))},"resource_full"),"本次只能择一；领取一项后，另一项不再保留。\n"+str(choice.get("description",""))+" · "+h.InkPages._reward_text(choice.get("rewards",{})).replace("灵气",str(opportunity.get("energy_name","灵气"))),true)
		if is_instance_valid(h.buttons.get("expedition_opportunity")):h.buttons.expedition_opportunity.visible=false

static func draw_expedition(h,x:float,y:float,a:float):
	var rows:Array=h.state.stage_rows()
	var chosen:Dictionary=selected_chapter(h)
	var page:int=_chapter_page(h,rows)
	var campaign:Dictionary=chapter_status(h)
	rule(h,Vector2(x+210,y+65),Vector2(x+210,y+267),a)
	for i in range(CHAPTERS_PER_PAGE):
		var index:int=page*CHAPTERS_PER_PAGE+i
		if index>=rows.size():break
		var row:Dictionary=rows[index]
		var yy:float=y+68+i*43
		var unlocked:bool=bool(row.get("unlocked",false))
		if str(row.id)==str(chosen.get("id","")):h.draw_line(Vector2(x-4,yy+6),Vector2(x-4,yy+34),Color(RED,a*.8),2,true)
		txt(h,"%02d"%int(row.get("chapter",index+1)),Vector2(x+7,yy+18),11,a,RED if unlocked else FADED)
		txt(h,str(row.name),Vector2(x+33,yy+18),16,a,INK if unlocked else FADED)
		var sub:String="已通 · 首通心意已收" if bool(row.get("first_clear_claimed",false)) else ("已通 · 心意待领" if bool(row.get("reward_pending",false)) else ("可出发 · 两敌一守关" if unlocked else "待启 · 点选查看条件"))
		txt(h,sub,Vector2(x+33,yy+35),10,a,JADE if int(row.get("clears",0))>0 else FADED)
		rule(h,Vector2(x+8,yy+42),Vector2(x+198,yy+42),a*.7)
	h.InkPages._center(h,"山路 %d / %d  ·  已通 %d 章"%[page+1,maxi(1,ceili(rows.size()/float(CHAPTERS_PER_PAGE))),int(campaign.get("completed",0))],Rect2(x+31,y+207,140,17),9,a,FADED)
	var opportunity:Dictionary=h.state.opportunity_status()
	if str(h.get_meta("expedition_view","route"))=="opportunity" and not opportunity.is_empty():
		txt(h,str(opportunity.get("title",opportunity.get("name","山间机缘"))),Vector2(x+230,y+85),22,a)
		wrapped(h,str(opportunity.get("text",opportunity.get("description",""))),Vector2(x+230,y+109),366,11,a,FADED,2)
		txt(h,"择一领取 · 领取后另一项不保留；未选可返回",Vector2(x+232,y+230),10,a,FADED)
		return
	var chapter:int=int(chosen.get("chapter",rows.find(chosen)+1))
	if str(h.get_meta("expedition_view","route"))=="guide":
		var guide:Dictionary=_chapter_guide(h,chosen)
		if not guide.is_empty():
			txt(h,"第 %d / %d 章 · 守灵 / 备行"%[chapter,rows.size()],Vector2(x+230,y+77),10,a,FADED)
			txt(h,h.InkPages._ellipsis(str(guide.get("monster_name","守关者")),254,18),Vector2(x+230,y+104),18,a)
			wrapped(h,str(guide.get("identity","")),Vector2(x+230,y+126),371,10,a,FADED,2)
			wrapped(h,"备行 · "+str(guide.get("preparation","")),Vector2(x+230,y+160),371,10,a,JADE,2)
			wrapped(h,str(guide.get("material_name","山材"))+" → "+str(guide.get("crafting_goal","")),Vector2(x+230,y+196),371,10,a,INK,1)
			return
	txt(h,"第 %d / %d 章"%[chapter,rows.size()],Vector2(x+230,y+77),10,a,FADED)
	txt(h,h.InkPages._ellipsis(str(chosen.get("title",chosen.get("name","青竹关"))),371,22),Vector2(x+230,y+102),22,a)
	var story:String=str(chosen.get("resolution","")) if int(chosen.get("clears",0))>0 else ""
	if story.is_empty():story=str(chosen.get("summary",chosen.get("description","循竹影前行，途经机缘，迎战镇关灵兽。")))
	wrapped(h,story,Vector2(x+230,y+123),371,11,a,FADED,2)
	var status:Dictionary=h.state.stage_status()
	var objective:String=_chapter_objective(h,chosen,status)
	wrapped(h,objective,Vector2(x+230,y+165),371,11,a,JADE if bool(chosen.get("unlocked",false)) else RED,1)
	var reward:String=str(chosen.get("first_clear_reward_text","每敌有物资；木箱 12% · 装备 3% 独立判定")).replace("灵气","功德" if h.state.realm==h.state.MAX_REALM else "灵气")
	wrapped(h,("首通已收 · " if bool(chosen.get("first_clear_claimed",false)) else "首通心意 · ")+reward,Vector2(x+230,y+186),371,10,a,FADED,2)
	if opportunity.is_empty() and not _can_abandon_for_chapter(h,chosen,status) and not bool(chosen.get("reward_pending",false)) and not bool(campaign.get("story_resolved",false)):
		var guidance:String="机缘会等你 · 败退可续程 · 每章手动出发" if bool(chosen.get("unlocked",false)) else "静修提升境界，前章通关后便可继续。"
		if bool(status.get("paused",false)):guidance=str(_resume_action(status).next)
		wrapped(h,guidance,Vector2(x+230,y+221),371,10,a,FADED,1)

static func _meridian_branch(h) -> String:
	var id:String=str(h.get_meta("meridian_branch","central"))
	if not h.state.Content.MERIDIAN_BRANCHES.has(id):id="central"
	return id

static func _meridian_branch_points(h) -> Array:
	var rows:Array=[]
	for row in h.state.meridian_rows():
		if str(row.branch)==_meridian_branch(h):rows.append(row)
	return rows

static func _selected_meridian(h)->Dictionary:
	var rows:Array=_meridian_branch_points(h)
	var selected:String=str(h.get_meta("meridian_id","qihai"))
	for row in rows:
		if str(row.id)==selected:return row
	return rows[0] if not rows.is_empty() else {}

static func _choose_meridian_branch(h,id:String):
	h.set_meta("meridian_trail",[])
	h.set_meta("meridian_branch",id)
	# Keep one remembered selection per branch, without changing any progression.
	h.set_meta("meridian_id",str(h.get_meta("meridian_selected_"+id,"")))
	var chosen:Dictionary=_selected_meridian(h)
	h.set_meta("meridian_id",str(chosen.get("id","qihai")))
	h._refresh_drawer()

static func _point_position(row:Dictionary) -> Vector2:
	var p:Dictionary=row.get("map_position",{})
	return Vector2(float(p.get("x",120)),float(p.get("y",126)))

static func _meridian_hint(row:Dictionary) -> String:
	var parents:String="、".join(row.get("prerequisite_names",[]))
	return str(row.description)+"\n"+str(row.effect)+"\n"+("起始穴位" if parents.is_empty() else "前置："+parents)+"\n"+str(row.locked_reason)

static func _meridian_missing_target(h,row:Dictionary)->Dictionary:
	# Resolve the actual graph in authored order, including cross-branch roots.
	for required in row.get("prerequisites",[]):
		if h.state.meridian_opened.get(str(required),false)==true:continue
		for point in h.state.meridian_rows():
			if str(point.id)==str(required):return point
		return {} # Invalid content must not silently skip an unknown first gate.
	return {}

static func _meridian_resource_hint(h,row:Dictionary)->String:
	if bool(row.get("active",false)) or not bool(row.get("unlocked",false)):return str(row.get("locked_reason",""))
	var missing:Array[String]=[]
	var energy:float=h.state.merit if h.state.realm==h.state.MAX_REALM else h.state.qi
	if energy+h.state.EPSILON<float(row.cost_qi):missing.append("%d %s"%[ceili(float(row.cost_qi)-energy),str(row.energy_name)])
	if h.state.herbs<int(row.cost_herbs):missing.append("%d 灵草"%[int(row.cost_herbs)-h.state.herbs])
	if h.state.dew<int(row.cost_dew):missing.append("%d 晨露"%[int(row.cost_dew)-h.state.dew])
	return "尚缺 "+" · ".join(missing) if not missing.is_empty() else "资源齐备 · 必定成功"

static func _inspect_meridian_prerequisite(h,source_id:String,drawer):
	# A removed page's signal must never override a newer selection or reopen it.
	if not is_instance_valid(drawer) or h.drawer!=drawer or h.drawer_name!="wardrobe" or h.wardrobe_tab!="meridian" or h.closing:return
	var selected:Dictionary=_selected_meridian(h)
	if str(selected.get("id",""))!=source_id:return
	var target:Dictionary=_meridian_missing_target(h,selected)
	if target.is_empty():return
	var trail:Array=h.get_meta("meridian_trail",[])
	if trail.size()>=h.state.Content.ACUPOINTS.size() or str(target.id)==source_id:return
	for previous in trail:
		if str(previous.id)==str(target.id):return
	trail.append({"id":source_id,"branch":str(selected.branch),"name":str(selected.name)})
	h.set_meta("meridian_trail",trail)
	h.set_meta("meridian_branch",str(target.branch))
	h.set_meta("meridian_id",str(target.id))
	h._refresh_drawer()

static func _return_meridian(h,source_id:String,drawer):
	if not is_instance_valid(drawer) or h.drawer!=drawer or h.drawer_name!="wardrobe" or h.wardrobe_tab!="meridian" or h.closing:return
	if str(_selected_meridian(h).get("id",""))!=source_id:return
	var trail:Array=h.get_meta("meridian_trail",[])
	if trail.is_empty():return
	var target:Dictionary=trail.pop_back()
	h.set_meta("meridian_trail",trail)
	h.set_meta("meridian_branch",str(target.branch));h.set_meta("meridian_id",str(target.id))
	h._refresh_drawer()

static func build_meridian(h,x:float,y:float):
	var branches:Array=h.state.meridian_branch_rows()
	for i in range(branches.size()):
		var branch:Dictionary=branches[i]
		var id:String=str(branch.id)
		button(h,"meridian_branch_"+id,"%s %d/%d"%[str(branch.name),int(branch.opened),int(branch.total)],Rect2(x+i*121,y+60,116,27),func():_choose_meridian_branch(h,id),str(branch.description),false,_meridian_branch(h)==id)
	var rows:Array=_meridian_branch_points(h)
	var chosen:Dictionary=_selected_meridian(h)
	var source_page=h.drawer
	var trail:Array=h.get_meta("meridian_trail",[])
	if not trail.is_empty():
		button(h,"meridian_return","返回"+str(trail.back().name)+" ↩",Rect2(x+480,y+94,124,25),func():_return_meridian(h,str(chosen.id),source_page),"返回刚才查阅的穴位，不通脉、不消耗资源。")
	for row in rows:
		var id:String=str(row.id)
		var p:Vector2=_point_position(row)+Vector2(x,y)
		var b:Button=button(h,"meridian_row_"+id,str(row.name),Rect2(p-Vector2(34,20),Vector2(68,50)),func():
			h.set_meta("meridian_trail",[]);h.set_meta("meridian_id",id);h.set_meta("meridian_selected_"+str(row.branch),id);h._refresh_drawer(),_meridian_hint(row),false,str(chosen.get("id",""))==id)
		b.set_meta("ink_region",true)
	var target:Dictionary=_meridian_missing_target(h,chosen)
	if not target.is_empty():
		var page=h.drawer
		button(h,"meridian_prerequisite","查看前置 ↗",Rect2(x+271,y+239,159,29),func():_inspect_meridian_prerequisite(h,str(chosen.id),page),"先看 "+str(target.name)+" · 仅翻页，不通脉、不消耗资源。")
	var locked:bool=h.InkPages._live_loadout_locked(h)
	var unlock:Button=button(h,"unlock_meridian","此穴已通" if bool(chosen.get("active",false)) else ("交锋后通脉" if locked else "温养通脉"),Rect2(x+435,y+239,169,29),func():
		if not is_instance_valid(source_page) or h.drawer!=source_page or h.drawer_name!="wardrobe" or h.wardrobe_tab!="meridian" or h.closing or str(_selected_meridian(h).get("id",""))!=str(chosen.id):return
		if h.InkPages._live_loadout_locked(h):
			h._notice("交锋中可查阅经脉；此敌结束后再通脉，当前招式不受干扰。");return
		var result:Dictionary=h.state.unlock_meridian(str(chosen.id))
		if bool(result.get("ok",false)):
			h.meridian_glow=1.0;h._save_loadout();h._notice(str(chosen.get("name","经脉"))+"已通 · "+str(chosen.get("effect","")),"level");h._refresh_drawer(),"必定成功，只支付所列资源一次。四条支脉可自由搭配，境界突破无需通脉。",true)
	unlock.disabled=locked or not bool(chosen.get("can_unlock",false))

static func draw_meridian(h,x:float,y:float,a:float):
	var origin:Vector2=Vector2(x,y)
	var branch_id:String=_meridian_branch(h)
	var branch:Dictionary=h.state.Content.MERIDIAN_BRANCHES[branch_id]
	var hue:Color=Color(str(branch.color))
	var rows:Array=_meridian_branch_points(h)
	var chosen:Dictionary=_selected_meridian(h)
	var positions:Dictionary={}
	for row in rows:positions[str(row.id)]=_point_position(row)+origin
	rule(h,origin+Vector2(250,96),origin+Vector2(250,264),a)
	# Only this branch is drawn. Its edges are the actual unlock prerequisites.
	for row in rows:
		var p:Vector2=positions[str(row.id)]
		for required in row.get("prerequisites",[]):
			if not positions.has(str(required)):continue
			var from:Vector2=positions[str(required)]
			var direction:Vector2=(p-from).normalized()
			var active:bool=bool(row.get("active",false))
			h.draw_line(from+direction*21,p-direction*21,Color(hue,a*(.72 if active else .25)),1.6,true)
			var midpoint:Vector2=from.lerp(p,.58)
			var cross:Vector2=Vector2(-direction.y,direction.x)*3
			h.draw_polyline(PackedVector2Array([midpoint-direction*4+cross,midpoint,midpoint-direction*4-cross]),Color(hue,a*.5),1,true)
			if active:
				var t:float=fposmod(h.interface_clock*.33,1.0)
				h.draw_circle((from+direction*22).lerp(p-direction*22,t),1.8,Color("b69c59",a*.75))
	if branch_id!="central":
		h.InkPages._center(h,"气海启四脉 · 左右可择先",Rect2(x+3,y+94,236,16),10,a,FADED)
	else:h.InkPages._center(h,"任督六穴 · 根基循序相承",Rect2(x+3,y+96,236,16),10,a,FADED)
	for row in rows:
		var p:Vector2=positions[str(row.id)]
		var active:bool=bool(row.get("active",false))
		var ready:bool=bool(row.get("can_unlock",false))
		var selected:bool=str(row.id)==str(chosen.get("id",""))
		h.draw_circle(p,20,Color(hue,a*(.13 if active else .035)))
		h.draw_arc(p,20,0,TAU,36,Color(RED if selected else hue,a*(.86 if selected else .43)),1.5 if selected else 1.0,true)
		if active:h.draw_arc(p,16.5,0,TAU,32,Color(hue,a*.28),.8,true)
		h.InkPages._center(h,str(row.name),Rect2(p-Vector2(24,9),Vector2(48,18)),13,a,INK if active or ready or selected else FADED)
		h.InkPages._center(h,"已通" if active else ("可通" if ready else "待修"),Rect2(p+Vector2(-26,22),Vector2(52,14)),9,a,hue if active or ready else FADED)
	var parents:String="、".join(chosen.get("prerequisite_names",[]))
	txt(h,str(chosen.get("name","气海")),Vector2(x+270,y+112),23,a)
	txt(h,str(branch.title),Vector2(x+337,y+108),12,a,hue)
	wrapped(h,str(chosen.get("description","")),Vector2(x+271,y+135),330,12,a,FADED,2)
	wrapped(h,str(chosen.get("effect","")),Vector2(x+271,y+176),330,13,a,hue,1)
	var gate:String="境界 · "+str(h.state.REALM_NAMES[int(chosen.get("unlock_realm",0))])+"   前置 · "+("无" if parents.is_empty() else parents)
	wrapped(h,gate,Vector2(x+271,y+197),330,10,a,FADED,1)
	var active:bool=bool(chosen.get("active",false))
	txt(h,"永久生效 · 此穴不再付费" if active else "需 %d %s · %d 灵草 · %d 晨露"%[int(chosen.get("cost_qi",0)),str(chosen.get("energy_name","灵气")),int(chosen.get("cost_herbs",0)),int(chosen.get("cost_dew",0))],Vector2(x+271,y+220),11,a,FADED)
	if _meridian_missing_target(h,chosen).is_empty():
		wrapped(h,_meridian_resource_hint(h,chosen),Vector2(x+271,y+249),159,10,a,hue if active else RED,2)
	txt(h,"已通 %d / %d · 可跨脉修习 · 不阻境界"%[h.state.meridian_count,h.state.Content.ACUPOINTS.size()],Vector2(x+2,y+272),9,a,FADED)
