extends SceneTree
const R=preload("res://resources/rules.gd")
const L=preload("res://scripts/world/valley.gd")
const Pawn=preload("res://scenes/hunter.tscn")
var failures:=0
var drops:=0

func _initialize()->void:run.call_deferred()
func verify(ok:bool,reason:String)->void:
	if !ok:
		failures+=1
		printerr("FAIL ",reason)

func run()->void:
	var r:=R.DEFAULT.duplicate()
	r.size=5
	verify(R.radius(r)==256,"out of range size index must stay on a listed field")
	verify(R.diameters()==["256 m","368 m","512 m"],"host menu sizes")
	for size in R.SIZES.size():
		r.size=size
		for biome in R.MAPS.size():
			r.map=biome
			var land:=L.new()
			root.add_child(land)
			var began:=Time.get_ticks_msec()
			await land.build(r,false)
			began=Time.get_ticks_msec()-began
			await physics_frame
			# Every trunk and rock the map promises must stop a bullet.
			var probes:=0
			for i in range(0,land.cover.size(),7):
				var c:Vector3=land.cover[i]
				if c.y==3:continue
				var y:float=land.floor_at(c.x,c.z)
				var q:=PhysicsRayQueryParameters3D.create(Vector3(c.x-1.6,y+.3,c.z),Vector3(c.x+1.6,y+.3,c.z),1)
				q.hit_from_inside=true
				probes+=1
				verify(!land.get_world_3d().direct_space_state.intersect_ray(q).is_empty(),"no collision at "+str(c))
			for point in R.hills(r):
				verify(land.beyond(point.x,point.y)<-11.,"hill outside field")
			for point in R.bases(r).slice(1):
				verify(land.beyond(point.x,point.y)<-3.2 and land.clear_at(point),"flag base blocked or outside field")
			for point in land.landmarks:verify(land.beyond(point.x,point.y)<-5.,"cabin outside field")
			for teams in [false,true]:
				var others:Dictionary={}
				for i in 16:
					var team:=i%2+1 if teams else 0
					var pos:=land.spawn_point(team,others)
					var pt:=Vector2(pos.x,pos.z)
					verify(pt.length()>6 and land.beyond(pt.x,pt.y)<0. and land.clear_at(pt),"unsafe fallback spawn "+str(pos))
					if teams:verify((pt.x<0)==(team==1),"wrong spawn side")
					for p in others.values():verify(p.position.distance_to(pos)>2.95,"spawn overlap")
					var q:=Pawn.instantiate()
					root.add_child(q);q.pid=i+1;q.team=team;q.deploy(pos,r)
					others[q.pid]=q
					drops+=1
				for p in others.values():p.queue_free()
			print("Field ",R.MAPS[biome]," width ",land.radius*2," cover ",land.cover.size()," probes ",probes," build ms ",began," failures ",failures)
			land.queue_free()
			await process_frame
	print("Spawn checks ",drops," issues ",failures)
	quit(0 if !failures else 1)
