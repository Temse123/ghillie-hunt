extends MultiMeshInstance3D
# Finches and tits in one draw call. They forage round a bush and, when Fauna
# puts the flock up, burst out together and cross to another one.
const F=preload("res://scripts/world/forge.gd")
var fauna
var members:Array=[]
var time:=0.
var frame:=0
# How far along each flock was when it was last posed.
var was:=PackedFloat32Array()

static func bird()->Mesh:
	var f:=draw(false)
	f.step_down(draw(true))
	var m:=ShaderMaterial.new()
	m.shader=preload("res://shaders/songbird.gdshader")
	return f.bake(m,.006)

static func draw(coarse:bool)->F:
	var f:=F.new()
	f.coarse=coarse
	var back:=Color("6f6450")
	var rings:=[]
	for row in [[.040,.030,.004,.004],[.026,.030,.012,.012],[.006,.028,.0195,.021],[-.014,.030,.0205,.0225],[-.032,.038,.0165,.0175],[-.044,.045,.0150,.0155],[-.056,.047,.0125,.0125],[-.064,.046,.005,.005]]:
		rings.append(F.superellipse(Vector3(0,row[1],row[0]),Vector2(row[2],row[3]),2.,10))
	f.hull(rings,back,false)
	for i in f.positions.size():f.colors[i]=Color(back.lerp(Color("c9b890"),smoothstep(.0,.7,-f.normals[i].y)),1.)
	f.finish=1.
	f.sweep([Vector3(0,.045,-.062),Vector3(0,.043,-.074)],[Vector2(.0032,.0036),Vector2(.0008,.0008)],Color("3a342a"),2.,6)
	for s in [-1.,1.]:
		f.add("ball",Vector3(s*.0118,.050,-.050),Vector3(.004,.0055,.0055),Color("0c0a08"))
		f.rod(Vector3(s*.007,.012,-.004),Vector3(s*.008,0.,-.008),.0022,Color("4b4032"))
		f.sweep([Vector3(s*.003,.030,.034),Vector3(s*.007,.028,.066),Vector3(s*.010,.027,.082)],[Vector2(.006,.0015),Vector2(.0065,.0012),Vector2(.003,.0008)],Color("4f4636"),2.,6)
		f.finish=.5
		f.sweep([Vector3(s*.008,.042,-.014),Vector3(s*.045,.044,-.018),Vector3(s*.078,.044,-.008),Vector3(s*.108,.043,.010)],[Vector2(.017,.003),Vector2(.021,.0022),Vector2(.0165,.0016),Vector2(.003,.0008)],Color("584d3b"),2.,8,Vector3.BACK)
		f.finish=1.
	return f

func gather(owner_fauna)->void:
	fauna=owner_fauna
	var rng:=RandomNumberGenerator.new()
	rng.seed=55
	for f in fauna.flocks:
		for j in f.size:
			members.append([f,j,Vector3(rng.randfn(),rng.randfn()*.5,rng.randfn()),rng.randf(),rng.randf_range(1.15,1.45),Transform3D.IDENTITY,Color()])
		was.append(-1.)
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data=true
	multimesh.mesh=bird()
	multimesh.instance_count=members.size()
	gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	var r:float=fauna.land.radius
	custom_aabb=AABB(Vector3(-r,-20,-r),Vector3(r*2,90,r*2))

# Some sit on the outer twigs, the rest hop about on the ground beside it.
func roost(perch:int,m:Array)->Transform3D:
	var base:Vector3=fauna.perches[perch]
	var seed_v:float=m[3]*40.+m[1]*2.4+perch
	var turn:float=sin(floorf(time*.45+m[3]*9.)*12.9+seed_v)*3.
	if m[1]%2==0:
		var out:=Vector2.from_angle(seed_v)*.34
		return Transform3D(Basis(Vector3.UP,turn),base+Vector3(out.x,.74+.18*m[3],out.y))
	var beat:float=time*.8+m[3]*7.
	var jump:float=fposmod(beat,1.)
	var from:=spot(seed_v,floorf(beat)-1.)
	var to:=spot(seed_v,floorf(beat))
	var step:=smoothstep(0.,.18,jump)
	var at:=from.lerp(to,step)
	var ahead:=to-from
	var ground:float=fauna.land.floor_at(base.x+at.x,base.z+at.y)
	var peck:=.55*maxf(0.,sin(time*9.+seed_v))*float(jump>.4)
	return Transform3D(Basis(Vector3.UP,atan2(-ahead.x,-ahead.y))*Basis(Vector3.RIGHT,-peck),Vector3(base.x+at.x,ground+.05*sin(step*PI),base.z+at.y))
func spot(s:float,n:float)->Vector2:
	return Vector2.from_angle(s+sin(n*1.7+s)*.6)*(1.5+.45*sin(n*2.3+s))

func tick(dt:float,eye:Vector3,ahead:=Vector3.ZERO,edge:=-1.)->void:
	time+=dt;frame+=1
	var n:=0
	var first:=0
	for f in fauna.flocks:
		var from:Vector3=fauna.perches[f.at]
		var to:Vector3=fauna.perches[f.to]
		var start:=first
		first+=f.size
		var rests:bool=f.t>=1.
		var gap:=minf(from.distance_squared_to(eye),to.distance_squared_to(eye))
		if gap>(8100. if rests else 67600.):continue
		if rests and gap>100. and (to-eye).normalized().dot(ahead)<edge:continue
		# Birds sitting farther off hop at half the frame rate.
		var again:bool=!rests or gap<600. or (frame+f.id)%2==0 or f.t!=was[f.id]
		was[f.id]=f.t
		for i in range(start,start+f.size):
			var m:Array=members[i]
			if again:
				var spread:=0.
				# Members leave and land a moment apart.
				var u:=clampf(f.t*1.12-m[3]*.12,0.,1.)
				var xf:Transform3D
				if u<=0.:xf=roost(f.at,m)
				elif u>=1.:xf=roost(f.to,m)
				else:
					var here:=path(from,to,u,m)
					var next:=path(from,to,minf(1.,u+.012),m)
					if u>.985:next=here+(to-from).normalized()*.1
					spread=1.
					xf=Transform3D(Basis.looking_at((next-here).normalized()+Vector3(.0001,0,0)),here)
				xf.basis=xf.basis.scaled_local(Vector3.ONE*m[4])
				m[5]=xf;m[6]=Color(spread,m[3],fmod(f.id*.37,1.),0.)
			multimesh.set_instance_transform(n,m[5])
			multimesh.set_instance_custom_data(n,m[6])
			n+=1
	multimesh.visible_instance_count=n
	visible=n>0

func path(from:Vector3,to:Vector3,u:float,m:Array)->Vector3:
	var a:=roost_start(from,m)
	var b:=roost_start(to,m)
	var go:=lerpf(u,smoothstep(0.,1.,u),.4)
	var crest:=7.5+from.distance_to(to)*.05
	var p:=a.lerp(b,go)
	p.y+=crest*pow(sin(u*PI),.72)
	# Bounding flight and a loose, shifting bunch.
	p.y+=.35*sin(u*24.+m[3]*6.)*sin(u*PI)
	return p+m[2]*1.5*sin(u*PI)
func roost_start(at:Vector3,m:Array)->Vector3:
	return at+Vector3(cos(m[3]*40.),0.,sin(m[3]*40.))*.5+Vector3.UP*(.8 if m[1]%2==0 else .1)
