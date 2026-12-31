extends SceneTree
# Balance, slope, edge and spawn quality of the generated field.
const R=preload("res://resources/rules.gd")
const L=preload("res://scripts/world/valley.gd")
class Dummy:
	var position:Vector3
	var team:int
	var life:=1
	func alive()->bool:return true
var failures:=0
func _initialize()->void:run.call_deferred()
func verify(ok:bool,reason:String)->void:
	if !ok:
		failures+=1
		printerr("FAIL ",reason)
# Walking cost across the real surface on a 4 m lattice.
func routes(land,hills:Array,from:Vector2)->Dictionary:
	var grid:=AStar2D.new()
	var n:=int(land.radius/4.)
	for z in range(-n,n+1):
		for x in range(-n,n+1):
			var pt:=Vector2(x,z)*4.
			if land.beyond(pt.x,pt.y)<-1. and !(land.plan and land.near_hut(pt,3.6)):grid.add_point((z+n)*1000+x+n,pt)
	for id in grid.get_point_ids():
		var a:=grid.get_point_position(id)
		for step in [1,1000,1001,999]:
			if !grid.has_point(id+step):continue
			var b:=grid.get_point_position(id+step)
			var rise:float=absf(land.floor_at(a.x,a.y)-land.floor_at(b.x,b.y))/a.distance_to(b)
			if rise<.9:grid.connect_points(id,id+step)
	var out:={}
	for at in hills:
		var path:=grid.get_point_path(grid.get_closest_point(from),grid.get_closest_point(at))
		var far:=0.
		for i in range(1,path.size()):far+=path[i].distance_to(path[i-1])
		out[at]=far if path.size() else INF
	return out
func run()->void:
	for map in R.MAPS.size():
		var r:=R.DEFAULT.duplicate()
		r.map=map
		var land:=L.new()
		root.add_child(land)
		await land.build(r,false)
		await physics_frame
		var hills:=R.hills(r)
		var bases:=R.bases(r)
		var one:=routes(land,hills,bases[1])
		var two:=routes(land,hills,bases[2])
		var sum:=[0.,0.]
		for at in hills:
			verify(one[at]<INF and two[at]<INF,"no walkable route to "+str(at))
			sum[0]+=one[at];sum[1]+=two[at]
			verify(land.water_distance(at.x,at.y)>-1.5,"hill under water")
		verify(absf(sum[0]-sum[1])/sum[0]<.04,"one team walks further overall "+str(sum))
		for i in [0,2,4]:
			var at:Vector2=hills[i]
			verify(absf(one[at]-two[at])/one[at]<.12,"uneven hill "+str(at))
		# Every compass direction ends in rock, and nobody can stand on top of it.
		for i in 360:
			var inside:Vector2=land.edge(TAU*i/360.,0.)
			var beyond:Vector2=land.edge(TAU*i/360.,12.5)
			verify(land.height(beyond.x,beyond.y)-land.floor_at(inside.x,inside.y)>5.5,"low cliff at "+str(i))
		# Arrivals should be a stalk apart, seldom in view.
		var gaps:=[]
		var seen:=0
		for round_id in 24:
			var others:={}
			for i in 8:
				var pos:Vector3=land.spawn_point(0,others)
				var gap:=INF
				for p in others.values():
					gap=minf(gap,pos.distance_to(p.position))
					if pos.distance_to(p.position)<100. and land.open_view(Vector2(pos.x,pos.z),p.position):seen+=1
				if i:gaps.append(gap)
				var d:=Dummy.new()
				d.position=pos;others[i]=d
		gaps.sort()
		print(R.MAPS[map]," base distances ",sum," nearest rival median ",gaps[gaps.size()/2]," p5 ",gaps[int(gaps.size()*.05)]," max ",gaps[-1]," pairs with bare terrain view ",seen," of ",24*28)
		verify(gaps[int(gaps.size()*.05)]>28. and gaps[-1]<150.,"spawn spacing")
		verify(!land.open_view(bases[1],Vector3(bases[2].x,land.floor_at(bases[2].x,bases[2].y),bases[2].y)),"bases see each other")
		land.queue_free()
		await process_frame
	print("LAYOUT failures ",failures)
	quit(mini(failures,1))
