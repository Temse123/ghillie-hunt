extends Node3D
# The line where players stop, all the way round: a low mossy wall, with posts,
# rope and faded orange markers that stand clear of the grass. Across water the
# rope lies on floats. It only shows the edge. Movement holds players to exactly
# this line, so nobody gets onto or behind it, and shots pass to the rock.
const F=preload("res://scripts/world/forge.gd")
const OUT=.52
const SPACING=3.4
const TALL=2.05
const SECTORS=24
const WOOD=Color("6b5942")
const MARK=Color("e2742c")

func build(land)->void:
	var length:float=land.girth*TAU
	var dice:=RandomNumberGenerator.new();dice.seed=5021+land.map
	var stones:=[]
	stones.resize(SECTORS)
	for i in SECTORS:stones[i]=PackedFloat32Array()
	var count:=int(length/.74)
	for i in count:
		var a:=TAU*(i+dice.randf_range(-.18,.18))/count
		var at:Vector2=land.edge(a,OUT+.12)
		if land.water_distance(at.x,at.y)<.35:continue
		var way:Vector2=land.outward(a)
		var y:float=land.floor_at(at.x,at.y)
		# The upper course sags and breaks here and there, like the field walls.
		for c in (1 if dice.randf()<.10 else 2):
			var size:=Vector3(dice.randf_range(.42,.54),dice.randf_range(.34,.43),dice.randf_range(.30,.40))
			var turn:=Basis(Vector3.UP,PI*.5-way.angle()+dice.randf_range(-.25,.25)+PI*(dice.randi()%2))
			F.pack(stones[i*SECTORS/count],Transform3D(turn.scaled_local(size),Vector3(at.x,y-.12+.31*c,at.y)))
	for list in stones:
		if !list.is_empty():F.bulk(self,land.plants.meshes[4],list,true)
	var posts:=int(length/SPACING)
	for s in SECTORS:
		var f=F.new()
		var from:=posts*s/SECTORS
		var to:=posts*(s+1)/SECTORS
		var before:Vector4=stand(land,TAU*from/posts)
		var origin:=Vector3(before.x,before.y,before.z)
		for i in range(from,to):
			var here:=before
			before=stand(land,TAU*(i+1)/posts)
			var foot:=Vector3(here.x,here.y,here.z)-origin
			var next:=Vector3(before.x,before.y,before.z)-origin
			var lean:=Vector3(.05*sin(i*2.3),0.,.05*cos(i*1.7))
			var ahead:=Vector3(.05*sin((i+1)*2.3),0.,.05*cos((i+1)*1.7))
			if here.w<.5:
				f.rod(foot-Vector3.UP*.5,foot+Vector3.UP*TALL+lean,.135,WOOD.darkened(.12*sin(i*3.1)+.12))
				# A painted band and a short cloth strip on every post.
				f.finish=.9
				f.rod(foot+lean*.9+Vector3.UP*(TALL-.30),foot+lean+Vector3.UP*(TALL-.10),.152,MARK)
				f.rod(foot+lean*.8+Vector3.UP*(TALL-.42),foot+lean*.9+Vector3.UP*(TALL-.31),.150,Color("ddd6c4"))
				var way:=Vector3(next.x-foot.x,0.,next.z-foot.z).normalized()
				f.add("box",foot+lean+Vector3.UP*(TALL-.36)+way*.17,Vector3(.22,.30,.015),MARK.darkened(.12*(i%3)),Basis(Vector3.UP,atan2(-way.z,way.x)+.3*sin(i*1.9))*Basis(Vector3.BACK,.12*sin(i*2.7)))
				f.finish=1.
			for high in ([TALL-.22,1.10] if here.w<.5 and before.w<.5 else [TALL-.22]):
				var p:Vector3=foot+lean+Vector3.UP*(high if here.w<.5 else .07)
				var q:Vector3=next+ahead+Vector3.UP*(high if before.w<.5 else .07)
				var last:=p
				for j in range(1,6):
					var t:=j/5.
					var r:Vector3=p.lerp(q,t)+Vector3.DOWN*.17*(4.*t*(1.-t))*float(here.w<.5 or before.w<.5)
					f.finish=.9
					f.rod(last,r,.028,Color("a3946f"))
					if here.w>.5 or before.w>.5:
						if absf(r.y-minf(p.y,q.y))<.5:f.add("round",r,Vector3(.24,.20,.24),MARK if j%2 else Color("cfc7b2"))
					f.finish=1.
					last=r
		var node:=F.instance(self,f.bake(F.siding()),origin)
		node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED

# Foot of a post, or the water's surface with w set to one.
func stand(land,a:float)->Vector4:
	var at:Vector2=land.edge(a,OUT)
	if land.water_distance(at.x,at.y)<.5:
		return Vector4(at.x,land.shore(at.x,at.y).y,at.y,1.)
	return Vector4(at.x,land.floor_at(at.x,at.y),at.y,0.)
