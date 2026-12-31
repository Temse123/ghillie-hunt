extends Node3D
# The edge of the field: ledged cliffs under moss, vines and trees, broken by
# waterfalls. Players stop at the field radius, one step short of the rock.
const F=preload("res://scripts/world/forge.gd")
const LEVELS=5.
const ROWS=30
const SECTORS=24
const SPAN=12.
var land
var rough:=FastNoiseLite.new()
var stone:=ShaderMaterial.new()
var torrent:=ShaderMaterial.new()

func build(valley)->void:
	land=valley
	rough.seed=31+land.map
	rough.frequency=.052
	rough.fractal_octaves=4
	stone.shader=preload("res://shaders/cliff.gdshader")
	preload("res://scripts/world/materials.gd").pbr(stone,"rock","mossy_rock","1k")
	stone.set_shader_parameter("earth",land.sample)
	torrent.shader=preload("res://shaders/torrent.gdshader")
	torrent.set_shader_parameter("noise",land.sample)
	var parts:=[]
	parts.resize(SECTORS)
	await land.share(SECTORS,func(i:int)->void:parts[i]=sector(i),.48,.54)
	for part in parts:
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,part[0])
		mesh.surface_set_material(0,stone)
		var wall:=F.instance(self,mesh)
		wall.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for pair in [[3,part[1]],[7,part[2]],[6,part[3]],[11,part[4]],[4,part[5]]]:
			if pair[1].is_empty():continue
			var growth:=F.bulk(self,land.plants.meshes[pair[0]],pair[1],pair[0]==4)
			if pair[0] in [6,7]:growth.visibility_range_end=150.
	for f in land.falls:
		cascade(f)
		if land.winter:icicles(f)

func near_fall(a:float)->float:
	var best:=INF
	for f in land.falls:best=minf(best,absf(angle_difference(a,f.z)))
	return best*land.girth

# Foot and top of the wall by direction: x is the ground, y the brink.
func reach(a:float)->Vector2:
	var foot:Vector2=land.edge(a,.6)
	var crest:Vector2=land.edge(a,SPAN+.4)
	return Vector2(land.height(foot.x,foot.y)-1.4,land.height(crest.x,crest.y)-.08)

# A point on the rock. t climbs from 0 at the foot to 1 at the brink.
func face(a:float,t:float,ends:Vector2)->Vector3:
	var brim:Vector2=land.edge(a,0.)
	var y:=lerpf(ends.x,ends.y,t)
	var x:=brim.x
	var z:=brim.y
	var calm:=smoothstep(1.4,5.,near_fall(a))
	# Strata tilt and break, so ledges never run level right around the field.
	var q:=t*(LEVELS+2.2*rough.get_noise_2d(x*.45,z*.45))+1.9*rough.get_noise_3d(x*1.1,y*.5,z*1.1)+.5*rough.get_noise_3d(x*4.,y*3.,z*4.)
	q=maxf(q,0.)
	var ledge:=(floorf(q)+smoothstep(.45,1.,q-floorf(q)))/LEVELS
	var out:=1.7+7.2*clampf(ledge,0.,1.2)
	out+=calm*(4.4*rough.get_noise_3d(x*1.5,y*.35,z*1.5)+2.8*absf(rough.get_noise_3d(x*4.4,y*1.4,z*4.4))+1.*rough.get_noise_3d(x*13.,y*10.,z*13.))
	out+=(1.-calm)*.65
	# Stay in front of the heightfield, which climbs just behind the rock.
	out=minf(out,4.2+6.*(.5-sin(asin(clampf(1.-2.*t,-1.,1.))/3.)))
	out=lerpf(maxf(out,.75),SPAN+.4,smoothstep(.93,1.,t))
	y+=.4*rough.get_noise_3d(x*3.,y*2.,z*3.)*sin(t*PI)
	var at:Vector2=land.edge(a,out)
	return Vector3(at.x,y,at.y)

func sector(index:int)->Array:
	var r:float=land.girth
	var columns:=ceili(TAU*r/SECTORS/.62)
	var start:=TAU*index/SECTORS
	var step:=TAU/SECTORS/columns
	var ps:=PackedVector3Array()
	var ns:=PackedVector3Array()
	var tint:=PackedColorArray()
	var tri:=PackedInt32Array()
	var wide:=columns+3
	var raw:=PackedVector3Array()
	# One spare column on each side keeps normals continuous between sectors.
	for i in wide:
		var a:=start+(i-1)*step
		var ends:=reach(a)
		for j in ROWS+1:raw.append(face(a,float(j)/ROWS,ends))
	var n:=ROWS+1
	for i in columns+1:
		var a:=start+i*step
		var damp:=1.-smoothstep(1.2,6.5,near_fall(a))
		for j in n:
			var c:=(i+1)*n+j
			var up:=raw[c+1 if j<ROWS else c]-raw[c-1 if j>0 else c]
			var side:=raw[c+n]-raw[c-n]
			ps.append(raw[c])
			ns.append(side.cross(up).normalized())
			tint.append(Color(damp,float(j)/ROWS,0,1))
			if i<columns and j<ROWS:
				var k:=i*n+j
				tri.append_array(PackedInt32Array([k,k+1,k+n,k+1,k+n+1,k+n]))
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[0]=ps;arrays[1]=ns;arrays[Mesh.ARRAY_COLOR]=tint;arrays[Mesh.ARRAY_INDEX]=tri
	# Growth settles where the rock is flat enough to hold soil.
	var dice:=RandomNumberGenerator.new()
	dice.seed=915+index*37+land.map*7
	var shrubs:=PackedFloat32Array()
	var ferns:=PackedFloat32Array()
	var tufts:=PackedFloat32Array()
	var vines:=PackedFloat32Array()
	var rubble:=PackedFloat32Array()
	var length:=TAU*r/SECTORS
	for i in int(length*15.):
		var a:=start+dice.randf()*TAU/SECTORS
		var gap:=near_fall(a)
		if gap<2.4:continue
		var t:=pow(dice.randf(),.85)
		var ends:=reach(a)
		var p:=face(a,t,ends)
		var above:=face(a,minf(1.,t+.035),ends)
		var out:=Vector2(above.x-p.x,above.z-p.z).length()/maxf(.05,above.y-p.y)
		var side_out:Vector2=land.outward(a)
		var inward:=atan2(-side_out.x,-side_out.y)
		var turn:=Basis(Vector3.UP,inward+dice.randf_range(-.6,.6))
		var pick:=dice.randf()
		if out>.62 or t>.95:
			if pick<.17:F.pack(shrubs,Transform3D(turn.scaled(Vector3.ONE*dice.randf_range(.6,1.15)),p-Vector3.UP*.08))
			elif pick<.48:F.pack(ferns,Transform3D(turn.scaled(Vector3.ONE*dice.randf_range(.8,1.5)),p-Vector3.UP*.04))
			else:F.pack(tufts,Transform3D(turn.scaled(Vector3(1.2,dice.randf_range(.4,.85),1.2)),p-Vector3.UP*.05))
			# Vines spill over the lip in front of a ledge.
			if t>.28 and pick>.45:
				var lip:=face(a,t-.02,ends)
				F.pack(vines,Transform3D(Basis(Vector3.UP,inward+dice.randf_range(-.2,.2)).scaled(Vector3(1.1,1.,1.)*dice.randf_range(.8,1.7)),lip-Vector3(side_out.x,0,side_out.y)*.12))
		elif pick<.05:
			# Ferns root in cracks on the bare face.
			F.pack(ferns,Transform3D(turn.rotated(Vector3(side_out.y,0,-side_out.x),-.7).scaled(Vector3.ONE*dice.randf_range(.5,.9)),p))
	for i in int(length*.42):
		var a:=start+dice.randf()*TAU/SECTORS
		if near_fall(a)<2.2:continue
		var brink:Vector2=land.edge(a,dice.randf_range(.9,2.4))
		var size:=dice.randf_range(.45,1.5)
		var x:=brink.x
		var z:=brink.y
		F.pack(rubble,Transform3D(Basis(Vector3.UP,dice.randf()*TAU).scaled(Vector3.ONE*size),Vector3(x,land.floor_at(x,z)-.25*size,z)))
	return [arrays,shrubs,ferns,tufts,vines,rubble]

# Water drops clear of each ledge below it, so the sheet takes the inner outline.
# A second, looser layer hangs in front of the first to give the fall some depth.
func cascade(f:Vector4)->void:
	var a:=f.z
	var r:float=land.girth
	var foot:=INF
	for layer in 2:
		var half:=2.9
		var across:=14
		var down:=48
		var ps:=PackedVector3Array()
		var ns:=PackedVector3Array()
		var uv:=PackedVector2Array()
		var tri:=PackedInt32Array()
		var spans:=PackedFloat32Array()
		for i in across+1:
			var s:=2.*i/across-1.
			var b:=a+s*half/r
			var ends:=reach(b)
			var facing:Vector2=land.outward(b)
			var ray:=Vector3(facing.x,0,facing.y)
			var front:=INF
			var run:=0.
			var last:=Vector3.ZERO
			for j in down+1:
				var t:=1.-float(j)/down
				var p:Vector3
				if j<4:
					# A short brook feeds the brink.
					var brook:Vector2=land.edge(b,SPAN+.6+(3-j)*1.7)
					p=Vector3(brook.x,0,brook.y);p.y=maxf(land.height(p.x,p.z),reach(a).y)+.10-.05*absf(s)
					front=SPAN
				else:
					t=1.-float(j-4)/(down-4)
					p=face(b,t*.985,ends)
					front=minf(front,land.beyond(p.x,p.z)-.22-.16*cos(s*5.+j*.3))
					# Bulge in the middle, and fall further out toward the pool.
					var out:=front-layer*(.10+.42*(1.-t))-.22*(1.-s*s)
					var sheer:Vector2=land.edge(b,out)
					p.x=sheer.x;p.z=sheer.y
					p.y=lerpf(f.w-.25,ends.y+.05,t)
					if j==down:foot=minf(foot,out)
				if j:run+=p.distance_to(last)
				last=p
				ps.append(p);ns.append((-ray+Vector3.UP*.35).normalized());uv.append(Vector2(s*half,run))
				if i<across and j<down:
					var k:=i*(down+1)+j
					tri.append_array(PackedInt32Array([k,k+1,k+down+1,k+1,k+down+2,k+down+1]))
			spans.append(run)
		var span:=PackedVector2Array()
		for i in across+1:
			for j in down+1:span.append(Vector2(spans[i],layer))
		var arrays:=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[0]=ps;arrays[1]=ns;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_TEX_UV2]=span;arrays[Mesh.ARRAY_INDEX]=tri
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mesh.surface_set_material(0,torrent)
		var sheet:=F.instance(self,mesh)
		sheet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sheet.sorting_offset=layer*.5
		sheet.add_to_group("water")
	land.landings.append(land.edge(a,foot-.1))
	var base:Vector2=land.edge(a,foot-.25)
	var at:=Vector3(base.x,f.w+.1,base.y)
	var way:float=land.outward(a).angle()
	mist(at,way)
	splash(at,way)

# Ice hangs from the ledges beside every fall.
func icicles(f:Vector4)->void:
	var dice:=RandomNumberGenerator.new();dice.seed=771+roundi(f.z*100.)
	var ice:=F.new()
	var middle:Vector2=land.edge(f.z,1.)
	var origin:=Vector3(middle.x,f.w,middle.y)
	for i in 74:
		var side:=signf(dice.randf()-.5)*dice.randf_range(1.7,6.4)
		var b:float=f.z+side/land.girth
		var p:=face(b,dice.randf_range(.35,.97),reach(b))
		var way:Vector2=land.outward(b)
		var long:=dice.randf_range(.45,2.1)*(1.25-absf(side)*.1)
		var wide:=long*dice.randf_range(.07,.12)
		p-=Vector3(way.x,0.,way.y)*(.10+wide)
		ice.add("cone",p-origin-Vector3.UP*long*.42,Vector3(wide,long,wide),Color(.62,.72,.80).lightened(dice.randf()*.2),Basis(Vector3.RIGHT,PI))
	var glass:=StandardMaterial3D.new()
	glass.vertex_color_use_as_albedo=true;glass.roughness=.14;glass.metallic_specular=.65
	glass.backlight_enabled=true;glass.backlight=Color(.20,.26,.30)
	var node:=F.instance(self,ice.bake(glass),origin)
	node.visibility_range_end=170.;node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED

static func fading(stops:Array)->GradientTexture1D:
	var fade:=Gradient.new()
	fade.colors=PackedColorArray([Color(1,1,1,0),Color.WHITE,Color(1,1,1,0)])
	fade.offsets=PackedFloat32Array(stops)
	var ramp:=GradientTexture1D.new()
	ramp.gradient=fade
	return ramp

static func puff(size:float,color:Color,soften:float)->QuadMesh:
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE*size
	var haze:=StandardMaterial3D.new()
	haze.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.billboard_mode=BaseMaterial3D.BILLBOARD_PARTICLES
	haze.billboard_keep_scale=true
	haze.vertex_color_use_as_albedo=true
	haze.albedo_color=color
	# Soft vapour needs no light worked out for every pixel.
	haze.shading_mode=BaseMaterial3D.SHADING_MODE_PER_VERTEX
	haze.roughness=1.;haze.metallic_specular=0.
	haze.backlight_enabled=true;haze.backlight=Color(.12,.13,.13)
	haze.proximity_fade_enabled=true;haze.proximity_fade_distance=soften
	var soft:=GradientTexture2D.new()
	soft.width=64;soft.height=64
	soft.fill=GradientTexture2D.FILL_RADIAL
	soft.fill_from=Vector2(.5,.5);soft.fill_to=Vector2(1.,.5)
	var round:=Gradient.new()
	round.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.42),Color(1,1,1,0)])
	round.offsets=PackedFloat32Array([0.,.45,1.])
	soft.gradient=round
	haze.albedo_texture=soft
	quad.material=haze
	return quad

func emit(at:Vector3,a:float,drift:ParticleProcessMaterial,quad:Mesh,amount:int,life:float,seen:float)->void:
	var spray:=GPUParticles3D.new()
	drift.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spray.process_material=drift;spray.draw_pass_1=quad
	spray.amount=amount;spray.lifetime=life;spray.preprocess=life
	spray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.visibility_aabb=AABB(Vector3(-6,-2,-6),Vector3(12,10,12))
	spray.visibility_range_end=seen
	spray.sorting_offset=1.
	add_child(spray)
	spray.position=at
	spray.rotation.y=atan2(-cos(a),-sin(a))
	spray.add_to_group("water")

# Slow vapour that rolls out over the pool.
func mist(at:Vector3,a:float)->void:
	var drift:=ParticleProcessMaterial.new()
	drift.emission_box_extents=Vector3(1.9,.2,.5)
	drift.direction=Vector3(0,.75,.7)
	drift.spread=32.
	drift.initial_velocity_min=.5;drift.initial_velocity_max=1.5
	drift.gravity=Vector3(0,-.14,0)
	drift.scale_min=.7;drift.scale_max=2.1
	drift.angle_max=360.
	drift.color_ramp=fading([0.,.2,1.])
	emit(at,a,drift,puff(2.,Color(.52,.56,.57,.24),.8),30,3.4,120.)

# Heavier drops jump from the impact and fall back within a second.
func splash(at:Vector3,a:float)->void:
	var drift:=ParticleProcessMaterial.new()
	drift.emission_box_extents=Vector3(1.6,.05,.3)
	drift.direction=Vector3(0,1.,.42)
	drift.spread=30.
	drift.initial_velocity_min=1.2;drift.initial_velocity_max=3.6
	drift.gravity=Vector3(0,-7.5,0)
	drift.scale_min=.35;drift.scale_max=1.5
	drift.color_ramp=fading([0.,.08,1.])
	emit(at,a,drift,puff(.15,Color(.56,.60,.61,.42),.08),80,.85,55.)
