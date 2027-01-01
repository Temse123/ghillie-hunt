extends SceneTree
const Mode=preload("res://scripts/game_modes/match.gd")
const R=preload("res://resources/rules.gd")
const Pawn=preload("res://scenes/hunter.tscn")
const Shots=preload("res://scripts/combat/flight.gd")
var players:Dictionary={}
var r:=R.DEFAULT.duplicate()
var checks:int=0
var hits:Array=[]
var errors:int=0
func _initialize()->void:call_deferred("run")
func spawn(p)->void:
	p.deploy(Vector3(p.pid*3,1,0),r)
	p.protection=0
func note(_k,_args)->void:pass
func verify(cond:bool,s:String)->void:
	checks+=1
	if !cond:
		printerr("FAIL ",s);errors+=1
func impact(s,d)->void:hits.append([s.age,d.collider])
func run()->void:
	for i in range(1,5):
		var p=Pawn.instantiate()
		p.pid=i;p.callsign="Test"+str(i)
		players[i]=p;root.add_child(p)
	var a=players[1]
	var b=players[2]
	for m in R.MODES.size():
		r.mode=m;r.limit=1
		for p in players.values():p.team=0;p.out=false
		var mode=Mode.new(r,players,note,spawn)
		mode.start()
		if m in [1,2,3]:
			for p in players.values():p.team=1 if p.pid%2 else 2
		if m in [0,2,6]:mode.hurt(b,1,Vector3.ONE)
		if m==1:
			for p in players.values():p.position=Vector3(20,0,0)
			a.position=Vector3.ZERO;b.position=Vector3.ZERO;mode.tick(.5)
			verify(mode.owner==-1 and mode.scores[1]==0,"contested hill")
			b.position.x=25;mode.tick(1)
		if m==3:
			a.position=Vector3(mode.bases[2].x,1,mode.bases[2].y);mode.tick(.1)
			verify(mode.flags[2].by==1,"pickup")
			mode.drop(a);a.position.x=0;mode.tick(16)
			verify(!mode.flags[2].by and mode.flags[2].timer==0,"flag return")
			a.position=Vector3(mode.bases[2].x,1,mode.bases[2].y);mode.tick(.1);a.position=Vector3(mode.bases[1].x,1,mode.bases[1].y)
		if m==4:
			var infected:int
			for p in players.values():
				if p.team==2:infected=p.pid
			for p in players.values():
				if p.team==1:mode.hurt(p,infected,Vector3.ZERO)
		if m==5:
			for p in players.values():
				if p!=a:mode.hurt(p,1,Vector3.ZERO)
			verify(b.out,"one life")
		mode.tick(.1)
		verify(mode.phase=="over" and mode.result!="Draw",R.MODES[m])
		print(R.MODES[m]," -> ",mode.result)
	for p in players.values():p.team=0;spawn(p)
	a.position=Vector3.ZERO;a.yaw=0
	var flight=Shots.new()
	for g in 3:
		var short_time:float
		a.gun=g
		for d in [12,70]:
			hits.clear()
			b.position=Vector3(0,0,-d)
			await physics_frame
			flight.launch(a,a.get_world_3d(),r)
			verify(hits.is_empty(),"not hitscan")
			for i in 60:flight.advance(1.0/60,impact)
			verify(hits.size()==1 and hits[0][1]==b,"single impact")
			if hits.size():
				if d==12:short_time=hits[0][0]
				else:verify(hits[0][0]>short_time,"distance travel time")
		print("Rifle ",g," travel 12/70 m ",short_time," ",hits)
	hits.clear()
	flight.launch(a,a.get_world_3d(),r)
	b.position.x=7.0
	await physics_frame
	for i in 60:flight.advance(1.0/60,impact)
	verify(hits.is_empty(),"moving target escapes")
	print("RULES ",checks," checks ",errors," failed")
	quit(errors)
