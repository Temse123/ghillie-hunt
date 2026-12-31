extends SceneTree
const Land=preload("res://scripts/world/valley.gd")
const R=preload("res://resources/rules.gd")
func _initialize()->void:call_deferred("run")
func run()->void:
	for i in 3:
		var t:=Time.get_ticks_msec()
		var land=Land.new()
		root.add_child(land)
		var r=R.DEFAULT.duplicate()
		r.map=i
		await land.build(r,true)
		await physics_frame
		await physics_frame
		var q:=PhysicsRayQueryParameters3D.create(Vector3(0,20,0),Vector3(0,-20,0))
		var hit:=root.world_3d.direct_space_state.intersect_ray(q)
		print("map ",i," ",Time.get_ticks_msec()-t," ms, cover ",land.cover.size()," y=",land.floor_at(0,0)," collision=",hit.get("position")," plants ",land.vegetation.size())
		if hit.is_empty() or absf(hit.position.y-land.floor_at(0,0))>.05:quit(1);return
		land.queue_free()
		await process_frame
	quit()
