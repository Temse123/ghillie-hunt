class_name Stones
extends RefCounted
# A thrown stone. The host's copy decides where it lands. Every machine runs the
# same arc against the same ground to draw it.
const SPEED=16.5
const LIFT=.30
const WAIT=2.0
const GRAVITY=9.81
var flying:Array[Dictionary]=[]
var query:=PhysicsRayQueryParameters3D.new()

static func throw_line(p)->Array:
	var view:=Basis.from_euler(Vector3(minf(p.pitch+LIFT,1.45),p.yaw,0.))
	return [p.eye_pos()+view.x*.16,-view.z*SPEED+Vector3(p.velocity.x,0.,p.velocity.z)*.5]

func launch(pid:int,from:Vector3,velocity:Vector3)->Dictionary:
	var s:={"pid":pid,"pos":from,"vel":velocity,"age":0.,"hits":0}
	flying.append(s)
	return s

func advance(dt:float,space:PhysicsDirectSpaceState3D,landed:Callable)->void:
	for i in range(flying.size()-1,-1,-1):
		var s:=flying[i]
		s.age+=dt
		# Terrain and objects only: a stone must not find a hidden hunter.
		query.from=s.pos;query.to=s.pos+s.vel*dt+Vector3.DOWN*GRAVITY*dt*dt*.5
		query.collision_mask=1
		s.vel.y-=GRAVITY*dt
		var hit:=space.intersect_ray(query)
		if hit.is_empty():
			s.pos=query.to
			if s.age<7.:continue
		else:
			s.pos=hit.position+hit.normal*.03
			s.hits+=1
			if s.hits==1 and hit.normal.y<.9:
				s.vel=s.vel.bounce(hit.normal)*.35
				continue
		flying.remove_at(i)
		landed.call(s.pos)
