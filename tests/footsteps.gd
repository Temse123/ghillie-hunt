extends SceneTree
# What another hunter hears: which sound, from where, how far, and when.
const Sound=preload("res://scripts/audio/sound.gd")
class Ground:
	var winter:=false
	var path:=9.
	var bank:=99.
	func trail(_x,_z)->float:return path
	func water_distance(_x,_z)->float:return bank
	func shore(_x,_z)->Vector2:return Vector2(bank,1.)
	func near_hut(_p,_m)->bool:return false
class Mover:
	var pid:=2;var life:=1;var ok:=true
	var velocity:=Vector3.ZERO;var visual:=Vector3.ZERO;var facing:=0.
	var posture:=0.;var stance:=0;var sliding:=0.;var air:=false
	var running:=false;var aiming:=false;var steady:=false;var reload:=0.
	var gun:=0;var breath:=1.;var heart:=0.
	func alive()->bool:return ok
	func eye_pos()->Vector3:return visual+Vector3.UP*1.6
var audio=Sound.new()
var land:=Ground.new()
var failures:=0
func expect(good:bool,what:String)->void:
	if !good:failures+=1;printerr("FAIL ",what)
func _initialize()->void:run.call_deferred()
# Walks the mover and returns every sound it made, by kind.
func walk(p:Mover,ear:Vector3,time:float,me=null)->Dictionary:
	var heard:={}
	var n:=roundi(time*60)
	for i in n:
		var before:int=audio.tread
		p.visual+=p.velocity/60.
		audio.hear(1/60.,{p.pid:p},me,ear,land)
		while before!=audio.tread:
			before=(before+1)%audio.treads.size()
			var v:AudioStreamPlayer3D=audio.treads[before]
			var kind:String=v.stream.resource_path.get_file().trim_suffix(".wav").rstrip("0123456789")
			heard[kind]=heard.get(kind,0)+1
			expect(v.global_position.distance_to(p.visual)<1.4,"sound leaves the body")
			expect(me==p or v.max_distance>=v.global_position.distance_to(ear)-1.2,"played out of earshot")
	return heard
func run()->void:
	root.add_child(audio)
	await process_frame
	var p:=Mover.new()
	p.velocity=Vector3(0,0,-5.5);p.running=true
	var far:=walk(p,Vector3(90,0,0),2.)
	expect(far.is_empty(),"nothing carries 90 m")
	p.visual=Vector3(0,0,7)
	var run_steps:=walk(p,Vector3(12,0,0),2.)
	expect(run_steps.get("leaf",0) in range(5,7) and run_steps.get("brush",0)>=5,"running through grass "+str(run_steps))
	land.path=.4;p.visual=Vector3(0,0,5);p.running=false;p.velocity.z=-3.5
	var walk_steps:=walk(p,Vector3(12,0,0),2.)
	expect(walk_steps.get("dirt",0) in range(4,6) and !walk_steps.has("brush"),"walking a path "+str(walk_steps))
	p.visual=Vector3(0,0,30);var out_of_range:=walk(p,Vector3.ZERO,.5)
	expect(out_of_range.is_empty(),"walking heard at 30 m")
	p.posture=1.;p.stance=1;p.velocity.z=-1.9;p.visual=Vector3(0,0,8);walk(p,Vector3.ZERO,.02)
	var crouched:=walk(p,Vector3.ZERO,1.)
	expect(crouched.has("soft") and !crouched.has("dirt"),"crouching "+str(crouched))
	p.visual=Vector3(0,0,16);expect(walk(p,Vector3.ZERO,.6).is_empty(),"crouch steps heard at 16 m")
	p.visual=Vector3(0,0,3);p.posture=2.;p.stance=2;p.velocity.z=0.
	expect(walk(p,Vector3.ZERO,.1).has("down"),"lying down makes no sound")
	expect(walk(p,Vector3.ZERO,3.).is_empty(),"lying still makes a sound")
	p.stance=0;p.posture=0.;expect(walk(p,Vector3.ZERO,.1).has("up"),"getting up makes no sound")
	p.air=true;p.velocity=Vector3(0,5,0);expect(walk(p,Vector3.ZERO,.05).has("jump"),"jump")
	p.velocity=Vector3(0,-7,0);walk(p,Vector3.ZERO,.05);p.air=false;p.velocity=Vector3.ZERO
	expect(walk(p,Vector3(0,0,5),.05).has("land"),"landing")
	land.bank=.1;p.visual=Vector3(0,0,3);p.velocity=Vector3(0,0,-4.7)
	expect(walk(p,Vector3.ZERO,1.).has("wet"),"wading")
	p.sliding=.6;expect(walk(p,Vector3.ZERO,.05).get("slide",0)==1,"slide");p.sliding=0.
	# Your own steps are quieter than the same steps from a rival.
	audio.tread_at("leaf",Vector3(2,0,0),22.,-9.,true,Vector3.ZERO);var mine:float=audio.treads[audio.tread].volume_db
	audio.tread_at("leaf",Vector3(2,0,0),22.,-9.,false,Vector3.ZERO)
	expect(audio.treads[audio.tread].volume_db>mine+4.,"own steps mask rivals")
	# A dead or respawned hunter must not carry a landing or stance change over.
	p.ok=false;p.stance=2;walk(p,Vector3.ZERO,.05);p.ok=true;p.life=2;p.stance=0;p.velocity=Vector3.ZERO
	expect(walk(p,Vector3.ZERO,.3).is_empty(),"respawn makes a sound")
	# The change after the last round is heard once, with or without a message about it.
	p.reload=2.;walk(p,Vector3.ZERO,.1);audio.reload_at(p.eye_pos(),0,false)
	expect(audio.pool.filter(func(v):return v.stream!=null and v.stream.resource_path.contains("/reload0")).size()==1,"one magazine change")
	p.reload=0.;walk(p,Vector3.ZERO,.05)
	# Running never beats in your ears, however hard the heart works. Held breath running out does.
	audio.beat.stop();p.heart=1.;walk(p,p.visual,1.5,p);expect(!audio.beat.playing,"silent heart while running")
	p.heart=0.;p.steady=true;p.breath=.1;walk(p,p.visual,1.5);expect(!audio.beat.playing,"somebody else's heart")
	walk(p,p.visual,1.5,p);expect(audio.beat.playing,"the last of a held breath");p.steady=false;p.breath=1.
	# The report arrives after the round. Only a close pass snaps.
	for v in audio.pool:v.stop();v.stream=null
	audio.shot(Vector3(0,0,-120),Vector3(0,0,1),Vector3(2,0,0),0,false,340.)
	await create_timer(.12).timeout
	expect(audio.pool.all(func(v):return v.stream==null),"shot heard before it could arrive")
	await create_timer(.62).timeout
	var names:Array=audio.pool.filter(func(v):return v.stream!=null).map(func(v):return v.stream.resource_path.get_file())
	expect(names.any(func(n):return n.begins_with("far0")) and names.any(func(n):return n.begins_with("snap")),"near miss "+str(names))
	for v in audio.pool:v.stop();v.stream=null
	audio.shot(Vector3(0,0,-60),Vector3(1,0,1).normalized(),Vector3.ZERO,0,false,340.)
	await create_timer(.4).timeout
	names=audio.pool.filter(func(v):return v.stream!=null).map(func(v):return v.stream.resource_path.get_file())
	expect(names.size()==1 and names[0].begins_with("mid0"),"wide shot "+str(names))
	audio.shutdown()
	await create_timer(.2).timeout
	print("PASS footsteps, landings, stance, reach, near misses" if failures==0 else "FAILED %d"%failures)
	quit(int(failures!=0))
