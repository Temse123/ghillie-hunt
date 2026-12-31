extends SceneTree
# Every map and field size must offer a usable target range. Option: --map=0
func _initialize()->void:run.call_deferred()
func run()->void:
	var bad:=0
	var R=load("res://resources/rules.gd")
	var only:=-1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):only=int(a.get_slice("=",1))
	for map in R.MAPS.size():
		if only>=0 and map!=only:continue
		for size in 3:
			var land=load("res://scripts/world/valley.gd").new();root.add_child(land)
			var r:Dictionary=R.DEFAULT.duplicate();r.map=map;r.size=size
			await land.build(r,false)
			await physics_frame;await physics_frame
			var t:=Time.get_ticks_usec()
			var found:Array=load("res://scripts/world/targets.gd").layout(land)
			var ms:=(Time.get_ticks_usec()-t)/1000
			var steps:=found.map(func(v):return v[1])
			print("PLATES map ",map," size ",size," ",steps," in ",ms," ms  post ",found[0][0].snapped(Vector3.ONE*.1))
			if found.filter(func(v):return v[1]>0).size()<3 or ms>1200:bad+=1
			land.queue_free();await process_frame
	print("PLATES failed ",bad)
	quit(1 if bad else 0)
