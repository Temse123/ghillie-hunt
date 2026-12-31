extends SceneTree
const R=preload("res://resources/rules.gd")
const Pawn=preload("res://scenes/hunter.tscn")
const Camera=preload("res://scripts/movement/view.gd")
const Prefs=preload("res://scripts/settings/preferences.gd")
const Flight=preload("res://scripts/combat/flight.gd")
const Model=preload("res://scripts/movement/avatar.gd")
var failures:=0
var impacted:Node
func _initialize()->void:run.call_deferred()
func check(value:bool,label:String)->void:
	if !value:
		failures+=1
		if failures<8:printerr("FAIL ",label)
func box(at:Vector3,extent:Vector3)->StaticBody3D:
	var wall:=StaticBody3D.new()
	var collider:=CollisionShape3D.new()
	collider.shape=BoxShape3D.new()
	collider.shape.size=extent
	wall.position=at;wall.add_child(collider)
	root.add_child(wall)
	return wall
func run()->void:
	box(Vector3(0,-.25,0),Vector3(90.,.5,90.))
	var p:=Pawn.instantiate()
	root.add_child(p)
	p.deploy(Vector3.ZERO,R.DEFAULT)
	var c:=Camera.new()
	c.cfg=Prefs.new()
	c.cfg.values.view=1
	root.add_child(c)
	await physics_frame
	var worst:=0.
	for j in 401:
		var input:=1. if j%40<20 else -1.
		var heading:=wrapf(j*.092,-PI,PI)
		var cmd:=PackedFloat32Array([j+1,1,input,0,heading,0,0,0])
		var start:Vector3=p.position
		p.predict(cmd,R.DEFAULT)
		if j==0:continue
		var local:Vector3=(p.position-start).rotated(Vector3.UP,-heading)
		# A reversal brakes first. Weight takes at most a quarter of a second to turn round.
		if j%20>=20-5 or j<20 and j>5:check(local.x*input>.0005,"motion opposed key during turn or reversal")
		worst=maxf(worst,absf(local.z))
		if j%15==0:p.reconcile(p.packet(),true,R.DEFAULT)
	print("400 ground strafes across yaw wraps with reversals, maximum forward drift ",worst," m/tick")
	check(worst<.00005,"forward drift")
	var model=Model.new()
	root.add_child(model)
	model.setup(0,0,0)
	for dir in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
		model.phase=PI*.5
		model.pose(0.,0,4.72,0.,false,false,false,0.,dir)
		var separation:Vector3=model.limbs[9].position-model.limbs[7].position-Vector3(.271,0,0)
		check(separation.dot(dir)<-.1,"leg swing follows travel")
	p.deploy(Vector3.ZERO,R.DEFAULT);p.yaw=0.
	c.reset(p)
	var far_wall:=box(Vector3(0.,1.75,-12.),Vector3(24.,3.,.25))
	await physics_frame
	for i in 45:c.frame(1./120.,p,true)
	var target:=c.shot_target(p)
	check(absf(target.z+11.875)<.01,"crosshair hits wall")
	var cmd:=PackedFloat32Array([1,p.life,1,0,0,0,0,16,target.x,target.y,target.z])
	p.move(cmd,R.DEFAULT)
	var line:Vector3=p.shot_dir(cmd)
	check(line.distance_to((target-p.eye_pos()).normalized())<.00001,"shot from player converges after movement")
	var barrier:=box(Vector3(.071,1.65,-1.),Vector3(.35,1.,.125))
	await physics_frame
	check(c.shot_target(p).distance_to(target)<.01,"shoulder still sees wall")
	var flight=Flight.new()
	flight.launch(p,root.world_3d,R.DEFAULT,0.,line)
	flight.advance(.08,func(_s,h):impacted=h.collider)
	check(impacted==barrier,"near cover blocks shoulder shot")
	var rear:=box(Vector3(.45,1.84,1.37),Vector3(.78,1.6,.18))
	await physics_frame
	c.frame(.016,p,true)
	check(c.chase_distance<1.35 and absf(c.rotation.y)<.00001,"rear collision retracts without steering")
	rear.queue_free();barrier.queue_free();far_wall.queue_free()
	await physics_frame
	c.ads=true
	for i in 55:
		c.frame(.016,p,true)
		if c.scoped:check(c.chase_distance==0.,"scope centered")
	check(c.scoped,"entered scope")
	print("ALIGNMENT turn, stride, convergence, obstruction and scope failures ",failures)
	quit(1 if failures else 0)
