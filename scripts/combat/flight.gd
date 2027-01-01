class_name Ballistics
extends RefCounted
const Gear=preload("res://resources/kit.gd")
var rounds:Array[Dictionary]=[]
var next_id:int=0
# Set by the host. A guest sees others a little late, so a round is checked
# against where they were on the shooter's screen. It flies faster until it has
# caught up with the present, and from then on nobody is moved back.
var clock:float=0
var people:Dictionary={}
const CATCH_UP=4.
# At most this many seconds, so a very slow connection cannot hit what hid long ago.
const REWIND=.3
# How strongly the wind pushes each rifle's round sideways. The heavy one least.
const DRIFT=[1.0,1.15,.75]

# The steady pull on a round: its drop, and the wind at the moment of the shot.
# Everything that follows a bullet, on any machine, uses this and `at`.
static func pull(gun:int,r:Dictionary,gust:Vector3=Vector3.ZERO)->Vector3:
	return Vector3.DOWN*Gear.rifles[gun].gravity*r.drop+gust*DRIFT[gun]
static func at(from:Vector3,vel:Vector3,force:Vector3,t:float)->Vector3:
	return from+vel*t+force*t*t*.5
# How far the barrel is raised so a round meets the crosshair at this range.
static func rise(gun:int,r:Dictionary,metres:float)->float:
	var v:float=Gear.rifles[gun].speed*r.speed
	return .5*asin(clampf(Gear.rifles[gun].gravity*r.drop*metres/maxf(1.,v*v),0.,1.))
static func lift(line:Vector3,angle:float)->Vector3:
	var side:=line.cross(Vector3.UP)
	return line if side.length_squared()<.0001 else line.rotated(side.normalized(),angle)
# Mils of holdover still needed at this range with this zero. Below zero, hold under.
static func hold(gun:int,r:Dictionary,zero:float,metres:float)->float:
	return (rise(gun,r,metres)-rise(gun,r,zero))*1000.

func launch(player,world:World3D,r:Dictionary,latency:float=0.0,line:Vector3=Vector3.ZERO,gust:Vector3=Vector3.ZERO)->Dictionary:
	var w=Gear.rifles[player.gun]
	var v:Vector3=(player.aim_dir() if line==Vector3.ZERO else line)*w.speed*r.speed
	next_id+=1
	var q:=PhysicsRayQueryParameters3D.create(player.eye_pos(),player.eye_pos()+v,3,[player.get_rid()])
	q.hit_from_inside=true
	var shot:Dictionary={"id":next_id,"pid":player.pid,"team":player.team,"pos":player.eye_pos(),"vel":v,"force":pull(player.gun,r,gust),"own":player.get_rid(),"ttl":w.life,"age":0.0,"ray":q,"world":world,"debt":clampf(latency,0.,REWIND),"born":clock-clampf(latency,0.,REWIND)}
	rounds.append(shot)
	return shot

func advance(dt:float,hit:Callable)->void:
	for i in range(rounds.size()-1,-1,-1):
		var shot:=rounds[i]
		var extra:=minf(shot.debt,dt*CATCH_UP)
		shot.debt-=extra
		var left:=dt+extra
		while left>.00001:
			var d:=minf(left,1.0/120.0)
			var force:Vector3=shot.force
			var end:Vector3=shot.pos+shot.vel*d+force*d*d*.5
			var q:PhysicsRayQueryParameters3D=shot.ray
			q.from=shot.pos;q.to=end
			var late:bool=!people.is_empty() and shot.born+shot.age<clock-1./90.
			# Hunters are then looked up in the past instead. Everything else stands still.
			q.exclude=people.values().map(func(p):return p.get_rid()) if late else [shot.own]
			var impact:Dictionary=shot.world.direct_space_state.intersect_ray(q)
			if late:impact=past(shot,end if impact.is_empty() else impact.position,impact)
			shot.age+=d;shot.ttl-=d
			if !impact.is_empty():
				rounds.remove_at(i)
				hit.call(shot,impact)
				break
			shot.pos=end
			shot.vel+=force*d
			left-=d
			if shot.ttl<=0:
				rounds.remove_at(i)
				break

# The first hunter the round meets where they stood at that moment, or `found`.
func past(shot:Dictionary,end:Vector3,found:Dictionary)->Dictionary:
	var from:Vector3=shot.pos
	var near:=INF
	for p in people.values():
		if p.pid==shot.pid or !p.alive():continue
		var was:Array=p.recall(shot.born+shot.age)
		var hit:=capsule(from,end,was[0],was[1],p.capsule.radius)
		if hit.is_empty():continue
		var far:float=from.distance_squared_to(hit[0])
		if far<near:
			near=far
			found={"collider":p,"position":hit[0],"normal":hit[1]}
	return found
# Where a line enters an upright body standing at `foot`, as [place, normal].
static func capsule(from:Vector3,to:Vector3,foot:Vector3,height:float,radius:float)->Array:
	var low:=foot.y+radius
	var high:=maxf(low,foot.y+height-radius)
	var way:=to-from
	var flat:=Vector2(way.x,way.z)
	var side:=Vector2(from.x-foot.x,from.z-foot.z)
	# Well out of reach.
	if side.length()>flat.length()+radius:return []
	var inner:=Vector3(foot.x,clampf(from.y,low,high),foot.z)
	if from.distance_squared_to(inner)<=radius*radius:return [from,-way.normalized()]
	var best:=INF
	var a:=flat.length_squared()
	if a>.0000001:
		var b:=side.dot(flat)
		var d:=b*b-a*(side.length_squared()-radius*radius)
		if d>=0.:
			var t:=(-b-sqrt(d))/a
			var y:=from.y+way.y*t
			if t>=0. and t<=1. and y>=low and y<=high:best=t
	var full:=way.length_squared()
	for y in [low,high]:
		var gap:=from-Vector3(foot.x,y,foot.z)
		var b:=gap.dot(way)
		var d:=b*b-full*(gap.length_squared()-radius*radius)
		if full<.0000001 or d<0.:continue
		var t:=(-b-sqrt(d))/full
		if t>=0. and t<=1. and t<best:best=t
	if best==INF:return []
	var spot:=from+way*best
	return [spot,(spot-Vector3(foot.x,clampf(spot.y,low,high),foot.z)).normalized()]
