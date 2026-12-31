class_name Fauna
extends Node3D
# Everything alive in the valley. The host decides what each animal does and
# sends compact updates, so every player sees the same ones. They are not
# targets: nothing here has a collider and shots pass straight through.
# They are the sniper's tripwire. They ignore a hunter who lies still or crawls
# in cover, and give away one who hurries, shoots or throws something.
enum {IDLE,GRAZE,WALK,ALERT,RUN,FLY,REST,DRINK,SWIM,CLIMB,AWAY}
enum {DEER,RABBIT,PHEASANT,FOX,BOAR,BADGER,SQUIRREL,DUCK,CROW,OWL}
signal cry(key:String,at:Vector3,volume:float)
# How many live on the 256 m field, and how many keep together.
const NUMBERS=[24,22,9,4,7,3,5,6,6,2]
const TROOP=[4,3,2,1,4,1,1,3,3,1]
const FLOCKS=42
const WALKING=[1.2,1.5,.62,1.1,.95,.75,1.5,.45,.55,0.]
const FLEEING=[6.7,6.3,3.2,6.4,5.6,3.7,4.4,1.,1.,0.]
# Speed in the air, height over the ground and how far a scare carries them.
const WINGS={PHEASANT:[10.5,4.6,44.],DUCK:[12.,10.,90.],CROW:[9.5,11.,80.],OWL:[5.2,3.1,40.]}
# Metres at which a sprinting hunter is noticed. Slower movement scales it down.
const HEARING=[34.,19.,15.,30.,27.,17.,16.,24.,28.,12.]
const FLOCK_HEARING=18.
# Beasts farther than this from every hunter think and step less often.
const NEARBY=90.
# One packet never holds more than this many bytes.
const PACKET=1100
const NOWHERE=Vector2(INF,INF)

class Beast:
	var kind:int
	var id:int
	var herd:int
	var leader:Beast
	var pos:Vector3
	var yaw:float
	var state:=0
	var timer:=0.
	var goal:Vector2
	var heading:=0.
	var pace:=0.
	var lift:=0.
	var clock:=0.
	var view
	# Where it is travelling to, over several walks, and what for.
	var trip:=NOWHERE
	var errand:=GRAZE
	var home:Vector2
	var nerve:=0.
	var upset:=false
	var near:=false
	var roving:=false
	var mind:=0.
	var last:=0.
	var wake:=0
	# What the other machines were told last.
	var told:=Vector2.ZERO
	var told_going:=Vector2.ZERO
	var told_yaw:=0.
	var told_lift:=0.
	var told_state:=-1
	var told_at:=-99.
	var again:=0
	var seen:Vector3
	var drift:Vector3
	var age:=0.
	var high:=0.
	var fresh:=true

class Flock:
	var id:int
	var size:=4
	var at:=0
	var to:=0
	var t:=1.
	var dur:=1.
	var rest:=0.
	var song:=8.
	var again:=0
	var told_at:=-99.
	var fresh:=true

# Crows gathered over one spot.
class Ring:
	var key:int
	var at:Vector3
	var mid:Vector3
	var age:=0.
	var gone:=0.
	var on:=true
	var caw:=.4

var land
var lead:=true:
	set(v):
		if lead==v:return
		lead=v;pending.clear()
		# A guest's animals wait for the host's word. A host takes over from here.
		for b in beasts:b.fresh=!v;b.last=clock;b.mind=0.;b.wake=0;b.roving=true;b.drift=Vector3.ZERO
		for f in flocks:f.fresh=!v
# Supplies the hunters the animals can notice. Empty on the menu.
var people:Dictionary={}:
	set(v):people=v;greeted.clear();shelter.clear()
# Tells the hour of the day. Without it the animals keep to a calm morning.
var sky:Callable
var hour:=7.5
var beasts:Array[Beast]=[]
var flocks:Array[Flock]=[]
var rings:Array[Ring]=[]
var perches:Array[Vector3]=[]
var banks:Array[Vector2]=[]
# Tree trunks by 8 m square, for the squirrels: x, visible radius, z.
var trunks:Dictionary={}
var rng:=RandomNumberGenerator.new()
var barks:Dictionary={}
var clock:=0.
var ticks:=0
var birds
var pools
var draw:=false
var ear:=Vector3.INF
# Hunters who can be noticed this tick.
var ears:PackedVector3Array=[]
var loud:PackedFloat32Array=[]
var who:Array=[]
var shelter:Dictionary={}
# Alarms on their way to a neighbour: time, beast or flock, from, level, hop.
var pending:Array=[]
var troops:Dictionary={}
var delta:Array[PackedByteArray]=[]
var greeted:Dictionary={}
# Half-metre squares that can be walked on, worked out when first asked for.
var free:=PackedByteArray()
var side:=0
var half:=0.

func populate(valley,visual:bool)->void:
	land=valley;draw=visual
	half=ceilf(land.plan.corner if land.plan else land.radius)+3.
	side=int(half*4.);free.resize(side*side)
	rng.seed=7741+int(land.radius)+land.map*31
	find_perches();find_banks();find_trunks()
	var scale_n:=pow(land.radius/128.,1.3)
	if visual:
		pools=preload("res://scripts/world/critter.gd").Pools.new()
		add_child(pools)
	var herd:=0
	for kind in NUMBERS.size():
		var first:Beast
		var left:=0
		for i in roundi(NUMBERS[kind]*scale_n):
			var b:=Beast.new()
			b.kind=kind;b.id=beasts.size()
			if left<=0:
				first=b;herd+=1
				left=TROOP[kind]+(rng.randi_range(-1,1) if TROOP[kind]>1 else 0)
			else:b.leader=first
			left-=1;b.herd=herd
			if !troops.has(herd):troops[herd]=[]
			troops[herd].append(b)
			beasts.append(b)
			settle(b)
			if visual:
				b.view=preload("res://scripts/world/wildlife.gd").new() if kind==DEER else preload("res://scripts/world/critter.gd").new()
				add_child(b.view);b.view.place(land,b)
	var count:=mini(roundi(FLOCKS*scale_n),int(perches.size()/2.2))
	var total:=roundi(FLOCKS*scale_n*4.)
	for i in count:
		var f:=Flock.new()
		f.id=i;f.at=(i*perches.size())/count;f.to=f.at
		f.size=total*(i+1)/count-total*i/count
		f.song=rng.randf_range(2.,40.)
		flocks.append(f)
	if visual:
		pools.prepare()
		birds=preload("res://scripts/world/songbirds.gd").new()
		add_child(birds);birds.gather(self)
	rng.randomize()

# Bushes make the perches. The plant list is the same on every machine.
func find_perches()->void:
	var order:=RandomNumberGenerator.new()
	order.seed=4019+land.map
	var limit:=mini(250,roundi(130*pow(land.radius/128.,1.5)))
	var spots:Array=[]
	for c in land.cover:
		if c.y==3 and land.beyond(c.x,c.z)<-9.:spots.append(c)
	if spots.is_empty():return
	var gap:float=land.radius*1.15/sqrt(limit)
	var taken:={}
	# Where bushes are scarce, let them stand closer together.
	for tries in 9000:
		if perches.size()>=limit:break
		if tries==5000:gap*=.6
		var c:Vector3=spots[order.randi()%spots.size()]
		var key:=Vector2i(floori(c.x/16.),floori(c.z/16.))
		var ok:=true
		for x in range(-1,2):
			for z in range(-1,2):
				for o in taken.get(key+Vector2i(x,z),[]):
					if Vector2(c.x-o.x,c.z-o.z).length_squared()<gap*gap:ok=false
		if !ok:continue
		var at:=Vector3(c.x,land.floor_at(c.x,c.z),c.z)
		if !taken.has(key):taken[key]=[]
		taken[key].append(at);perches.append(at)

# Dry places at the edge of the water where an animal can stand and drink.
func find_banks()->void:
	var tries:Array[Vector2]=[]
	for p in land.pools:
		for i in 14:tries.append(Vector2(p.x,p.y)+Vector2.from_angle(i*TAU/14.)*(p.z+.75))
	if !land.plan:
		for z in range(int(land.pond.y)+10,int(land.radius)-6,7):
			for s in [-1.95,1.95]:tries.append(Vector2(land.stream_x(z)+s,z))
	for pt in tries:
		if open(pt.x,pt.y) and land.water_distance(pt.x,pt.y)<1.5:banks.append(pt)

func find_trunks()->void:
	for c in land.cover:
		if c.y>=3:continue
		for item in land.cells.get(Vector2i(floori(c.x/8.),floori(c.z/8.)),[]):
			if item.x==c.x and item.z==c.z:
				var key:=Vector2i(floori(c.x/8.),floori(c.z/8.))
				if !trunks.has(key):trunks[key]=[]
				trunks[key].append(Vector3(c.x,item.y*(.67 if c.y==1 else .76),c.z))

func nearest_trunk(at:Vector2,reach:float)->Vector3:
	var best:=reach
	var found:=Vector3.INF
	for x in range(floori((at.x-reach)/8.),floori((at.x+reach)/8.)+1):
		for z in range(floori((at.y-reach)/8.),floori((at.y+reach)/8.)+1):
			for t in trunks.get(Vector2i(x,z),[]):
				var d:=at.distance_to(Vector2(t.x,t.z))
				if d<best:best=d;found=t
	return found

func ground(x:float,z:float)->Vector3:return Vector3(x,land.floor_at(x,z),z)
# Ducks ride on the water, everything else stands on the ground.
func level(kind:int,x:float,z:float)->float:
	var y:float=land.floor_at(x,z)
	if kind==DUCK:
		for p in land.pools:
			if Vector2(x-p.x,z-p.y).length_squared()<p.z*p.z:y=maxf(y,p.w)
	return y

func blocked(pt:Vector2,r:float)->bool:
	if land.beyond(pt.x,pt.y)>-4. or land.water_distance(pt.x,pt.y)<.5 or land.near_hut(pt,4.9) or land.in_stone(pt):return true
	for x in range(floori((pt.x-2.6)/8.),floori((pt.x+2.6)/8.)+1):
		for z in range(floori((pt.y-2.6)/8.),floori((pt.y+2.6)/8.)+1):
			for item in land.cells.get(Vector2i(x,z),[]):
				if pt.distance_squared_to(Vector2(item.x,item.z))<pow(item.y*.72+r,2):return true
	return false

func open(x:float,z:float)->bool:
	var ix:=int((x+half)*2.)
	var iz:=int((z+half)*2.)
	if ix<0 or iz<0 or ix>=side or iz>=side:return false
	var k:=iz*side+ix
	if free[k]==0:free[k]=2 if blocked(Vector2((ix+.5)*.5-half,(iz+.5)*.5-half),.3) else 1
	return free[k]==1

# How well a place suits an animal, about zero to one.
func liking(kind:int,pt:Vector2)->float:
	var trees:=clampf(land.woods(pt),0.,1.)
	match kind:
		DEER,FOX:return 1.-absf(trees-.5)
		BOAR,BADGER,SQUIRREL:return trees
		CROW,RABBIT:return 1.-trees
		PHEASANT:return 1.-absf(trees-.35)
	return .5

func random_spot(kind:int,around:=Vector2.ZERO,reach:=0.,tries:=5)->Vector2:
	var best:=-INF
	var pick:=NOWHERE
	for i in tries*6:
		var pt:=around+Vector2.from_angle(rng.randf()*TAU)*sqrt(rng.randf_range(.02,1.))*reach if reach>0. else Vector2.from_angle(rng.randf()*TAU)*sqrt(rng.randf_range(.01,.94))*half
		if !open(pt.x,pt.y) or land.beyond(pt.x,pt.y)>-6.:continue
		var score:=liking(kind,pt)+rng.randf()*.5
		if score>best:best=score;pick=pt
		tries-=1
		if tries<=0:break
	return pick

func random_pool()->int:
	# Larger pools draw more ducks.
	var sum:=0.
	for p in land.pools:sum+=p.z*p.z
	var pick:=rng.randf()*sum
	for i in land.pools.size():
		pick-=land.pools[i].z*land.pools[i].z
		if pick<=0.:return i
	return 0
func pool_at(pt:Vector2)->int:
	for i in land.pools.size():
		if pt.distance_to(Vector2(land.pools[i].x,land.pools[i].y))<land.pools[i].z:return i
	return -1
func on_water(i:int)->Vector2:
	var p:Vector4=land.pools[i]
	var pt:=Vector2(p.x,p.y)
	for k in 12:
		pt=Vector2(p.x,p.y)+Vector2.from_angle(rng.randf()*TAU)*sqrt(rng.randf())*(p.z-1.4)
		if land.beyond(pt.x,pt.y)<-2.7:break
	return pt

# Put an animal down where its kind likes to be.
func settle(b:Beast)->void:
	var spot:=NOWHERE
	if b.kind==DUCK:spot=on_water(pool_at(Vector2(b.leader.pos.x,b.leader.pos.z)) if b.leader else random_pool())
	elif b.leader:
		for i in 40:
			spot=Vector2(b.leader.pos.x,b.leader.pos.z)+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(1.5,4.+i*.2)
			if open(spot.x,spot.y):break
	else:
		# Spread the groups of one kind over the field.
		var gap:=-1.
		for i in 6:
			var pt:=random_spot(b.kind,Vector2.ZERO,0.,2)
			if pt==NOWHERE:continue
			var d:=60.
			for o in beasts:
				if o!=b and o.kind==b.kind:d=minf(d,pt.distance_to(Vector2(o.pos.x,o.pos.z)))
			if d>gap:gap=d;spot=pt
	if spot==NOWHERE or !open(spot.x,spot.y) and b.kind!=DUCK:
		for i in 400:
			spot=Vector2.from_angle(i*2.4)*(3.+i*.2)
			if open(spot.x,spot.y):break
	b.home=b.leader.home if b.leader else spot
	b.pos=Vector3(spot.x,level(b.kind,spot.x,spot.y),spot.y)
	b.yaw=rng.randf()*TAU;b.heading=b.yaw
	b.lift=0.;b.pace=0.;b.fresh=true
	enter(b,SWIM if b.kind==DUCK else AWAY if b.kind==OWL else GRAZE)
	b.goal=spot
	b.timer=rng.randf_range(1.,7.)

# Zero to one: how much a hunter gives away by moving and standing tall.
static func loudness(p)->float:
	if !p.alive() or p.life<=0:return 0.
	var speed:=Vector2(p.velocity.x,p.velocity.z).length()
	var low:=clampf(p.posture,0.,2.)
	if speed<.35:return lerpf(.22,.12,low) if low<1. else lerpf(.12,.05,low-1.)
	if p.sliding>0. or speed>5.3:return 1.
	if low>1.4:return lerpf(.08,.15,clampf(speed/1.2,0.,1.))
	return lerpf(.17,.34,clampf(speed/2.4,0.,1.)) if low>.6 else lerpf(.28,.58,clampf(speed/4.7,0.,1.))

# Plants beside a low, slow hunter hide most of what is left to see.
func hidden(p)->bool:
	if p.posture<.6 or Vector2(p.velocity.x,p.velocity.z).length()>1.5:return false
	var at:=Vector2(p.position.x,p.position.z)
	for x in range(floori((at.x-2.)/8.),floori((at.x+2.)/8.)+1):
		for z in range(floori((at.y-2.)/8.),floori((at.y+2.)/8.)+1):
			for item in land.cells.get(Vector2i(x,z),[]):
				if at.distance_to(Vector2(item.x,item.z))<item.y+1.:return true
	return false

func listen()->void:
	ears.clear();loud.clear();who.clear()
	for id in people:
		var p=people[id]
		var much:=loudness(p)
		if much<=0.:continue
		if !shelter.has(id) or ticks>=shelter[id][0]:shelter[id]=[ticks+12,hidden(p)]
		ears.append(p.position);loud.append(much*(.6 if shelter[id][1] else 1.));who.append(p)

# Closest hunter this animal has noticed, or null.
func threat(at:Vector3,hearing:float):
	var i:=noticed(at,hearing)
	return who[i] if i>=0 else null
var gap_to:=INF
func noticed(at:Vector3,hearing:float)->int:
	var found:=-1
	var best:=1.
	gap_to=INF
	for i in ears.size():
		var d:=ears[i].distance_to(at)
		if d<gap_to:gap_to=d
		if d<best*hearing*loud[i]:best=d/(hearing*loud[i]);found=i
	return found

static func calm(state:int)->bool:return state!=ALERT and state!=RUN and state!=FLY

func call_out(key:String,at:Vector3,volume:float)->void:
	# Far calls would only take a voice away from a near one.
	if ear!=Vector3.INF and ear.distance_to(at)>(62. if key.begins_with("song") else 140.):return
	cry.emit(key,at,volume)

func enter(b:Beast,next:int)->void:
	var old:=b.state
	b.state=next
	if old==next:return
	b.clock=0.
	if b.fresh:return
	if b.kind==DEER and next in [ALERT,RUN] and calm(old) and clock>barks.get(b.herd,0.):
		barks[b.herd]=clock+3.5
		call_out("bark"+str(b.id%2),b.pos+Vector3.UP,0.)
	if next==FLY and b.upset:
		if b.kind==PHEASANT:call_out("pheasant"+str(b.id%2),b.pos+Vector3.UP*.5,2.)
		elif b.kind==CROW:call_out("crow0",b.pos+Vector3.UP,3.)
		elif b.kind==DUCK and !b.leader:call_out("wings"+str(b.id%2),b.pos+Vector3.UP,2.)
		if b.kind==DUCK:call_out("duck"+str(b.id%2),b.pos+Vector3.UP,1.)

# Somewhere clear to run to, away from what frightened it.
func escape(b:Beast,from:Vector3,span:float)->Vector2:
	var here:=Vector2(b.pos.x,b.pos.z)
	var away:=here-Vector2(from.x,from.z)
	away=Vector2.from_angle(rng.randf()*TAU) if away.length_squared()<.01 else away.normalized()
	var best:=-INF
	var pick:=here+away*span
	for i in 9:
		var pt:=here+away.rotated([0.,.35,-.35,.75,-.75,1.2,-1.2,1.8,-1.8][i]+rng.randf_range(-.2,.2))*span*rng.randf_range(.8,1.1)
		var score:=-float(i)*.6+rng.randf()*2.
		if land.beyond(pt.x,pt.y)>-7.:score-=20.
		if !open(pt.x,pt.y):score-=4.
		if score>best:best=score;pick=pt
	return land.inward(pick) if land.beyond(pick.x,pick.y)>-5. else pick

func flee(b:Beast,from:Vector3,hop:=0)->void:
	if b.state==AWAY or b.state==CLIMB:return
	if b.state==RUN or b.state==FLY and b.upset:
		# Already going. Bend the way out if the danger is ahead.
		if Vector2(b.goal.x-b.pos.x,b.goal.y-b.pos.z).dot(Vector2(b.pos.x-from.x,b.pos.z-from.z))<0. and b.state==RUN:b.goal=escape(b,from,44.)
		return
	b.upset=true;b.nerve=1.;b.trip=NOWHERE
	b.roving=true;b.last=clock;b.mind=0.
	if WINGS.has(b.kind):take_off(b,flight_goal(b,from))
	else:
		b.goal=escape(b,from,[44.,18.,0.,50.,40.,22.,14.][b.kind])
		if b.kind==SQUIRREL:
			var t:=nearest_trunk(Vector2(b.pos.x,b.pos.z),16.)
			if t!=Vector3.INF:b.goal=Vector2(t.x,t.z)
		enter(b,RUN);b.timer=rng.randf_range(4.5,7.) if b.kind in [DEER,FOX,BOAR] else rng.randf_range(2.6,4.4)
	if hop<2:spread(b.pos,from,hop,b)

func flight_goal(b:Beast,from:Vector3)->Vector2:
	if b.kind==DUCK:
		# The troop lands together, on other water if there is any far enough off.
		if b.leader and (b.leader.state==FLY or !b.upset):return on_water(maxi(0,pool_at(b.leader.goal)))
		var pick:=random_pool()
		for i in 5:
			if Vector2(land.pools[pick].x,land.pools[pick].y).distance_to(Vector2(from.x,from.z))>40.:break
			pick=random_pool()
		return on_water(pick)
	if b.leader and b.leader.state==FLY:
		for i in 8:
			var pt:=b.leader.goal+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(1.5,5.)
			if open(pt.x,pt.y) and !land.near_hut(pt,7.):return pt
	for i in 8:
		var pt:=escape(b,from,WINGS[b.kind][2]*rng.randf_range(.8,1.2))
		if open(pt.x,pt.y) and !land.near_hut(pt,7.):return pt
	return b.home

func take_off(b:Beast,goal:Vector2)->void:
	b.goal=goal;b.timer=60.;b.roving=true
	b.heading=atan2(goal.x-b.pos.x,goal.y-b.pos.z)
	enter(b,FLY)

# Lift the head and stare at what made the noise.
func wonder(b:Beast,at:Vector3)->void:
	if !calm(b.state) or b.state in [AWAY,CLIMB,SWIM]:return
	b.upset=true;b.nerve=maxf(b.nerve,.6)
	b.heading=atan2(at.x-b.pos.x,at.z-b.pos.z)
	b.roving=true;b.last=clock
	enter(b,ALERT);b.timer=rng.randf_range(1.6,3.8)

# Fear passes from one animal to the next, weaker at each step.
func spread(at:Vector3,from:Vector3,hop:int,who_fled=null)->void:
	for o in beasts:
		if o==who_fled or !calm(o.state) or o.state==AWAY:continue
		var d:=o.pos.distance_to(at)
		if d>28.:continue
		if who_fled and o.herd==who_fled.herd:later(o,from,2,hop+1,.08+d*.02)
		elif hop==0 and d<9. and !(who_fled and who_fled.kind in [RABBIT,SQUIRREL] and o.kind!=RABBIT):later(o,from,2,hop+1,.15+d*.04)
		elif hop<2 and d<20.:later(o,at,1,hop+1,.2+d*.04)
	if hop==0:
		for f in flocks:
			if f.t>=1. and f.rest<=0. and perches[f.at].distance_to(at)<11.:later(f,from,2,1,.25+rng.randf()*.4)
func later(o,from:Vector3,how:int,hop:int,wait:float)->void:pending.append([clock+wait,o,from,how,hop])
func pass_on()->void:
	if pending.is_empty():return
	var due:=pending.filter(func(e):return e[0]<=clock)
	if due.is_empty():return
	pending=pending.filter(func(e):return e[0]>clock)
	for e in due:
		if e[1] is Flock:
			if e[1].t>=1.:flush(e[1],e[2],e[4])
		elif e[3]==2:flee(e[1],e[2],e[4])
		else:wonder(e[1],e[2])

# A shot or a hit close by. Sends animals running and puts the birds up. Those
# at the edge of it only look toward the sound.
func noise(at:Vector3,reach:float)->void:
	if !lead:return
	for b in beasts:
		var d:=b.pos.distance_to(at)
		if d>=reach:continue
		var how:=2 if d<reach*(1. if b.kind==DEER else .62) else 1
		later(b,at,how,2,d/340.+rng.randf()*.12)
	for f in flocks:
		if f.t>=1. and perches[f.at].distance_to(at)<reach*.62:flush(f,at,2)

# Something small, such as a thrown stone. Animals close to it bolt and the
# rest within reach turn to look, which is just what a watching sniper sees.
func startle(at:Vector3,reach:float=14.)->void:
	if !lead:return
	for b in beasts:
		var d:=b.pos.distance_to(at)
		if d<reach:later(b,at,2 if d<reach*.45 else 1,1,.05+d*.02)
	for f in flocks:
		if f.t>=1. and perches[f.at].distance_to(at)<reach*.6:flush(f,at,1)

# Crows gather over a place and circle, or leave it. The rules decide when. This
# runs on every machine, so call it there for the same event. Give a key, such as
# the player's id, to move one ring along with its player.
func crows(at:Vector3,on:bool,key:int=0)->void:
	var ring:Ring
	for r in rings:
		if r.on and (r.key==key if key else r.at.distance_to(at)<45.):ring=r
	if !on:
		if ring:ring.on=false
		return
	if !ring:
		ring=Ring.new();ring.key=key;ring.mid=ground(at.x,at.z);rings.append(ring)
	ring.at=ground(at.x,at.z)

func flush(f:Flock,from:Vector3,hop:int=0)->void:
	var best:=-INF
	var pick:=f.at
	for i in 16:
		var j:=rng.randi()%perches.size()
		var span:=perches[j].distance_to(perches[f.at])
		if span<28. or taken(j):continue
		var score:=-absf(span-58.)+.5*minf(70.,perches[j].distance_to(from))+rng.randf()*18.
		if score>best:best=score;pick=j
	if pick==f.at:return
	f.again=3
	launch(f,pick,0.)
	if hop==0:spread(perches[f.at],from,1)
func taken(j:int)->bool:
	for o in flocks:
		if o.to==j:return true
	return false

func launch(f:Flock,to:int,t:float)->void:
	f.to=to;f.t=t
	f.dur=.8+perches[f.at].distance_to(perches[to])/10.5
	if t>.25:return
	var at:=perches[f.at]+Vector3.UP*1.2
	call_out("wings"+str(f.id%2),at,-3.)
	call_out("alarm"+str(f.id%3),at+Vector3.UP,3.)

# How awake each kind is at this hour. Some keep to the night, some to the day,
# and deer and rabbits are busiest around dawn and dusk.
func awake(kind:int)->float:
	var day:=smoothstep(4.9,6.4,hour)*(1.-smoothstep(18.4,20.2,hour))
	match kind:
		FOX,BOAR:return lerpf(1.,.45,day)
		BADGER,OWL:return lerpf(1.,.12,day)
		PHEASANT,SQUIRREL,CROW,DUCK:return lerpf(.12,1.,day)
	return .55+.45*maxf(exp(-pow((hour-6.5)/2.4,2)),exp(-pow((hour-19.)/2.4,2)))+.1*(1.-day)

func decide(b:Beast)->void:
	match b.state:
		ALERT:
			b.upset=false
			enter(b,IDLE);b.timer=rng.randf_range(1.5,4.)
		RUN:
			var t:=nearest_trunk(Vector2(b.pos.x,b.pos.z),1.9) if b.kind==SQUIRREL else Vector3.INF
			if t!=Vector3.INF:climb(b,t);return
			enter(b,ALERT);b.timer=rng.randf_range(1.8,4.2)
		FLY:
			if b.kind==DUCK:b.upset=false;enter(b,SWIM);b.goal=Vector2(b.pos.x,b.pos.z);b.timer=rng.randf_range(2.,6.)
			else:enter(b,ALERT if b.upset else IDLE);b.timer=rng.randf_range(1.4,3.6)
		CLIMB:
			b.upset=false
			# Step off the trunk on the side it came down.
			enter(b,IDLE);b.timer=rng.randf_range(.6,2.)
		REST,DRINK:enter(b,IDLE);b.timer=rng.randf_range(1.5,4.)
		_:habit(b)

func climb(b:Beast,t:Vector3)->void:
	b.goal=Vector2(t.x,t.z)
	var side_of:=Vector2(b.pos.x-t.x,b.pos.z-t.z).normalized()
	# Keep the trunk between itself and a hunter.
	var danger=threat(b.pos,HEARING[SQUIRREL]*1.6)
	if danger:side_of=Vector2(t.x-danger.position.x,t.z-danger.position.z).normalized()
	b.trip=b.goal+side_of*(t.y+.012)
	enter(b,CLIMB);b.timer=rng.randf_range(7.,22.);b.roving=true;b.last=clock

func habit(b:Beast)->void:
	var here:=Vector2(b.pos.x,b.pos.z)
	var lively:=rng.randf()<awake(b.kind)
	if b.kind==DUCK:
		if b.state==SWIM and b.pace<.05 and rng.randf()<(.45 if lively else .9):b.timer=rng.randf_range(3.,12.);return
		if !b.leader and lively and rng.randf()<.02:
			var pool:=random_pool()
			if pool!=pool_at(here):
				take_off(b,on_water(pool))
				for o in beasts:
					if o.leader==b and o.state==SWIM:take_off(o,on_water(pool))
				return
		var mine:=maxi(0,pool_at(here))
		if b.leader and b.leader.state==SWIM and pool_at(b.leader.goal)!=mine:take_off(b,flight_goal(b,b.pos));return
		b.goal=on_water(mine)
		if b.leader and b.leader.state==SWIM:b.goal=b.goal.lerp(b.leader.goal,.4)
		b.roving=true;b.last=clock
		b.timer=here.distance_to(b.goal)/WALKING[DUCK]+rng.randf_range(1.,4.)
		return
	if b.kind==OWL:
		if awake(OWL)<.5:
			# It only slips away where nobody is near enough to see it go.
			if !b.near:enter(b,AWAY)
			b.timer=rng.randf_range(5.,12.);return
		if b.state==IDLE and rng.randf()<.4:b.timer=rng.randf_range(3.,9.);return
		var pt:=random_spot(CROW,here,65.)
		if pt!=NOWHERE:b.upset=false;take_off(b,pt)
		else:b.timer=4.
		return
	if b.leader:
		var boss:=b.leader
		var gap:=here.distance_to(Vector2(boss.pos.x,boss.pos.z))
		if gap>[8.,9.,9.,0.,6.,0.,0.,0.,8.][b.kind] or boss.state==WALK and rng.randf()<.7:
			if b.kind==CROW and gap>40.:take_off(b,flight_goal(b,b.pos));return
			var by:=(boss.goal if boss.state==WALK else Vector2(boss.pos.x,boss.pos.z))+Vector2.from_angle(b.id*2.4)*rng.randf_range(2.,5.5)
			stroll(b,by);return
		if boss.state==REST and rng.randf()<.75:enter(b,REST);b.timer=rng.randf_range(12.,45.);return
		if boss.state==DRINK and rng.randf()<.7 and !banks.is_empty():
			var bank:=near_bank(here)
			if here.distance_to(bank)<9.:
				if here.distance_to(bank)<1.2:drink(b);return
				b.trip=bank;b.errand=DRINK;stroll(b,bank);return
	elif b.trip!=NOWHERE and here.distance_to(b.trip)<3.:
		var why:=b.errand
		b.trip=NOWHERE
		if why==DRINK:drink(b);return
		if why==REST:enter(b,REST);b.timer=rng.randf_range(25.,70.);return
	if b.errand==DRINK and b.trip!=NOWHERE and b.leader and here.distance_to(b.trip)<1.6:b.trip=NOWHERE;drink(b);return
	if b.leader:b.trip=NOWHERE
	if !lively and b.state!=REST and rng.randf()<.6:enter(b,REST);b.timer=rng.randf_range(12.,50.);return
	if b.kind==SQUIRREL and rng.randf()<.22:
		var t:=nearest_trunk(here,9.)
		if t!=Vector3.INF:
			if here.distance_to(Vector2(t.x,t.z))<1.5:climb(b,t)
			else:stroll(b,Vector2(t.x,t.z))
			return
	# Feed, look about, move on a little.
	var dice:=rng.randf()
	if b.state!=GRAZE and dice<.62:enter(b,GRAZE);b.timer=rng.randf_range(4.,12.);return
	if dice>.86:enter(b,IDLE);b.timer=rng.randf_range(1.5,5.);return
	if b.leader or b.kind==SQUIRREL:
		stroll(b,here+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(1.5,6.));return
	if b.trip==NOWHERE:plan_trip(b,here)
	if b.trip==NOWHERE:enter(b,GRAZE);b.timer=5.;return
	if b.kind==CROW and here.distance_to(b.trip)>35.:
		b.upset=false;take_off(b,b.trip)
		for o in beasts:
			if o.leader==b and calm(o.state):o.upset=false;take_off(o,flight_goal(o,o.pos))
		return
	var span:float=[30.,6.,10.,45.,24.,20.,8.,0.,6.][b.kind]*rng.randf_range(.5,1.4)
	var way:Vector2=b.trip-here
	stroll(b,here+way.limit_length(span).rotated(rng.randfn(0.,.3) if way.length()>span else 0.))

# Choose where to spend the next few minutes.
func plan_trip(b:Beast,here:Vector2)->void:
	b.errand=GRAZE
	var dice:=rng.randf()
	if b.kind in [DEER,FOX,BOAR,BADGER] and dice<.3 and !banks.is_empty():
		b.trip=near_bank(here);b.errand=DRINK;return
	if b.kind in [DEER,BOAR,FOX,BADGER] and rng.randf()>awake(b.kind):
		b.trip=random_spot(BOAR,here,60.);b.errand=REST;return
	match b.kind:
		RABBIT:b.trip=random_spot(RABBIT,b.home,22.,2)
		PHEASANT:b.trip=random_spot(PHEASANT,b.home,45.,3)
		CROW:b.trip=random_spot(CROW,here,20.,2) if dice<.8 else random_spot(CROW,here,110.,4)
		_:b.trip=random_spot(b.kind,here,[95.,0.,0.,150.,80.,70.][b.kind],4)

func near_bank(here:Vector2)->Vector2:
	var best:=INF
	var pick:=banks[0]
	for pt in banks:
		var d:=here.distance_squared_to(pt)
		if d<best:best=d;pick=pt
	return pick

func drink(b:Beast)->void:
	var at:=Vector2(b.pos.x,b.pos.z)
	var slope:=Vector2(land.water_distance(at.x-.3,at.y)-land.water_distance(at.x+.3,at.y),land.water_distance(at.x,at.y-.3)-land.water_distance(at.x,at.y+.3))
	if slope!=Vector2.ZERO:b.heading=atan2(slope.x,slope.y)
	b.roving=true;b.last=clock
	enter(b,DRINK);b.timer=rng.randf_range(6.,13.)

func stroll(b:Beast,to:Vector2)->void:
	if land.beyond(to.x,to.y)>-4.5:to=land.inward(to)
	b.goal=to;b.roving=true;b.last=clock;b.mind=0.
	enter(b,WALK)
	b.timer=Vector2(b.pos.x,b.pos.z).distance_to(to)/WALKING[b.kind]+3.

const TURNS=[0.,.45,-.45,.9,-.9,1.5,-1.5,2.3,-2.3,3.1]
func steer(b:Beast)->void:
	var x:=b.pos.x
	var z:=b.pos.z
	var want:=Vector2(b.goal.x-x,b.goal.y-z)
	if !open(x,z):
		# Set down inside a bush: walk out by the shortest way.
		for i in 24:
			var out:=Vector2.from_angle(i*.7854+b.id)*(.6+.35*(i/8))
			if open(x+out.x,z+out.y):b.heading=atan2(out.x,out.y);return
	var look:=minf(3.4 if b.state==RUN else 1.6,maxf(.8,want.length()))
	if b.kind==RABBIT and b.state==RUN:want=want.rotated(sin(b.clock*5.+b.id)*.75)
	want=want.normalized()
	for off in TURNS:
		var dir:=want.rotated(off)
		if !open(x+dir.x*.5,z+dir.y*.5) or !open(x+dir.x*look*.5,z+dir.y*look*.5) or !open(x+dir.x*look,z+dir.y*look):continue
		if land.floor_at(x+dir.x*look,z+dir.y*look)-b.pos.y>look*.95:continue
		b.heading=atan2(dir.x,dir.y)
		if absf(off)>1.4:b.goal=Vector2(x,z)+dir*(14. if b.state==RUN else 7.)
		return
	b.timer=0.

# Birds fly round cabins and towers, not through them.
func bear(b:Beast)->void:
	var here:=Vector2(b.pos.x,b.pos.z)
	var want:=b.goal-here
	var far:=want.length()
	for off in [0.,.5,-.5,1.,-1.,1.6,-1.6]:
		var dir:=want.normalized().rotated(off)
		if off==0. and far<4. or !land.near_hut(here+dir*4.5,6.6) and !land.near_hut(here+dir*minf(far,10.),6.6) and land.beyond(here.x+dir.x*8.,here.y+dir.y*8.)<-1.5:
			b.heading=atan2(dir.x,dir.y);return
	b.heading=atan2(want.x,want.y)

func think(b:Beast)->void:
	b.nerve=maxf(0.,b.nerve-.006)
	var hearing:float=HEARING[b.kind]*(1.+.3*b.nerve)*(.7 if b.state==REST else 1.)
	var i:=noticed(b.pos,hearing)
	b.near=gap_to<NEARBY
	b.mind=clock+(.13+rng.randf()*.05 if b.near else .36+rng.randf()*.1)
	if i>=0 and b.state!=CLIMB and b.state!=AWAY and b.lift<.3:
		var from:=ears[i]
		var close:=gap_to<hearing*.45*loud[i]+1.
		# At the edge of its hearing an animal freezes and stares first.
		if calm(b.state) and !close and b.state!=SWIM:
			wonder(b,from);b.timer=rng.randf_range(.8,1.7)
		# One that keeps low can still freeze, wait, and be forgotten.
		elif b.state==ALERT and !close and b.clock<(6. if loud[i]<.24 else 1.1):b.timer=maxf(b.timer,.6)
		else:flee(b,from)
	if b.kind==FOX and b.state==WALK:
		for o in beasts:
			if o.kind==RABBIT and calm(o.state) and o.pos.distance_squared_to(b.pos)<64.:flee(o,b.pos,2)
	if b.leader and b.state in [GRAZE,IDLE,REST,SWIM]:keep_apart(b)
	match b.state:
		WALK,RUN:
			var gap:=Vector2(b.pos.x,b.pos.z).distance_to(b.goal)
			if gap<(1.3 if b.kind==SQUIRREL else .9):b.timer=0.
			else:steer(b)
		SWIM:
			if Vector2(b.pos.x,b.pos.z).distance_to(b.goal)>.4:b.heading=atan2(b.goal.x-b.pos.x,b.goal.y-b.pos.z)
		FLY:bear(b)

# Nobody grazes or floats inside a neighbour.
func keep_apart(b:Beast)->void:
	var room:float=[1.2,.4,.5,.6,1.2,.6,.3,.65,.5,.5][b.kind]
	for o in troops[b.herd]:
		if o.id>=b.id:break
		var way:=Vector2(b.pos.x-o.pos.x,b.pos.z-o.pos.z)
		if way.length_squared()>room*room:continue
		way=Vector2.from_angle(b.id*2.4) if way.length_squared()<.0001 else way.normalized()
		var to:=Vector2(b.pos.x,b.pos.z)+way*room*1.6
		if b.state==SWIM:
			var pool:=pool_at(Vector2(b.pos.x,b.pos.z))
			if pool<0 or to.distance_to(Vector2(land.pools[pool].x,land.pools[pool].y))>land.pools[pool].z-1.2 or land.beyond(to.x,to.y)>-2.5:to=on_water(maxi(0,pool))
			b.goal=to;b.timer=maxf(b.timer,3.)
		else:stroll(b,to+way*.9)
		return

func live(b:Beast)->void:
	var dt:=clock-b.last
	b.last=clock;b.clock+=dt;b.timer-=dt;b.fresh=false
	if clock>=b.mind:think(b)
	var state:=b.state
	if b.timer<=0. and state!=FLY and (state!=CLIMB or b.lift<.06):decide(b);state=b.state
	if state==CLIMB:shin(b,dt);b.wake=ticks;return
	var kind:=b.kind
	var speed:=0.
	if state==WALK:speed=WALKING[kind]
	elif state==RUN:speed=FLEEING[kind]
	elif state==FLY:
		var gap:=Vector2(b.goal.x-b.pos.x,b.goal.y-b.pos.z).length()
		speed=minf(WINGS[kind][0],1.6+gap*1.1)
		var high:float=minf(WINGS[kind][1],maxf(0.,gap-.5)*.42)
		b.lift=move_toward(b.lift,high,dt*(5.5 if high>b.lift else 4.6 if gap>2. else 3.))
		if gap<.7 and b.lift<.12:decide(b);state=b.state
	elif state==SWIM:speed=WALKING[kind]*float(Vector2(b.goal.x-b.pos.x,b.goal.y-b.pos.z).length_squared()>.2)
	if state!=FLY and b.lift>0.:b.lift=move_toward(b.lift,0.,dt*6.)
	b.pace=move_toward(b.pace,speed,dt*(14. if speed>2. else 5.))
	var turn:=angle_difference(b.yaw,b.heading)
	if state in [WALK,ALERT,RUN,FLY,SWIM,DRINK]:
		b.yaw=rotate_toward(b.yaw,b.heading,dt*(5.5 if state==RUN or state==FLY else 1.2 if state==SWIM else 2.8))
		turn=angle_difference(b.yaw,b.heading)
	else:turn=0.
	if b.pace>.01:
		var step:=b.pace*maxf(.15,cos(turn))*dt
		var x:=b.pos.x+sin(b.yaw)*step
		var z:=b.pos.z+cos(b.yaw)*step
		if state!=FLY and state!=SWIM and b.lift<.5 and !open(x,z) and open(b.pos.x,b.pos.z):
			# Slide along the edge of what is in the way, or turn on the spot.
			b.mind=minf(b.mind,clock+.05)
			b.yaw=rotate_toward(b.yaw,b.heading,dt*4.)
			if open(x,b.pos.z):b.pos=Vector3(x,level(kind,x,b.pos.z),b.pos.z)
			elif open(b.pos.x,z):b.pos=Vector3(b.pos.x,level(kind,b.pos.x,z),z)
			else:
				b.pace*=.5
				if absf(turn)<.1:b.goal=Vector2(b.pos.x,b.pos.z)+Vector2.from_angle(rng.randf()*TAU)*9.
		elif land.beyond(x,z)<-2.:b.pos=Vector3(x,level(kind,x,z),z)
		elif state!=FLY:b.timer=0.
	b.roving=b.pace>.01 or state==FLY or b.lift>0. or absf(turn)>.03
	# Standing animals wait for their next thought. Far ones step less often.
	b.wake=ticks+(1 if b.near or state==FLY else 3) if b.roving else ticks+maxi(1,int((b.mind-clock)*60.))

# Squirrels go up the trunk, wait, and come down again.
func shin(b:Beast,dt:float)->void:
	var at:=Vector2(b.pos.x,b.pos.z).lerp(b.trip,1.-exp(-dt*14.))
	b.pos=ground(at.x,at.y);b.pace=0.
	b.heading=atan2(b.goal.x-at.x,b.goal.y-at.y)
	b.yaw=rotate_toward(b.yaw,b.heading,dt*12.)
	if at.distance_to(b.trip)>.12:return
	b.lift=move_toward(b.lift,2.1+fmod(b.id*.37,.7) if b.timer>0. else 0.,dt*1.7)
	if b.timer<=0. and threat(b.pos,HEARING[SQUIRREL]):b.timer=5.
	b.roving=true

func _physics_process(dt:float)->void:
	if !land or !land.built:return
	clock+=dt;ticks+=1
	if ticks%120==1 and sky.is_valid():hour=sky.call()
	if lead:
		listen();pass_on()
		for b in beasts:
			if ticks>=b.wake or b.roving and b.near:live(b)
	else:
		for b in beasts:follow(b,dt)
	for f in flocks:
		if f.t<1.:
			f.t=minf(1.,f.t+dt/f.dur)
			if f.t>=1.:f.at=f.to;f.rest=5.
			continue
		f.rest-=dt;f.song-=dt
		if f.song<=0.:
			f.song=rng.randf_range(12.,40.)
			call_out("song"+str(rng.randi()%4),perches[f.at]+Vector3.UP,-15.)
		if lead and f.rest<=0. and ticks%8==f.id%8:
			var danger=threat(perches[f.at],FLOCK_HEARING)
			if danger:flush(f,danger.position)
	for i in range(rings.size()-1,-1,-1):
		var r:=rings[i]
		r.age+=dt;r.mid=r.mid.lerp(r.at,1.-exp(-dt*.8))
		if !r.on:
			r.gone+=dt
			if r.gone>9.:rings.remove_at(i)
			continue
		r.caw-=dt
		if r.caw<=0.:
			r.caw=rng.randf_range(1.6,4.2)
			call_out("crow0",r.mid+Vector3.UP*18.,4.)

# Guests glide each animal along what the host last said about it.
func follow(b:Beast,dt:float)->void:
	b.clock+=dt
	if !b.roving:return
	b.age+=dt
	var target:=b.seen+b.drift*minf(b.age,1.8)
	var blend:=1.-exp(-dt*9.)
	b.pos=(b.pos+b.drift*dt*float(b.age<1.8)).lerp(Vector3(target.x,b.pos.y,target.z),blend)
	b.pos.y=level(b.kind,b.pos.x,b.pos.z)
	b.yaw=lerp_angle(b.yaw,b.heading,1.-exp(-dt*11.))
	b.lift=lerpf(b.lift,b.high,1.-exp(-dt*5.))
	b.roving=b.drift!=Vector3.ZERO or b.age<1.5 or absf(b.lift-b.high)>.01

# What to send. An animal is only mentioned when guests could not have guessed
# where it is now, and every few seconds in case a packet was lost.
# Part: number of animals, then for each its id, x and z in centimetres, facing,
# state with the scared bit, speed, and height if it can be off the ground.
# The rest of the part is flocks: id, from, to, progress.
func share()->void:delta=report(false)
func snapshot()->Array[PackedByteArray]:return report(true)
# Newcomers get everything first, a few times over in case some of it is lost.
func parcels(id:int)->Array[PackedByteArray]:
	var n:int=greeted.get(id,0)
	greeted[id]=n+1
	return snapshot() if n<3 else delta

static func lofty(state:int)->bool:return state==FLY or state==CLIMB

func report(all:bool)->Array[PackedByteArray]:
	var parts:Array[PackedByteArray]=[]
	var data:=PackedByteArray([0])
	for b in beasts:
		var at:=Vector2(b.pos.x,b.pos.z)
		if !all:
			var since:=clock-b.told_at
			var due:=b.again>0 or b.state!=b.told_state or since>(1.4 if b.told_going!=Vector2.ZERO or b.pace>.05 else 4.+fmod(b.id*.31,2.))
			if !due:
				due=(b.told+b.told_going*since).distance_to(at)>(.55 if b.pace>3. else .3)
				if !due:due=absf(angle_difference(b.told_yaw,b.yaw))>.3 or lofty(b.state) and absf(b.lift-b.told_lift)>.8 or b.lift<.05 and b.told_lift>.1
			if !due:continue
			b.again=2 if b.state!=b.told_state else maxi(0,b.again-1)
			var speed:=0. if b.pace<.05 else b.pace*maxf(.15,cos(angle_difference(b.yaw,b.heading)))
			b.told=at;b.told_going=Vector2(sin(b.yaw),cos(b.yaw))*speed
			b.told_yaw=b.yaw;b.told_lift=b.lift if lofty(b.state) else 0.;b.told_state=b.state;b.told_at=clock
		if data.size()>PACKET-9:parts.append(data);data=PackedByteArray([0])
		var k:=data.size()
		data.resize(k+(9 if lofty(b.state) else 8));data[0]+=1
		data[k]=b.id
		data.encode_s16(k+1,roundi(at.x*100.));data.encode_s16(k+3,roundi(at.y*100.))
		data[k+5]=roundi(fposmod(b.yaw,TAU)/TAU*256.)&255
		data[k+6]=b.state|(128 if b.upset else 0)
		data[k+7]=0 if b.pace<.05 else clampi(roundi(b.pace*maxf(.15,cos(angle_difference(b.yaw,b.heading)))*20.),0,255)
		if lofty(b.state):data[k+8]=clampi(roundi(b.lift*16.),0,255)
	for f in flocks:
		if !all:
			if f.again<=0 and clock-f.told_at<5.+f.id%3:continue
			f.again-=1;f.told_at=clock
		if data.size()>PACKET-4:parts.append(data);data=PackedByteArray([0])
		data.append_array(PackedByteArray([f.id,f.at,f.to,roundi(f.t*255.)]))
	if data.size()>1:parts.append(data)
	return parts

func receive(data:PackedByteArray)->void:
	if lead or data.is_empty():return
	var k:=1
	for i in data[0]:
		if k+8>data.size() or data[k]>=beasts.size():return
		var b:=beasts[data[k]]
		var x:=data.decode_s16(k+1)*.01
		var z:=data.decode_s16(k+3)*.01
		var state:=mini(data[k+6]&127,AWAY)
		var facing:=data[k+5]/256.*TAU
		var pace:=data[k+7]*.05
		var upset:=data[k+6]>127
		b.high=0.
		if lofty(state):
			if k+9>data.size():return
			b.high=data[k+8]/16.;k+=1
		k+=8
		var at:=Vector3(x,level(b.kind,x,z),z)
		var jump:=b.fresh or at.distance_squared_to(b.pos)>196.
		b.drift=Vector3(sin(facing),0,cos(facing))*pace
		b.pace=pace;b.seen=at;b.age=0.;b.heading=facing
		if jump:b.pos=at;b.yaw=facing;b.lift=b.high;b.fresh=true
		b.upset=upset
		enter(b,state);b.fresh=false;b.roving=true
	while k+4<=data.size():
		if data[k]>=flocks.size() or perches.is_empty():return
		var f:=flocks[data[k]]
		var at:=mini(data[k+1],perches.size()-1)
		var to:=mini(data[k+2],perches.size()-1)
		var t:=data[k+3]/255.
		if f.fresh or t>=1.:
			f.at=to if t>=1. else at;f.to=to;f.t=t
			if t<1.:launch(f,to,maxf(t,.3))
			f.fresh=false
		elif f.to!=to:f.at=at;launch(f,to,t)
		k+=4

# Called for each frame on machines with a screen.
func display(dt:float,wet:int)->void:
	if !draw:return
	var cam:=get_viewport().get_camera_3d()
	var eye:=Vector3.ZERO
	var ahead:=Vector3.ZERO
	var zoom:=1.
	var edge:=-1.
	if cam:
		eye=cam.global_position;ear=eye
		ahead=-cam.global_basis.z
		# A scope brings far animals close, so detail follows the lens.
		zoom=minf(1.,tan(deg_to_rad(cam.fov)*.5)/.767)
		edge=cos(minf(PI,deg_to_rad(cam.fov)*.72+.2))
	pools.begin()
	for b in beasts:
		var to:=b.pos-eye
		var d:=to.length()
		to.y+=b.lift
		b.view.tick(dt,b,eye,wet,d*zoom,d<7. or to.dot(ahead)>edge*d)
	for r in rings:
		if r.mid.distance_to(eye)<320.:pools.circle(r,clock,eye,zoom)
	pools.finish()
	birds.tick(dt,eye,ahead,edge)

# The two deer closest to the camera, for their contact shadows.
func shadows(eye:Vector3)->Array[Vector3]:
	var out:Array[Vector3]=[Vector3(0,-100,0),Vector3(0,-100,0)]
	var near:=[INF,INF]
	for b in beasts:
		if b.kind!=DEER:break
		var d:=b.pos.distance_squared_to(eye)
		if d<near[0]:near[1]=near[0];out[1]=out[0];near[0]=d;out[0]=b.pos
		elif d<near[1]:near[1]=d;out[1]=b.pos
	return out
