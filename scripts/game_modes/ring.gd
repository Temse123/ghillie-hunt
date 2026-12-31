class_name ContractRing
extends RefCounted
# Contracts for Stalk. Everyone on their feet stands in one ring and hunts the next
# in line, so each hunter is hunted by exactly one other. Whoever falls or leaves
# drops out and the ring closes; whoever arrives is let in between two others.
const PAY=3
const EVERY=25.
const FIRST=4.
const GRACE=4.
const BANDS=[60.,130.]
var order:Array=[]
var lives:={}
# Owner to {target, since, next report, times moved on by an arrival}.
var held:={}
# A contract that an arrival replaced still pays for a moment, for a round in the air.
var grace:={}
var stalker:={}
var tell:Callable

func points(shooter:int,victim:int,clock:float)->int:
	if held.has(shooter) and held[shooter].target==victim:return PAY
	if grace.has(shooter) and grace[shooter][0]==victim and clock<=grace[shooter][1]:return PAY
	return 1

func remove(pid:int,clock:float)->void:
	var i:=order.find(pid)
	if order.size()>1:stalker[pid]=order[i-1]
	order.remove_at(i);lives.erase(pid)
	if held.has(pid):
		grace[pid]=[held[pid].target,clock+GRACE]
		held.erase(pid)

func insert(pid:int,life:int,clock:float)->void:
	# Take the place behind whoever loses the least by a new contract, but not
	# always the same one, and not the hunter who had this one just now.
	var spot:=order.size()
	var best:=-INF
	for i in order.size():
		var before:int=order[i]
		var h:Dictionary=held.get(before,{})
		var value:float=h.get("since",clock)-60.*h.get("moved",0)+randf()
		if order.size()>1 and stalker.get(pid,0)==before:value-=100000.
		if value>best:best=value;spot=i+1
	order.insert(spot,pid);lives[pid]=life

func repair(peers:Dictionary,clock:float)->void:
	var arrived:={}
	var dropped:=[]
	for pid in order.duplicate():
		var p=peers.get(pid)
		if p==null or !p.alive() or p.life!=lives[pid]:remove(pid,clock);dropped.append(pid)
	var fresh:=peers.values().filter(func(p):return p.alive() and !lives.has(p.pid))
	fresh.shuffle()
	for p in fresh:insert(p.pid,p.life,clock);arrived[p.pid]=true
	for pid in dropped:
		if peers.has(pid) and !lives.has(pid):tell.call(pid,"contract",[0,-1,-1])
	for i in order.size():
		var pid:int=order[i]
		var target:int=order[(i+1)%order.size()] if order.size()>1 else 0
		var h:Dictionary=held.get(pid,{})
		if h.get("target",-1)==target:continue
		var bumped:bool=!h.is_empty() and lives.has(h.target) and arrived.has(target)
		if bumped:grace[pid]=[h.target,clock+GRACE]
		held[pid]={"target":target,"since":clock,"next":clock+FIRST,"moved":h.moved+1 if bumped else 0}
		tell.call(pid,"contract",[target,-1,-1])

# Rough whereabouts: one of eight directions and one of three distances.
static func sector(from:Vector3,to:Vector3)->Array:
	var way:=Vector2(to.x-from.x,to.z-from.z)
	var far:=way.length()
	return [posmod(roundi(atan2(way.x,-way.y)/(PI/4)),8),0 if far<BANDS[0] else 1 if far<BANDS[1] else 2]

func tick(peers:Dictionary,clock:float)->void:
	repair(peers,clock)
	for pid in held:
		var h:Dictionary=held[pid]
		if h.target==0 or clock<h.next:continue
		h.next=clock+EVERY
		tell.call(pid,"contract",[h.target]+sector(peers[pid].position,peers[h.target].position))
