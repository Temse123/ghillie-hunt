class_name HuntMatch
extends RefCounted
const R=preload("res://resources/rules.gd")
const Ring=preload("res://scripts/game_modes/ring.gd")
const Referee=preload("res://scripts/game_modes/referee.gd")
const STALK=6
var rules:Dictionary
var scores:=[0.0,0.0,0.0]
var hill:=Vector2.ZERO
var owner:int=0
var zone:float
var hills:Array
var bases:Array
var flags:Array=[]
var elapsed:float=0.0
var left:float
var result:String=""
var phase:String="warmup"
var day:float=14
var peers:Dictionary
var event:Callable
var respawn:Callable
# Sends to one player only: tell.call(pid,kind,args). Only the host sets it.
var tell:Callable
var ring:=Ring.new()
var referee:=Referee.new()
# The round behind the hit that is being settled, so its range can be told.
var round_id:int=0

# Seconds the match waits for a dropped player when only one is left.
var hold:float=0
# Time ran out on a tie. Whoever takes the lead wins.
var extra:bool=false
const EXTRA=60.
var hurried:bool=false

func _init(r:Dictionary,players:Dictionary,notify:Callable,spawn:Callable)->void:
	rules=r;peers=players;event=notify;respawn=spawn
	zone=R.reach(r)
	hills=R.hills(r);bases=R.bases(r)
	left=r.minutes*60
	day=randf_range(0,24) if r.hour==24 else r.hour
	flags=[{},home(1),home(2)]
	ring.tell=whisper;referee.tell=whisper

func whisper(pid:int,kind:String,args:Array)->void:
	if tell.is_valid():tell.call(pid,kind,args)

# Everything the host announces passes by here, so shots and stones are counted.
func witness(kind:String,a:Array)->void:
	if phase!="live":return
	if kind=="shot":referee.fired(a[0],a[2],a[4],elapsed)
	elif kind=="stone":referee.log_of(a[0]).stones+=1

func home(t:int)->Dictionary:
	return {"pos":bases[t],"by":0,"timer":0.0}

func start()->void:
	phase="live"
	# People still loading come in later.
	var ids:=peers.keys().filter(func(id):return !peers[id].out)
	ids.shuffle()
	if rules.mode==4:
		var count:int=mini(rules.infected,ids.size()-1)
		for i in ids.size():peers[ids[i]].team=2 if i<count else 1
	if R.teamed(rules):
		var counts:=[0,0,0]
		for id in ids:
			var p=peers[id]
			if p.team==0 or counts[p.team]>=rules.team_size:p.team=1 if counts[1]<=counts[2] else 2
			counts[p.team]+=1
		if counts[1]*counts[2]==0:
			for i in ids.size():peers[ids[i]].team=i%2+1
	for p in peers.values():
		if !R.teamed(rules) and rules.mode!=4:p.team=0
		p.score=0;p.falls=0
		if !p.out:respawn.call(p)

func xy(p)->Vector2:
	return Vector2(p.position.x,p.position.z)

func drop(p)->void:
	for i in [1,2]:
		if flags[i].by==p.pid:
			flags[i].by=0;flags[i].pos=xy(p);flags[i].timer=rules["return"]

func hurt(q,shooter:int,power:Vector3,storm:bool=false)->void:
	if !q.alive() or phase=="over":return
	var p=peers.get(shooter)
	if !storm and (p==null or q.protection>0 or (p.team==q.team and p.team!=0)):return
	q.hp=0 if storm else q.hp-1
	if p!=null and !storm and phase=="live":referee.hit(shooter)
	if q.hp>0:return
	if phase=="practice":
		# Nothing counts in warm-up, and everyone is soon back.
		q.collision_layer=0;q.respawn=1.5;q.out=false
		event.call("down",[shooter,q.pid,power])
		return
	if p!=null:
		var worth:int=ring.points(shooter,q.pid,elapsed) if rules.mode==STALK else 1
		p.score+=worth
		if worth>1:whisper(shooter,"paid",[q.pid,worth])
		if phase=="live":referee.tagged(p,q,round_id,worth>1,elapsed,peers)
		# Enough to judge the shot by, nothing about where it came from.
		if rules.mode==STALK:whisper(q.pid,"shot_far",[referee.reach_of(round_id,p,q)])
		if rules.mode==2:scores[p.team]+=1
	q.falls+=1
	drop(q)
	q.collision_layer=0
	q.respawn=rules.respawn
	q.out=rules.mode==5
	if rules.mode==4:q.team=2
	event.call("down",[shooter,q.pid,power])
	if p!=null and rules.mode in [0,STALK] and p.score>=rules.limit:finish(p.callsign+" wins")

func finish(label:String)->void:
	if phase=="over":return
	result=label
	phase="over"
	left=12.0
	for pid in referee.crows.keys():referee.scatter(pid)
	if event.is_valid():event.call("debrief",[referee.card()])

func team_win(t:int)->void:
	finish("Draw" if t==0 else R.team(rules.mode,t)+" wins")

func time_up()->void:
	if rules.mode==4:team_win(1)
	elif R.teamed(rules):
		team_win(0 if int(scores[1])==int(scores[2]) else 1 if scores[1]>scores[2] else 2)
	else:
		var best:int=-1
		var label:="Draw"
		for p in peers.values():
			if p.out:continue
			if p.score>best:
				label=p.callsign+" wins";best=p.score
			elif p.score==best:label="Draw"
		finish(label)

func advance_clock(dt:float)->void:
	if rules.cycle>0:day=fposmod(day+dt*24.0/(rules.cycle*60.0),24)

func tick(dt:float)->void:
	advance_clock(dt)
	if phase=="over":
		left-=dt
		return
	for p in peers.values():
		if p.out:continue
		if p.hp<=0:
			p.respawn-=dt
			if p.respawn<=0:respawn.call(p)
		else:
			p.since_spawn+=dt;p.since_shot+=dt
			p.protection=maxf(0,p.protection-dt)
			p.bolt=maxf(0,p.bolt-dt)
			if p.reload>0:
				p.reload=maxf(0,p.reload-dt)
				if p.reload==0:p.magazine=p.full(rules)
	if phase!="live":return
	elapsed+=dt;left-=dt
	if peers.size()<2 and hold>0:
		hold-=dt
	elif peers.size()<2:
		finish("Waiting for friends")
		return
	referee.tick(peers,rules.get("restless",30),elapsed)
	if rules.mode==STALK:
		# Short matches have no slow middle part to speed up.
		var final:bool=rules.minutes>=4 and left<Ring.FINAL
		if final and !hurried:
			hurried=true;event.call("note",["Final two minutes   •   Reports every 10 seconds"])
		ring.tick(peers,elapsed,left if final else INF,rules.get("restless",30)>0)
	var counts:=[0,0,0]
	var in_hill:=[0,0,0]
	var last=null
	if rules.rotate>0:hill=hills[int(elapsed/rules.rotate)%hills.size()]
	if rules.mode==5:
		var f:=clampf((elapsed-7.0)/maxf(10.0,rules.minutes*.6*rules.shrink-7.0),0,1)
		zone=R.reach(rules)*(1-f)
	for p in peers.values():
		if !p.out:counts[p.team]+=1
		if !p.alive():continue
		last=p
		if rules.mode==1 and xy(p).distance_to(hill)<11:in_hill[p.team]+=1
		if rules.mode==5:
			p.danger=p.danger+dt if xy(p).length()>zone or zone<=0 else 0
			if p.danger>4:
				hurt(p,0,Vector3.UP,true)
				counts[p.team]-=1
	if rules.mode==1:
		owner=-1 if in_hill[1] and in_hill[2] else 1 if in_hill[1] else 2 if in_hill[2] else 0
		if owner>0 and in_hill[owner]>=rules.capture:scores[owner]+=dt
	if rules.mode==3:flags_tick(dt)
	if rules.mode==4 or R.teamed(rules):
		if counts[1]==0 or counts[2]==0:team_win(0 if counts[1]==counts[2] else 1 if counts[1] else 2)
		elif rules.mode!=5 and maxf(scores[1],scores[2])>=rules.limit:team_win(1 if scores[1]>scores[2] else 2)
	elif rules.mode==5 and counts[0]<=1:
		finish("Draw")
		for p in peers.values():
			if p.alive():result=p.callsign+" wins"
	if phase!="live":return
	if left<=0 and !extra and rules.mode not in [4,5] and tied():
		extra=true;left=EXTRA
		event.call("note",["Overtime   •   Next to take the lead wins"])
	elif left<=0 or extra and !tied():time_up()

func tied()->bool:
	if R.teamed(rules):return int(scores[1])==int(scores[2])
	var best:=[]
	for p in peers.values():
		if !p.out:best.append(p.score)
	best.sort()
	return best.size()>1 and best[-1]==best[-2]

func flags_tick(dt:float)->void:
	for t in [1,2]:
		var f:Dictionary=flags[t]
		if f.timer>0:
			f.timer-=dt
			if f.timer<=0:
				flags[t]=home(t);continue
		for p in peers.values():
			if !p.alive():continue
			if f.by==p.pid:
				f.pos=xy(p)
				var own:Dictionary=flags[p.team]
				if f.pos.distance_to(bases[p.team])<3.2 and !own.by and own.timer<=0:
					scores[p.team]+=1
					flags[t]=home(t)
					event.call("note",[p.callsign+" captured the flag"])
				break
			if !f.by and f.pos.distance_to(xy(p))<2.1:
				if p.team==t and f.timer>0:
					flags[t]=home(t);break
				if p.team!=t:
					f.by=p.pid;f.timer=0;f.pos=xy(p)
					event.call("note",[p.callsign+" took the flag"])
					break

func snapshot()->Array:
	return [phase,left,day,scores,hill,owner,flags,zone,result,elapsed,extra]
func receive(a:Array)->void:
	phase=a[0];left=a[1];day=a[2];scores=a[3];hill=a[4];owner=a[5];flags=a[6];zone=a[7];result=a[8];elapsed=a[9];extra=a[10]
