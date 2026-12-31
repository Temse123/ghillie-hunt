class_name Ballistics
extends RefCounted
const Gear=preload("res://resources/kit.gd")
var rounds:Array[Dictionary]=[]
var next_id:int=0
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
	var shot:Dictionary={"id":next_id,"pid":player.pid,"team":player.team,"pos":player.eye_pos(),"vel":v,"force":pull(player.gun,r,gust),"ttl":w.life,"age":0.0,"ray":q,"world":world,"debt":minf(.085,latency)}
	rounds.append(shot)
	return shot

func advance(dt:float,hit:Callable)->void:
	for i in range(rounds.size()-1,-1,-1):
		var shot:=rounds[i]
		# Capped catch-up using swept substeps, no rewind of a moving target.
		var extra:=minf(shot.debt,dt)
		shot.debt-=extra
		var left:=dt+extra
		while left>.00001:
			var d:=minf(left,1.0/120.0)
			var force:Vector3=shot.force
			var end:Vector3=shot.pos+shot.vel*d+force*d*d*.5
			var q:PhysicsRayQueryParameters3D=shot.ray
			q.from=shot.pos;q.to=end
			var impact:Dictionary=shot.world.direct_space_state.intersect_ray(q)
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
