extends SceneTree
# Particles must tell every player the same story: the right material for each
# surface, the same burst on every machine, nothing at all from a careful hunter,
# and pools that never grow. Map#4 in both seasons, no window needed.
const Land=preload("res://scripts/world/valley.gd")
const R=preload("res://resources/rules.gd")
class Match:
	var rules:={}
	var players:={}
	var stage:="field"
class Walker:
	var pid:=2
	var life:=1
	var visual:=Vector3.ZERO
	var velocity:=Vector3.ZERO
	var posture:=0.
	var running:=false
	var sliding:=0.
	var air:=false
	var landed:=0
	var landing:=0.
	var under:="dirt"
	func alive()->bool:return true
	func underfoot(_r:Dictionary)->String:return under
var bad:=0
var done:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	done+=1
	if !ok:printerr("IMPACTS FAIL ",what);bad+=1
func count(fx:Impacts)->int:return fx.next_puff+fx.next_chip
func hit(f,fx:Impacts,from:Vector3,to:Vector3,id:int)->String:
	var ray:=PhysicsRayQueryParameters3D.create(from,to,1)
	var h:Dictionary=root.get_viewport().world_3d.direct_space_state.intersect_ray(ray)
	if h.is_empty():return "nothing"
	fx.note_shot([1,0,from,(to-from).normalized(),id])
	fx.bullet([h.position,h.normal,1,0,id])
	check(!fx.lines.has(id),"a finished shot is forgotten")
	return fx.struck
func run()->void:
	var cam:=Camera3D.new();root.add_child(cam)
	for season in 2:
		var f=Land.new();root.add_child(f)
		var s:=Match.new()
		s.rules=R.DEFAULT.merged({"map":R.MAP,"size":0,"season":season},true)
		await f.build(s.rules,true)
		for i in 3:await physics_frame
		var fx:=Impacts.new();f.add_child(fx);fx.setup(f,s)
		# Every kind of thing a bullet can meet.
		var trunk:=""
		var stone:=""
		for c in f.cover:
			var at:=Vector3(c.x,f.floor_at(c.x,c.z),c.z)
			if trunk!="tree" and c.y<3.:trunk=hit(f,fx,at+Vector3(1.6,1.4,0),at+Vector3(-.4,1.4,0),11)
			if stone!="rock" and c.y==4.:stone=hit(f,fx,at+Vector3(0,5.,0),at,12)
			if trunk=="tree" and stone=="rock":break
		check(trunk=="tree","a trunk is a tree, not "+trunk)
		check(stone=="rock","a boulder is rock, not "+stone)
		var b:Vector4=f.plan.boxes[1]
		var wall:=Vector3(b.x+b.z+4.,f.floor_at(b.x,b.y)+2.6,b.y)
		check(hit(f,fx,wall,wall-Vector3(6.,0,0),13)=="wood","a house is wood, not "+fx.struck)
		var p:Vector4=f.pools[0]
		var deep:=Vector3(p.x,f.floor_at(p.x,p.y),p.y)
		check(hit(f,fx,deep+Vector3(-2.,8.,0),deep-Vector3(0,.2,0),14)=="water","the pool splashes, not "+fx.struck)
		var spot:=Vector3.ZERO
		for i in 4000:
			var q:=Vector2.from_angle(i*2.4)*sqrt(i)*1.4
			if f.beyond(q.x,q.y)<-9. and f.trail(q.x,q.y)<.3 and f.water_distance(q.x,q.y)>6. and !f.near_hut(q,9.) and f.sheltered(q.x,q.y)<.1:spot=Vector3(q.x,f.floor_at(q.x,q.y),q.y);break
		check(hit(f,fx,spot+Vector3(1.,3.,0),spot-Vector3(0,1.,0),15)==("snow" if season else "dirt"),"the path in season %d, not "%season+fx.struck)
		# The same event gives the same burst, whatever came before it.
		var states:=[]
		for i in 2:
			fx.rng.randf();fx.bullet([spot,Vector3.UP,1,0,77]);states.append(fx.rng.state)
		check(states[0]==states[1],"one shot looks alike on every machine")
		fx.bullet([Vector3(NAN,0,0),Vector3.UP,1,0,3])
		# Muzzle: only low, only dry.
		for row in [[.3,0,true],[1.2,0,false],[.3,2,season==1]]:
			s.rules.weather=row[1];var was:=count(fx)
			fx.muzzle([1,0,spot+Vector3.UP*row[0],Vector3.RIGHT,5,Vector3.ZERO])
			check((count(fx)!=was)==row[2],"muzzle at %.1f m in weather %d"%[row[0],row[1]])
		s.rules.weather=0
		# Steps.
		var w:=Walker.new();s.players[2]=w
		w.visual=spot;cam.position=spot+Vector3(0,2,8)
		for row in [["crawling",.95,2.,false,"grass",false],["crawling on a path",.95,2.,false,"dirt",false],["crouching in snow",1.9,1.,false,"snow",false],["walking",3.5,0.,false,"dirt",false],["sprinting on a path",5.5,0.,true,"dirt",true],["sprinting in snow",5.,0.,true,"snow",true],["sprinting on boards",5.5,0.,true,"wood",false],["wading",2.5,0.,false,"water",true],["crawling in water",.95,2.,false,"water",false]]:
			w.velocity=Vector3(row[1],0,0);w.posture=row[2];w.running=row[3];w.under=row[4]
			var was:=count(fx)
			for i in 90:fx._process(1./60.)
			check((count(fx)!=was)==row[5],row[0])
		w.velocity=Vector3.ZERO;w.under="dirt"
		w.air=true;w.velocity.y=-6.;fx._process(.016)
		w.air=false;w.velocity.y=0.;w.landed+=1;w.landing=6.
		var before:=count(fx);fx._process(.016);var after:=count(fx)
		check(after!=before,"a landing raises dust")
		fx._process(.016);check(count(fx)==after,"and only once")
		for i in 200:fx.bullet([spot,Vector3.UP,1,0,i])
		check(fx.clouds.instance_count==Impacts.PUFFS and fx.bits.instance_count==Impacts.CHIPS,"pools keep their size")
		s.players.clear()
		for i in 700:fx._process(1./60.)
		check(!fx.views[0].visible and !fx.views[1].visible,"a quiet field draws nothing")
		fx.clear()
		f.queue_free();await process_frame
	print("IMPACTS ",done," checks, ",bad," failures")
	quit(int(bad>0))
