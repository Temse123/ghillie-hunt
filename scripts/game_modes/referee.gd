class_name FieldReferee
extends RefCounted
# What the host keeps an eye on in every mode: crows over a hunter who fires and
# stays put, medals for good fieldcraft, and the figures for the card at the end.
const LEASH=15.
const WARNING=10.
const SEEN=150.
const LONG=120.
const COLD=60.
const CLOSE=12.
const MOVED=40.
const RECENT=8.
var tell:Callable
var logs:={}
var rounds:={}
# Hunter to {at, told}. Told are the players who know, so late ones hear of it too.
var crows:={}
var beat:=0.

func log_of(pid:int)->Dictionary:
	return logs.get_or_add(pid,{"shots":0,"hits":0,"stones":0,"longest":0.,"closest":0.,"contracts":0,"tags":0,"life":-1,"rounds":0,"run":-99.,"shot":-99.,"spot":{},"streak":0,"place":Vector3.ZERO,"clean":true})

func fired(pid:int,from:Vector3,id:int,clock:float)->void:
	var o:=log_of(pid)
	o.shots+=1;o.rounds+=1
	rounds[id]={"from":from,"time":clock,"life":o.life,"first":o.rounds==1,"calm":clock-o.run>RECENT and clock-o.shot>RECENT}
	o.shot=clock
	# Another round from the same place does not start the wait again.
	if o.spot.is_empty() or flat(o.spot.at,from)>LEASH:
		scatter(pid)
		o.spot={"at":from,"since":clock,"warned":false}

static func flat(a:Vector3,b:Vector3)->float:return Vector2(a.x-b.x,a.z-b.z).length()

# How far a round had come, to the nearest 5 m.
func reach_of(id:int,p,q)->int:
	return maxi(5,roundi(rounds.get(id,{}).get("from",p.position).distance_to(q.position)/5.)*5)

func hit(pid:int)->void:log_of(pid).hits+=1

# Called for every tag, before the match can end on it.
func tagged(p,q,id:int,paid:bool,clock:float,peers:Dictionary)->String:
	var o:=log_of(p.pid)
	var shot:Dictionary=rounds.get(id,{})
	var from:Vector3=shot.get("from",p.position)
	var far:=from.distance_to(q.position)
	o.tags+=1;o.contracts+=int(paid)
	o.longest=maxf(o.longest,far)
	o.closest=far if o.closest==0. else minf(o.closest,far)
	if shot.is_empty():return ""
	var medal:=""
	var same:bool=shot.life==o.life and p.alive()
	if same:
		o.streak=o.streak+1 if o.streak==0 or flat(o.place,from)>=MOVED else 1
		o.place=from
	if same and o.streak==2 and o.clean:medal="ghost"
	elif far>=LONG:medal="long"
	elif far<=CLOSE and shot.calm:medal="close"
	elif far>=CLOSE*2. and clock-log_of(q.pid).shot<RECENT:medal="counter"
	elif shot.first and far>=COLD:medal="cold"
	# Only the hunter who earned it learns the distance.
	if medal:
		for pid in peers:tell.call(pid,"medal",[p.pid,medal,roundi(far) if pid==p.pid else 0])
	return medal

func scatter(pid:int)->void:
	if !crows.has(pid):return
	var c:Dictionary=crows[pid]
	crows.erase(pid)
	for id in c.told:tell.call(id,"crows",[pid,c.at,false])

func tick(peers:Dictionary,patience:float,clock:float)->void:
	for pid in logs.keys():
		if !peers.has(pid):scatter(pid);logs.erase(pid)
	for id in rounds.keys():
		if clock-rounds[id].time>12.:rounds.erase(id)
	for p in peers.values():
		var o:=log_of(p.pid)
		if o.life!=p.life or !p.alive():
			if !o.spot.is_empty():calm(p.pid,o)
			if o.life!=p.life:o.life=p.life;o.rounds=0;o.streak=0;o.clean=true;o.run=-99.;o.shot=-99.
			continue
		if p.running or p.sliding>0.:o.run=clock
		if o.spot.is_empty():continue
		if patience<=0. or flat(o.spot.at,p.position)>LEASH:calm(p.pid,o);continue
		var stay:float=clock-o.spot.since
		if !o.spot.warned and stay>=maxf(patience*.5,patience-WARNING):
			o.spot.warned=true
			tell.call(p.pid,"restless",[maxf(.1,patience-stay)])
		if stay>=patience and !crows.has(p.pid):
			crows[p.pid]={"at":o.spot.at,"told":{}};o.clean=false;beat=clock
	if crows.is_empty() or clock<beat:return
	beat=clock+.5
	for pid in crows:
		for q in peers.values():
			if !crows[pid].told.has(q.pid) and (q.pid==pid or flat(crows[pid].at,q.position)<SEEN):
				crows[pid].told[q.pid]=true
				tell.call(q.pid,"crows",[pid,crows[pid].at,true])

func calm(pid:int,o:Dictionary)->void:
	if o.spot.warned:tell.call(pid,"restless",[0.])
	o.spot={};scatter(pid)

# Longest and closest tag, rounds fired, rounds that hit, stones, contracts.
func card()->Dictionary:
	var out:={}
	for pid in logs:
		var o:Dictionary=logs[pid]
		out[pid]=[roundi(o.longest),roundi(o.closest),o.shots,o.hits,o.stones,o.contracts]
	return out
