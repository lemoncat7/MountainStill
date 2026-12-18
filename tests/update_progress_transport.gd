extends "res://scripts/update_service.gd"
# Test-only boundary adapter: exact local asset bytes, production parsing/staging.
func platform_name() -> String:return OS.get_environment("MOUNTAIN_QA_PLATFORM")
func _start(url:String, limit:int, redirect:bool=false)->void:
 _url=url;_limit=limit
 var folder=OS.get_environment("MOUNTAIN_QA_CANDIDATE")
 if _phase=="releases":
  _completed.call_deferred(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),FileAccess.get_file_as_bytes(OS.get_environment("MOUNTAIN_QA_RELEASES")))
 elif _phase=="manifest":
  _completed.call_deferred(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),FileAccess.get_file_as_bytes(folder.path_join("MountainStill-update.json")))
 else:
  var err=DirAccess.copy_absolute(folder.path_join(candidate.asset),PART)
  assert(err==OK)
  if OS.get_environment("MOUNTAIN_QA_CORRUPT")=="1":
   var f=FileAccess.open(PART,FileAccess.READ_WRITE);f.seek(8);f.store_8(255);f.close()
  _completed.call_deferred(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),PackedByteArray())
