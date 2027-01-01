extends SceneTree
# Map#4: walk through every door, climb every tower and the hall's stairs, press
# against the border all the way round, and look for places to get stuck.
# Options after --: --size=0..2
const R=preload("res://resources/rules.gd")
const L=preload("res://scripts/world/valley.gd")
const Pawn=preload("res://scenes/hunter.tscn")
var failures:=0
var land
var rules:Dictionary
var pawn
var turn:=0
func _initialize()->void:run.call_deferred()
func verify(ok:bool,reason:String)->void:
	if !ok:
		failures+=1
		if failures<40:printerr("FAIL ",reason)
func size()->int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--size="):return a.get_slice("=",1).to_int()
	return 0
func put(at:Vector3)->void:
	pawn.deploy(at+Vector3.UP*.15,rules)
	for i in 14:step(Vector3.ZERO)
func step(way:Vector3,run_on:bool=true)->void:
	turn+=1
	pawn.move(PackedFloat32Array([turn,1,0,1. if way.length()>.01 else 0.,atan2(-way.x,-way.z),0,0,1 if run_on else 0]),rules)
# Walk straight to a place. True when it gets there.
func walk(to:Vector3,near:float=.45,limit:int=420)->bool:
	for i in limit:
		var gap:Vector3=to-pawn.position
		if Vector2(gap.x,gap.z).length()<near:return absf(gap.y)<1.2
		step(gap,false)
	return false
func run()->void:
	rules=R.DEFAULT.merged({"map":3,"size":size()},true)
	land=L.new();root.add_child(land)
	var began:=Time.get_ticks_msec()
	await land.build(rules,false)
	print("FARMLAND size ",rules.size," built in ",Time.get_ticks_msec()-began," ms, cover ",land.cover.size()," solids ",land.solids())
	await physics_frame;await physics_frame
	pawn=Pawn.instantiate();root.add_child(pawn);pawn.pid=1
	await physics_frame
	for i in land.doors.size():
		var d:Array=land.doors[i]
		put(Vector3(d[1].x,land.floor_at(d[1].x,d[1].z),d[1].z))
		verify(walk(d[0]),"cannot walk in through door %d at %s, stopped at %s"%[i,d[0],pawn.position])
		verify(walk(d[1]),"cannot walk out through door %d, stopped at %s"%[i,pawn.position])
	for i in land.climbs.size():
		var way:Array=land.climbs[i]
		put(way[0])
		for j in range(1,way.size()):
			if !walk(way[j]):verify(false,"climb %d stops before step %d at %s of %s"%[i,j,pawn.position,way[j]]);break
		var top:float=pawn.position.y
		for j in range(way.size()-2,-1,-1):
			if !walk(way[j]):verify(false,"climb %d cannot get down past step %d at %s"%[i,j,pawn.position]);break
		print("climb ",i," reached ",snappedf(top-way[0].y,.1)," m")
	# Run, jump and press outward all the way round the border.
	var count:=90
	for i in count:
		var a:=i*TAU/count
		var from:Vector2=land.edge(a,-7.)
		if land.near_hut(from,4.):continue
		put(Vector3(from.x,land.floor_at(from.x,from.y),from.y))
		var out:Vector2=land.outward(a)
		for j in 130:
			turn+=1
			pawn.move(PackedFloat32Array([turn,1,0,1,atan2(-out.x,-out.y),0,0,1|(2 if j%30<3 else 0)]),rules)
			verify(land.beyond(pawn.position.x,pawn.position.z)<.01,"left the field at "+str(a))
		var press:=pawn.position as Vector3
		# A trunk may stand straight behind. Somewhere there must be a way off.
		var off:=0.
		for turned in [0.,.7,-.7,1.4,-1.4]:
			put(press)
			var line:=Vector3(-out.x,0,-out.y).rotated(Vector3.UP,turned)
			for j in 50:step(line)
			off=maxf(off,press.distance_to(pawn.position))
			if off>1.2:break
		verify(off>1.2,"stuck at the border at %s"%press)
	# Drop in everywhere and make sure at least one way leads on.
	var gap:float=[5.,7.,9.5][rules.size]
	var tested:=0
	var n:=int(land.radius/gap)
	for z in range(-n,n+1):
		for x in range(-n,n+1):
			var pt:=Vector2(x,z)*gap+Vector2(sin(z*3.1),cos(x*2.3))*1.4
			if land.beyond(pt.x,pt.y)>-.5:continue
			tested+=1
			var at:=Vector3(pt.x,land.floor_at(pt.x,pt.y),pt.y)
			var free:=false
			for k in 6:
				put(at)
				var start:Vector3=pawn.position
				for j in 34:step(Vector3(cos(k*TAU/6.),0,sin(k*TAU/6.)))
				if start.distance_to(pawn.position)>1.3:free=true;break
			verify(free,"stuck at %s"%at)
		if z%6==0:await process_frame
	# Arrivals: spread out, on clear ground, seldom in plain sight of another.
	var space:PhysicsDirectSpaceState3D=land.get_world_3d().direct_space_state
	var seen:=0
	var pairs:=0
	var least:=INF
	for team in [false,true]:
		for round_id in 12:
			var others:={}
			for i in 8:
				var pos:Vector3=land.spawn_point(i%2+1 if team else 0,others)
				verify(land.clear_at(Vector2(pos.x,pos.z)) and land.beyond(pos.x,pos.z)<-4.,"bad arrival "+str(pos))
				if team:verify((pos.x<0)==(i%2==0),"arrival on the wrong side "+str(pos))
				for p in others.values():
					var far:float=pos.distance_to(p.position)
					if !team or p.team!=i%2+1:
						pairs+=1;least=minf(least,far)
						if far<120. and space.intersect_ray(PhysicsRayQueryParameters3D.create(pos+Vector3.UP*1.4,p.position+Vector3.UP*1.4,1)).is_empty():seen+=1
				var d=Pawn.instantiate();root.add_child(d);d.team=i%2+1 if team else 0;d.deploy(pos,rules);others[i]=d
			for p in others.values():p.free()
	print("arrivals: closest rivals ",snappedf(least,.1)," m, nothing solid between ",seen," of ",pairs)
	print("FARMLAND spots ",tested," doors ",land.doors.size()," failed ",failures)
	quit(mini(failures,1))
