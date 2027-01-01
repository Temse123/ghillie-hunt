extends SceneTree
# The rain follows the place: open sky, leaves or a roof, always equally loud.
const Sound=preload("res://scripts/audio/sound.gd")
class Land:
	var winter:=false;var shade:=0.;var hut:=false
	func sheltered(_x,_z)->float:return shade
	func near_hut(_p,_m)->bool:return hut
	func water_distance(_x,_z)->float:return 99.
	func fall_distance(_x,_z)->float:return 99.
var audio=Sound.new()
var land:=Land.new()
var failures:=0
func _initialize()->void:run.call_deferred()
func expect(good:bool,what:String)->void:
	if !good:failures+=1;printerr("FAIL ",what)
func level(id:String)->float:return db_to_linear(audio.loops["rain_"+id].volume_db)
func settle(weather:int,time:float=6.)->float:
	var least:=9.
	for i in roundi(time*60):
		audio.update(1./60.,Vector3(0,1.6,0),1.,weather,null,land)
		least=minf(least,total())
	return least
func total()->float:return sqrt(pow(level("open"),2)+pow(level("woods"),2)+pow(level("roof"),2))
func run()->void:
	root.add_child(audio)
	await physics_frame
	settle(2);expect(level("open")>.4 and level("woods")<.02 and level("roof")<.02,"open field")
	land.shade=1.;var least:=settle(2)
	expect(level("woods")>.4 and level("open")<.02,"under trees");expect(least>.33,"no gap at the edge of a wood %f"%least)
	var body:=StaticBody3D.new();var shape:=CollisionShape3D.new();shape.shape=BoxShape3D.new();shape.shape.size=Vector3(6,.3,6)
	body.add_child(shape);body.position.y=4.;root.add_child(body);land.hut=true
	for i in 3:await physics_frame
	settle(2);expect(level("roof")>.4 and level("woods")<.02,"under a roof")
	expect(absf(total()-audio.RAIN)<audio.RAIN*.25,"one loudness %f"%total())
	settle(0);expect(total()<.01,"dry weather")
	land.winter=true;settle(2);expect(total()<.01,"no rain in the snow")
	body.queue_free();await real_map()
	audio.shutdown();await create_timer(.2).timeout
	print("RAINFALL checks failed ",failures);quit(int(failures!=0))
# On the map people play: a dense walk over the whole field at ear height, standing and prone.
func real_map()->void:
	var f=preload("res://scripts/world/valley.gd").new();root.add_child(f)
	var r:Dictionary=preload("res://resources/rules.gd").DEFAULT.merged({"weather":2},true)
	await f.build(r,true)
	for i in 3:await physics_frame
	audio.land=f
	var space:PhysicsDirectSpaceState3D=root.world_3d.direct_space_state
	var inside:=0;var wrong:=0;var open_wrong:=0;var all:=0;var rooms:={}
	var half:float=f.radius*1.2
	for x in range(-int(half),int(half)):
		for z in range(-int(half),int(half)):
			if f.beyond(x,z)>0.:continue
			for up in [.35,1.65]:
				all+=1
				var at:=Vector3(x,f.floor_at(x,z)+up,z)
				var under:bool=audio.covered(at)
				# The truth, found without the plan of the buildings: a wide patch of ceiling overhead.
				var hits:=0
				for o in [Vector2.ZERO,Vector2(.5,0),Vector2(-.5,0),Vector2(0,.5),Vector2(0,-.5)]:
					hits+=int(!space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3(o.x,0,o.y),at+Vector3(o.x,14.,o.y),1)).is_empty())
				if under:
					inside+=1;rooms[Vector2i(x/12,z/12)]=true
					if hits<2:open_wrong+=1
				elif hits==5:
					wrong+=1
					if wrong<6:print("covered but open at ",at," hut ",f.plan.hut(Vector2(x,z)))
	print("map: ",all," places, ",inside," under a roof in ",rooms.size()," blocks, roof sound in the open ",open_wrong,", roof missed ",wrong)
	expect(inside>200,"roofs found");expect(open_wrong==0,"roof rain in the open at %d places"%open_wrong)
	expect(wrong<inside*.02,"no roof rain under %d roofed places"%wrong)
	f.queue_free();await process_frame
