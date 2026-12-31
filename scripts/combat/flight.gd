class_name Ballistics
extends RefCounted
const Gear=preload("res://resources/kit.gd")
var rounds:Array[Dictionary]=[]
var next_id:int=0

func launch(player,world:World3D,r:Dictionary,latency:float=0.0,line:Vector3=Vector3.ZERO)->Dictionary:
	var w=Gear.rifles[player.gun]
	var v:Vector3=(player.aim_dir() if line==Vector3.ZERO else line)*w.speed*r.speed
	next_id+=1
	var q:=PhysicsRayQueryParameters3D.create(player.eye_pos(),player.eye_pos()+v,3,[player.get_rid()])
	q.hit_from_inside=true
	var shot:Dictionary={"id":next_id,"pid":player.pid,"team":player.team,"pos":player.eye_pos(),"vel":v,"drop":w.gravity*r.drop,"ttl":w.life,"age":0.0,"ray":q,"world":world,"debt":minf(.085,latency)}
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
			var gravity:Vector3=Vector3.DOWN*shot.drop
			var end:Vector3=shot.pos+shot.vel*d+gravity*d*d*.5
			var q:PhysicsRayQueryParameters3D=shot.ray
			q.from=shot.pos;q.to=end
			var impact:Dictionary=shot.world.direct_space_state.intersect_ray(q)
			shot.age+=d;shot.ttl-=d
			if !impact.is_empty():
				rounds.remove_at(i)
				hit.call(shot,impact)
				break
			shot.pos=end
			shot.vel+=gravity*d
			left-=d
			if shot.ttl<=0:
				rounds.remove_at(i)
				break
