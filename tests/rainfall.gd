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
	audio.shutdown();body.queue_free();await create_timer(.2).timeout
	print("RAINFALL checks failed ",failures);quit(int(failures!=0))
