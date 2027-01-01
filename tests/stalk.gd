extends SceneTree
# Stalk's contract ring, crows, medals and the card, with 2 to 16 simulated players
# in one process: tags, respawns, leaving and joining, for thousands of steps.
const Mode=preload("res://scripts/game_modes/match.gd")
const R=preload("res://resources/rules.gd")
const Pawn=preload("res://scenes/hunter.tscn")
const Ring=preload("res://scripts/game_modes/ring.gd")
var bad:=0
var checks:=0
var players:={}
var news:Array=[]
var heard:Array=[]
var r:Dictionary
var rng:=RandomNumberGenerator.new()
var serial:=100
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if !ok:bad+=1;printerr("FAIL  ",what)
func spawn(p)->void:
	p.deploy(Vector3(rng.randf_range(-110,110),1,rng.randf_range(-110,110)),r);p.protection=0
func tell(pid:int,kind:String,a:Array)->void:news.append([pid,kind,a])
func said(kind:String,pid:int=-1)->Array:return news.filter(func(n):return n[1]==kind and (pid<0 or n[0]==pid))
func arrive(id:int)->void:
	var p=Pawn.instantiate();p.pid=id;p.callsign="H%d"%id;players[id]=p;root.add_child(p)
func leave(id:int)->void:
	players[id].queue_free();players.erase(id)
func begin(n:int,extra:Dictionary={}):
	for id in players.keys():leave(id)
	news.clear();heard.clear()
	r=R.DEFAULT.merged(extra,true)
	for i in n:arrive(i+1)
	var m=Mode.new(r,players,func(k,a):heard.append([k,a]),spawn)
	m.tell=tell
	m.start()
	return m
# Everybody alive has one living target other than themselves, and one hunter.
func sound_ring(m,label:String)->void:
	var up:=players.values().filter(func(p):return p.alive())
	if up.size()<2:return
	var hunted:={}
	var ok:bool=m.ring.held.size()==up.size()
	for p in up:
		var t:int=m.ring.held.get(p.pid,{"target":0}).target
		if t==p.pid or !players.has(t) or !players[t].alive() or hunted.has(t):ok=false
		hunted[t]=true
	# One ring, not several: following it from anyone reaches everyone.
	var at:int=up[0].pid
	for i in up.size():at=m.ring.held.get(at,{"target":0}).target
	var seen:={}
	for i in up.size():seen[at]=true;at=m.ring.held.get(at,{"target":0}).target
	if !ok or seen.size()!=up.size():check(false,label+" "+str(m.ring.order))
	else:checks+=1
func rough(n:int)->void:
	var m=begin(n,{"limit":100000,"minutes":60,"respawn":2.})
	var next:=n+1
	var paid:=0;var total:=0
	var changes:=0
	for step in 6000:
		m.tick(1/20.)
		sound_ring(m,"%d players step %d"%[n,step])
		if rng.randf()<.03:
			var up:=players.values().filter(func(p):return p.alive())
			if up.size()>1:
				var a=up[rng.randi()%up.size()];var b=a
				while b==a:b=up[rng.randi()%up.size()]
				if rng.randf()<.5:b=players[m.ring.held[a.pid].target]
				var right:bool=m.ring.held[a.pid].target==b.pid
				var old:int=a.score
				var late:int=m.ring.grace.get(a.pid,[0,0])[0]
				m.hurt(b,a.pid,Vector3.ZERO)
				if right:paid+=1
				total+=1
				check(a.score-old==3 if right else a.score-old==1 or late==b.pid,"score for a tag")
		if n>2 and rng.randf()<.01 and players.size()>2:
			leave(players.keys()[rng.randi()%players.size()])
		if n>2 and rng.randf()<.012 and players.size()<n:
			arrive(next);next+=1
			players[next-1].out=rng.randf()<.5
			if !players[next-1].out:spawn(players[next-1])
		for p in players.values():
			if p.out and rng.randf()<.02:spawn(p)
	check(m.phase=="live","still going with %d"%n)
	# Nobody is told anything but a name, a direction and a distance band.
	for x in said("contract"):
		if x[2].size()!=3 or !(x[2][1] in range(-1,8)) or !(x[2][2] in range(-1,3)):check(false,"contract says too much "+str(x))
		if x[2][0]==x[0]:check(false,"own contract")
	print("%2d players: %d tags, %d contracts, %d notes, %d sectors"%[n,total,paid,said("contract").size(),said("contract").filter(func(x):return x[2][1]>=0).size()])
func wait(m,time:float,moving=null,speed:float=0.)->void:
	for i in roundi(time*20):
		if moving:moving.position.x+=speed/20.
		m.tick(1/20.)
func shoot(m,p,id:int)->void:
	p.since_shot=0;m.witness("shot",[p.pid,p.gun,p.position,Vector3.FORWARD,id])
func run()->void:
	rng.seed=8
	for n in [2,3,5,16]:rough(n)
	# A clean duel.
	var m=begin(2)
	m.tick(.05)
	var a=players[1];var b=players[2]
	check(m.ring.held[1].target==2 and m.ring.held[2].target==1,"two players hold each other")
	check(said("contract").all(func(x):return x[2][1]==-1),"no sector at once")
	a.position=Vector3.ZERO;b.position=Vector3(60,0,-60)
	wait(m,5.)
	check(said("contract",1).back()[2]==[2,1,1],"north-east, middle distance "+str(said("contract",1)))
	check(said("contract",2).back()[2]==[1,5,1],"and south-west the other way")
	var count:=said("contract",1).size()
	wait(m,20.);check(said("contract",1).size()==count,"nothing more for a while")
	wait(m,6.);check(said("contract",1).size()==count+1,"then a new one")
	m.hurt(b,1,Vector3.ZERO)
	check(a.score==3 and said("paid",1).size()==1,"a contract is worth three")
	var far:=said("shot_far")
	check(far.size()==1 and far[0][0]==b.pid and far[0][2].size()==1 and far[0][2][0] is int and far[0][2][0]%5==0,"the tagged hunter alone learns a rounded distance "+str(far))
	check(R.DEFAULT.respawn==10. and R.RESPAWN[0]==3. and !R.DEFAULT.tracers,"stalk waits ten seconds, tracers off")
	m.tick(.05)
	check(said("contract",1).back()[2][0]==0,"nobody to hunt while they are down")
	b.respawn=.01;m.tick(.05);m.tick(.05)
	check(said("contract",1).back()[2][0]==2 and said("contract",2).back()[2][0]==1,"and on again")
	leave(2);m.tick(.05)
	check(m.phase=="over" and heard.back()[0]=="debrief","alone, the match ends with a card")
	# Win score and time.
	m=begin(3,{"limit":6});m.tick(.05)
	for i in 2:
		var t:int=m.ring.held[1].target
		m.hurt(players[t],1,Vector3.ZERO);m.tick(.05)
	check(m.phase=="over" and m.result=="H1 wins","six points end it")
	m=begin(3);m.tick(.05);m.hurt(players[2],3,Vector3.ZERO);m.left=.01;m.tick(.05)
	check(m.phase=="over" and m.result=="H3 wins","so does the clock")
	# A round in the air when an arrival takes the contract over still counts.
	m=begin(2);m.tick(.05);arrive(3);spawn(players[3]);m.tick(.05)
	var changed:int=1 if m.ring.held[1].target==3 else 2
	m.hurt(players[3-changed],changed,Vector3.ZERO)
	check(players[changed].score==3,"the replaced contract pays for a moment")
	# Sectors.
	for i in 8:
		var way:=Vector3(sin(i*PI/4+.3),0,-cos(i*PI/4+.3))
		check(Ring.sector(Vector3(5,0,5),Vector3(5,0,5)+way*200.)==[i,2],"sector %d"%i)
	crows()
	medals()
	pace()
	# The other modes know neither contracts nor their pay.
	m=begin(4,{"mode":0});m.tick(.05);m.hurt(players[2],1,Vector3.ZERO);m.tick(.05)
	check(players[1].score==1 and said("contract").is_empty(),"free for all is as it was")
	# Rules from an older version.
	var old:=R.DEFAULT.duplicate()
	for id in ["wind","signs","restless","glint"]:old.erase(id)
	old.mode=0;old.hopping=1;old.weather=9;old.stamina=NAN
	var full:=R.complete(old)
	check(full.mode==0 and full.restless==30 and full.signs and full.wind==1 and full.hopping is bool and full.hopping and full.weather==2 and full.stamina==R.DEFAULT.stamina,"old rules are filled in")
	check(R.complete({}).hash()==R.DEFAULT.hash(),"and empty ones become the defaults")
	Mode.new(old,{},Callable(),Callable())
	print("STALK ",checks," checks, ",bad," failed")
	quit(mini(bad,1))
# Staying put, the last two minutes, and a tie when time runs out.
func pace()->void:
	var m=begin(2);m.tick(.05)
	var a=players[1];var b=players[2]
	a.position=Vector3.ZERO;b.position=Vector3(90,0,0)
	var moving:=func(seconds:float)->int:
		var n:=said("contract",1).size()
		for i in int(seconds/10.):a.position.z=40. if i%2 else -40.;wait(m,10.)
		return said("contract",1).size()-n
	moving.call(50.);check(said("settled").is_empty(),"fifty seconds in one place are fine")
	moving.call(20.);check(said("settled")==[[2,"settled",[true]]],"a minute is noticed, and only they are told "+str(said("settled")))
	var often:int=moving.call(60.);check(often in [4,5,6],"their hunter hears more often: %d in a minute"%often)
	check(said("contract",2).back()[2].size()==3,"and learns nothing else")
	b.position=Vector3(90,0,30);wait(m,.2);check(said("settled",2).back()[2]==[false],"moving on ends it")
	m.left=119.;wait(m,.2);check(heard.any(func(e):return e[0]=="note" and str(e[1][0]).begins_with("Final")),"the end is announced")
	b.position=Vector3(90,0,90)
	var last:int=moving.call(50.);check(last in [4,5,6],"reports every ten seconds at the end: %d"%last)
	# Everyone at nothing is a tie too.
	m.left=.01;m.tick(.05);check(m.phase=="live" and m.extra and m.left>59.,"a tie goes to overtime")
	m.hurt(a,2,Vector3.ZERO);m.tick(.05);check(m.phase=="over" and m.result=="H2 wins","the next tag wins")
	m=begin(2);m.tick(.05);m.left=.01;m.tick(.05);wait(m,61.);check(m.phase=="over" and m.result=="Draw","overtime ends as well")
	m=begin(4,{"mode":2});m.tick(.05);m.scores=[0.,2.,1.];m.left=.01;m.tick(.05);check(m.phase=="over" and !m.extra,"a lead needs no overtime")
func crows()->void:
	var m=begin(3);var a=players[1];var b=players[2];var c=players[3]
	a.position=Vector3.ZERO;b.position=Vector3(100,0,0);c.position=Vector3(0,0,220)
	wait(m,60.)
	check(said("crows").is_empty() and said("restless").is_empty(),"waiting without firing brings nothing")
	shoot(m,a,1);wait(m,19.)
	check(said("restless").is_empty(),"no warning yet")
	wait(m,2.);check(said("restless",1).size()==1 and said("restless").size()==1,"a warning to that hunter alone")
	shoot(m,a,2)
	wait(m,7.);check(said("crows").is_empty(),"crows not yet")
	wait(m,3.);check(said("crows",1).size()==1 and said("crows",2).size()==1 and said("crows",3).is_empty(),"then crows for those near, a second round did not put them off")
	c.position=Vector3(0,0,120);wait(m,1.);check(said("crows",3).size()==1,"and for whoever comes near")
	a.position.x=16.;wait(m,.2);check(said("crows").filter(func(x):return !x[2][2]).size()==3 and m.referee.crows.is_empty(),"moving on ends it for all")
	a.position.x=0.;wait(m,60.);check(said("crows").size()==6,"coming back without firing is fine")
	news.clear();shoot(m,a,3);wait(m,10.);a.position.x=20.;wait(m,60.)
	check(news.filter(func(x):return x[1] in ["crows","restless"]).is_empty(),"shoot and move is never punished")
	shoot(m,a,4);wait(m,35.);m.hurt(a,2,Vector3.ZERO);wait(m,.2)
	check(m.referee.crows.is_empty() and !said("crows").back()[2][2],"a tag ends them")
	m=begin(2,{"restless":0});shoot(m,players[1],1);wait(m,90.);check(said("crows").is_empty() and said("restless").is_empty(),"off at zero")
	m=begin(2);m.phase="practice";shoot(m,players[1],1);wait(m,90.);check(said("crows").is_empty() and heard.is_empty() and said("contract").is_empty(),"nothing of it in warm-up")
func tag(m,a,b,far:float,id:int)->String:
	news.clear()
	if !b.alive():spawn(b);m.tick(.05)
	b.position=a.position+Vector3(0,0,-far)
	shoot(m,a,id);m.round_id=id
	m.hurt(b,a.pid,Vector3.ZERO)
	var got:=said("medal",a.pid)
	for x in said("medal"):check(x[2][2]==(roundi(far) if x[0]==a.pid else 0),"only the owner learns the distance")
	return got[0][2][1] if got else ""
func medals()->void:
	var m=begin(3,{"limit":999,"minutes":60});var a=players[1];var b=players[2]
	a.position=Vector3.ZERO;wait(m,1.)
	check(tag(m,a,b,40.,1)=="","an ordinary tag earns none")
	wait(m,20.);check(tag(m,a,b,150.,2)=="long","long shot")
	wait(m,20.);check(tag(m,a,b,8.,3)=="close","close stalk")
	wait(m,2.);check(tag(m,a,b,8.,4)=="","not straight after another round")
	wait(m,20.);a.running=true;m.tick(.05);a.running=false;check(tag(m,a,b,8.,5)=="","nor after a sprint")
	wait(m,20.)
	if !b.alive():spawn(b);m.tick(.05)
	shoot(m,b,6);check(tag(m,a,b,40.,7)=="counter","counter-sniper")
	spawn(a);m.tick(.05);check(tag(m,a,b,80.,8)=="cold","cold bore")
	a.position.x+=50.;check(tag(m,a,b,40.,9)=="ghost","ghost")
	a.position.x+=50.;check(tag(m,a,b,40.,10)=="","once a life")
	m.witness("stone",[1,Vector3.ZERO,Vector3.ZERO])
	var line:Array=m.referee.card()[1]
	check(line[0]==150 and line[1]==8 and line[2]==9 and line[3]==9 and line[4]==1,"card "+str(line))
