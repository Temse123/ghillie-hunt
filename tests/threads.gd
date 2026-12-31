extends SceneTree
# Loads the map script fresh again and again, so its first run on many threads
# happens thousands of times. A crash means share() no longer protects it.
# Options after --: --cold (skip the protection, expected to crash) --seconds=45
func _initialize()->void:
	var cold:=OS.get_cmdline_user_args().has("--cold")
	var length:=45
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seconds="):length=int(a.get_slice("=",1))
	var stop:=Time.get_ticks_msec()+length*1000
	var n:=0
	var rules:Dictionary=preload("res://resources/rules.gd").DEFAULT
	while Time.get_ticks_msec()<stop:
		var script:GDScript=ResourceLoader.load("res://scripts/world/valley.gd","",ResourceLoader.CACHE_MODE_IGNORE)
		var f=script.new()
		f.radius=preload("res://resources/rules.gd").radius(rules);f.map=n%3
		f.HALF=168;f.GRID=337
		f.survey()
		if !cold:f.rehearse()
		var ground:=func(i:int)->void:
			for k in 60:f.height((k-30)*8.3,(i-24)*10.4)
			for at in f.notable():f.height(at.x+i*.1,at.y)
		var id:=WorkerThreadPool.add_group_task(ground,48,-1,true)
		WorkerThreadPool.wait_for_group_task_completion(id)
		f.height_data.resize(337*337);f.tip_top=1.
		var keys:=[]
		for at in f.notable():keys.append(Vector2i((at/16.).floor()))
		if !cold:
			for key in keys:f.sow(key)
		id=WorkerThreadPool.add_group_task(func(i:int)->void:f.sow(keys[i%keys.size()]),24,-1,true)
		WorkerThreadPool.wait_for_group_task_completion(id)
		for part in [f.collision,f.base]:part.free()
		f.free();n+=1
		if n%50==0:print("THREADS ",n)
	print("THREADS PASS ",n," fresh starts");quit()
