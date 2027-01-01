class_name Valley
extends Node3D
const F=preload("res://scripts/world/forge.gd")
const Plants=preload("res://scripts/world/foliage.gd")
const Rules=preload("res://resources/rules.gd")
var map:int
# Only Map#4 follows a drawn plan. It answers for the edge, paths and buildings.
var plan:FieldPlan
# Length around the edge divided by a full turn: the radius of a round field.
var girth:float
var bases:Array
# Path, building, edge and flowers for each point of the height grid.
var chart:=PackedColorArray()
# For the tests: [inside, outside] of every door, and the way up each tower.
var doors:Array=[]
var winter:=false
var climbs:Array=[]
var radius:float
var cover:Array=[]
var landmarks:Array=[]
var stones:Array=[]
var blocks:Dictionary={}
var tip_top:float
var cells:Dictionary={}
var vegetation:Array=[]
var shades:Array=[]
var tips:Dictionary={}
var grass_count:int=0
var tall_count:int=0
var height_sum:float=0
var grove_points:Dictionary={}
var plants
var fauna:Fauna
var land:=ShaderMaterial.new()
var tile_parent:Node3D
var water:=ShaderMaterial.new()
# Foot of each fall on the ground plan, filled in by rim.gd.
var landings:Array=[]
var rng:=RandomNumberGenerator.new()
var visual:bool
var built:bool=false
var progress:float=0
var detail:float=1
var rain_state:int=-1
var occlusion:Image
var canopy:Image
var shade_size:float
const ATLAS=1024
const spacing=1.5
const pond=Vector2(-6,37)
const pond_y=-1.8
# Pairs sit opposite each other so neither team starts nearer to more shelter.
const CABINS=[Vector2(-62,-26),Vector2(62,26),Vector2(-31,88),Vector2(33,-88),Vector2(-88,46),Vector2(88,-46),Vector2(150,62),Vector2(-150,-62),Vector2(46,163),Vector2(-46,-163),Vector2(206,-88),Vector2(-206,88)]
const TOWER=Vector2(-15,-80)
# Boulder tors break up the long views and mark the junctions.
const TORS=[Vector2(10,-88),Vector2(-30,-44),Vector2(30,42),Vector2(-72,14),Vector2(72,-14),Vector2(26,-22),Vector2(-28,20),Vector2(24,96),Vector2(140,-30),Vector2(-140,30),Vector2(-90,140),Vector2(90,-140),Vector2(186,60),Vector2(-186,-60)]
# Drystone walls: middle, heading, length.
const WALLS=[[Vector2(-46,10),.1,11.],[Vector2(46,-11),.1,11.],[Vector2(-10,-24),1.4,9.],[Vector2(24,22),1.4,9.],[Vector2(-40,-70),.9,10.],[Vector2(40,72),.9,10.],[Vector2(-86,-8),1.75,9.],[Vector2(86,8),1.75,9.],[Vector2(-30,58),.2,10.],[Vector2(40,-54),.2,10.]]
# Raised ground: middle, reach along x and z, height. The north ridge looks over
# the center, and matched knolls hide each base from the opening shot.
const RISES=[[Vector2(0,-84),Vector2(62,21),8.6],[Vector2(-8,-92),Vector2(17,13),4.4],[Vector2(-79,1),Vector2(11,17),4.9],[Vector2(79,-1),Vector2(11,17),4.9],[Vector2(56,-42),Vector2(17,14),3.6],[Vector2(-56,42),Vector2(17,14),3.6],[Vector2(42,96),Vector2(24,17),6.4],[Vector2(-50,100),Vector2(22,16),5.6],[Vector2(150,-70),Vector2(38,30),10.],[Vector2(-150,70),Vector2(38,30),10.],[Vector2(110,140),Vector2(40,34),12.],[Vector2(-110,-140),Vector2(40,34),12.]]
const REACH=[-66.,5.,68.]
const FALLS=[2.79,-.35,-1.36,.66]
var pools:Array=[Vector4(pond.x,pond.y,7.7,pond_y)]
var pads:Array=[]
var falls:Array=[]
var outer:=false
var job:=-1
var rim
const TILE=16
const CLUMPS=1410
var sample:NoiseTexture2D
var trees:Node3D
var base:=Node3D.new()
var collision:=StaticBody3D.new()
var shapes:Array=[]
var accents:Array=[]
var height_data:=PackedFloat32Array()
var HALF:=168
var GRID:=2*HALF+1

# Metres outside the edge of the field, negative inside.
func beyond(x:float,z:float)->float:
	return plan.beyond(Vector2(x,z)) if plan else Vector2(x,z).length()-radius
func outward(a:float)->Vector2:return plan.outward(a) if plan else Vector2.from_angle(a)
# A place on the edge, moved outward by `out`.
func edge(a:float,out:float)->Vector2:
	return plan.rim(a)+plan.outward(a)*out if plan else Vector2.from_angle(a)*(radius+out)
func inward(pt:Vector2)->Vector2:return pt*.6 if plan else pt.limit_length(radius*.6)
func chart_at(x:float,z:float)->Color:
	var a:=clampf(x/spacing+HALF,0.,GRID-1.001)
	var b:=clampf(z/spacing+HALF,0.,GRID-1.001)
	var ix:=int(a)
	var iz:=int(b)
	var k:=iz*GRID+ix
	return chart[k].lerp(chart[k+1],a-ix).lerp(chart[k+GRID].lerp(chart[k+GRID+1],a-ix),b-iz)

func height(x:float,z:float)->float:
	var h:=open_ground(x,z)
	for p in pads:
		var gap:=Vector2(x-p.x,z-p.y).length_squared()
		if gap<289.:h=lerpf(p.z,h,smoothstep(p.w,p.w+7.4,sqrt(gap)))
	var wet:=shore(x,z)
	if wet.x<7:
		h=lerpf(maxf(h,wet.y+.63),h,smoothstep(3,7,wet.x))
		h=lerpf(wet.y-.65,h,smoothstep(-.65,3.7,wet.x))
	var out:=beyond(x,z)
	if out>6.:h+=scarp(atan2(z,x))*smoothstep(6.,12.,out)
	return h

# Rolling floor, named rises and the mountains beyond the cliffs. No water, no walls.
func open_ground(x:float,z:float)->float:
	var k:=float(map)*7.3
	var d:=Vector2(x,z).length()
	var h:=1.75*sin(x*.026+k*.16+z*.014)+1.15*cos(z*.043-.53)+1.15*sin(z*.030-x*.041+k*.23)+.34*cos(x*.115+z*.071)+.13*sin(x*.248-z*.18)
	h*=.86+.16*map
	if plan:h=plan.levelled(Vector2(x,z),plan.ground(Vector2(x,z)))
	else:
		for r in RISES:
			var q:Vector2=(Vector2(x,z)-r[0])/r[1]
			var e:=q.length_squared()
			if e<7.:h+=r[2]*exp(-e)
	var out:=beyond(x,z)
	if out>-.14*radius:
		var a:=atan2(z,x)
		var foot:=smoothstep(-.14*radius,120.,out)
		h+=foot*(20.+7.*sin(3.*a+k)+4.*sin(8.*a-k))
		if out>16.:
			# Folded spurs lean on broad peaks, with gaps that leave open sky.
			var peak:=.55+.30*sin(3.*a+1.1+k)+.22*sin(5.*a-k)+.12*sin(11.*a)
			var spur:=1.-absf(sin(a*9.+.013*d+1.3*sin(d*.017+k)))
			h+=smoothstep(16.,330.,out)*(26.+92.*clampf(peak,.08,1.1)+20.*spur)
			h+=smoothstep(16.,90.,out)*(3.1*sin(x*.071+k)*cos(z*.063)+1.5*sin(x*.16-z*.13))
	return h

# Height of the cliff that closes the play area, by compass direction.
func scarp(a:float)->float:
	var k:=float(map)*2.1
	return 14.8+3.1*sin(3.*a+k)+2.3*sin(7.*a-k)+1.5*sin(17.*a+k)

func stream_x(z:float)->float:
	return pond.x+3.6*sin((z-pond.y)*.094)

# Distance to the nearest bank and that water's level.
func shore(x:float,z:float)->Vector2:
	var best:=Vector2(INF,pond_y)
	for p in pools:
		var bank:float=Vector2(x-p.x,z-p.y).length()-p.z
		if bank<best.x:best=Vector2(bank,p.w)
	if z>pond.y and !plan:
		var bank:=absf(x-stream_x(z))-1.2
		if bank<best.x:best=Vector2(bank,pond_y)
	return best
func water_distance(x:float,z:float)->float:return shore(x,z).x
func fall_distance(x:float,z:float)->float:
	var best:=INF
	for f in falls:best=minf(best,Vector2(x-f.x,z-f.y).length())
	return best

# The strip just past the field edge where a fall comes down.
func fall_foot(pt:Vector2)->bool:
	for f in falls:
		if plan:
			if pt.distance_to(plan.rim(f.z))<3.6:return true
		elif absf(angle_difference(pt.angle(),f.z))*radius<2.7:return true
	return false

func floor_at(x:float,z:float)->float:
	if height_data.is_empty():return height(x,z)
	var a:=x/spacing+HALF
	var b:=z/spacing+HALF
	var ix:=clampi(floori(a),0,GRID-2)
	var iz:=clampi(floori(b),0,GRID-2)
	var k:=iz*GRID+ix
	# Use the same triangle diagonal as PlaneMesh and the Jolt heightfield.
	var u:=a-ix
	var v:=b-iz
	if u+v<=1:return height_data[k]*(1-u-v)+height_data[k+1]*u+height_data[k+GRID]*v
	return height_data[k+GRID+1]*(u+v-1)+height_data[k+1]*(1-v)+height_data[k+GRID]*(1-u)

func trail(x:float,z:float)->float:
	if plan:return chart_at(x,z).r if !chart.is_empty() else plan.trail(Vector2(x,z))
	var best:=absf(x-6*sin(z*.053)-.2*z-4)
	best=minf(best,absf(absf(x-.1*z-5.*sin(z*.06))-54.))
	for i in 3:best=minf(best,absf(z-lane(i,x))/sqrt(1.+pow(.077+x*REACH[i]*.0001436*float(absf(x)<118.),2)))
	if outer:
		var a:=atan2(z,x)
		best=minf(best,absf(Vector2(x,z).length()-164.-9.*sin(3.*a)))
	return best

# Three routes part at one base and meet at the other: ridge, meadow and woods.
func lane(i:int,x:float)->float:
	var open:=maxf(0.,1.-x*x/13924.)
	var sway:float=5.*cos(x*.045+1.) if i==0 else 9.*cos(x*.05) if i==1 else 6.*sin(x*.041)
	return -.077*x+open*(REACH[i]+sway)

func build(r:Dictionary,draw:bool=true)->void:
	visual=draw;radius=Rules.radius(r);map=r.map;winter=Rules.winter(r)
	if draw:RenderingServer.global_shader_parameter_set("snow",float(winter))
	plan=Rules.plan(r);bases=Rules.bases(r)
	girth=plan.girth/TAU if plan else radius
	outer=radius>150. and !plan
	HALF=ceili((radius+92.)/36.)*24
	GRID=2*HALF+1
	survey()
	add_child(base);base.add_child(collision)
	tile_parent=Node3D.new();base.add_child(tile_parent)
	trees=Node3D.new();base.add_child(trees)
	rng.seed=7811+map*337
	
	var cap:=CylinderShape3D.new()
	cap.radius=.3;cap.height=6.6
	var pine:=CylinderShape3D.new()
	pine.radius=.236;pine.height=9.3
	var rock:=SphereShape3D.new()
	rock.radius=.91
	var logshape:=BoxShape3D.new()
	logshape.size=Vector3(4,.58,.58)
	shapes=[cap,pine,cap,null,rock,logshape]
	if draw:plants=Plants.new(map)
	var step_start:=Time.get_ticks_usec()
	var rows:=[]
	rows.resize(GRID)
	rehearse()
	await share(GRID,func(z:int)->void:
		var row:=PackedFloat32Array()
		row.resize(GRID)
		for x in GRID:row[x]=height((x-HALF)*spacing,(z-HALF)*spacing)
		rows[z]=row,0.,.24)
	for row in rows:height_data.append_array(row)
	rows.clear()
	if plan:await survey_chart()
	step_start=Time.get_ticks_usec()
	var hm:=HeightMapShape3D.new()
	hm.map_width=GRID;hm.map_depth=GRID;hm.map_data=height_data
	var ground:=CollisionShape3D.new()
	ground.shape=hm;ground.scale=Vector3(spacing,1,spacing);collision.add_child(ground)
	if draw:terrain()
	# Keep the entire match's concealment resident. Finish generation before spawn.
	dress_stone()
	var span:=ceili((radius+40)/32)
	for iz in range(-span,span):
		for ix in range(-span,span):
			if beyond((ix+.5)*32.,(iz+.5)*32.)<52.:populate(Vector2i(ix,iz))
			if Time.get_ticks_usec()-step_start>7000:
				progress=.28+.2*float((iz+span)*span*2+ix+span)/(span*span*4)
				await get_tree().process_frame
				step_start=Time.get_ticks_usec()
	grove_points.clear()
	if draw:bake_shade()
	if plan:
		preload("res://scripts/world/hamlet.gd").new().build(self)
		if draw:lanterns()
	else:
		for point in CABINS:
			if point.length()<radius-6:landmark(point)
		lookout()
	for body in blocks.values():base.add_child(body)
	if draw:
		flood()
		rim=preload("res://scripts/world/rim.gd").new()
		base.add_child(rim)
		await rim.build(self)
		var border=preload("res://scripts/world/border.gd").new()
		base.add_child(border);border.build(self)
		var feet:=PackedVector3Array()
		for at in landings:feet.append(Vector3(at.x,at.y,4.6))
		while feet.size()<5:feet.append(Vector3(9999.,9999.,4.6))
		water.set_shader_parameter("landings",feet)
		await horizon()
		step_start=Time.get_ticks_usec()
		var extent:=ceili((radius+3)/TILE)
		var keys:=[]
		for z in range(-extent,extent):
			for x in range(-extent,extent):
				if beyond((x+.5)*TILE,(z+.5)*TILE)<14.:keys.append(Vector2i(x,z))
		var sown:=[]
		sown.resize(keys.size())
		tip_top=plants.meshes[6].get_aabb().end.y
		var first:=[]
		for i in keys.size():
			var mid:=(Vector2(keys[i])+Vector2(.5,.5))*TILE
			if notable().any(func(at:Vector2)->bool:return maxf(absf(at.x-mid.x),absf(at.y-mid.y))<=TILE*.5):first.append(i)
		await share(keys.size(),func(i:int)->void:sown[i]=sow(keys[i]),.62,.90,first)
		step_start=Time.get_ticks_usec()
		for i in keys.size():
			plant_grass(keys[i],sown[i])
			sown[i]=null
			if Time.get_ticks_usec()-step_start>7000:
				progress=.90+.1*i/keys.size()
				await get_tree().process_frame
				step_start=Time.get_ticks_usec()
	fauna=Fauna.new()
	base.add_child(fauna)
	fauna.populate(self,draw)
	progress=1;built=true

# Places that between them reach every branch of the ground and plant code.
func notable()->Array:
	if plan:
		var spots:=[Vector2.ZERO,edge(0.,-3.),edge(2.,-3.),edge(4.,-3.)]
		for b in plan.boxes:spots.append_array([Vector2(b.x,b.y),Vector2(b.x+b.z+3.,b.y)])
		for c in plan.clumps:spots.append(Vector2(c.x,c.y))
		for q in [Vector2(960,600),Vector2(840,500),Vector2(650,208),Vector2(972,560),Vector2(560,505)]:spots.append(plan.at(q))
		for p in pools:spots.append_array([Vector2(p.x,p.y),Vector2(p.x+p.z+2.,p.y)])
		return spots
	var list:=[Vector2.ZERO,TOWER,CABINS[0],Vector2(stream_x(70.),70.),Vector2(stream_x(70.)+3.,70.),Vector2(0.,radius*.93)]
	for p in pools:list.append_array([Vector2(p.x,p.y),Vector2(p.x+p.z+2.,p.y)])
	for f in falls:list.append(Vector2(f.x,f.y))
	return list

# Godot 4.8 finishes preparing a script's untyped operations the first time they
# run. When several threads do that at once it can crash, so every kind of work
# runs on this thread before it is shared out.
func rehearse()->void:
	for at in notable():height(at.x,at.y)
	for p in pads:height(p.x+1.,p.y)
	for far in [2.,9.,14.,20.,80.,200.,340.]:
		for i in 8:
			var ray:=edge(i*TAU/8.+.1,far)
			height(ray.x,ray.y)

# Split pure calculations across the CPU cores while the loading screen keeps drawing.
func share(count:int,task:Callable,from:float,to:float,first:Array=[])->void:
	var began:=Time.get_ticks_usec()
	for i in first+range(0,count,maxi(1,count/5)):
		task.call(i)
		if Time.get_ticks_usec()-began>7000:
			await get_tree().process_frame
			began=Time.get_ticks_usec()
	job=WorkerThreadPool.add_group_task(task,count,-1,true,"Woodland")
	while !WorkerThreadPool.is_group_task_completed(job):
		progress=lerpf(from,to,float(WorkerThreadPool.get_group_processed_element_count(job))/count)
		await get_tree().process_frame
	WorkerThreadPool.wait_for_group_task_completion(job)
	job=-1
func _exit_tree()->void:
	if job>=0:
		WorkerThreadPool.wait_for_group_task_completion(job)
		job=-1
func _notification(what:int)->void:
	if what==NOTIFICATION_PREDELETE:
		for body in blocks.values():
			if is_instance_valid(body) and !body.is_inside_tree() and !body.get_parent():body.free()

# Fix the level of every pool and building before the ground is shaped.
func survey()->void:
	pads.clear();falls.clear()
	if plan:
		pools=[]
		for share_round in FieldPlan.FALLS:
			var a:float=share_round*TAU
			var p:=edge(a,-2.4)
			pools.append(Vector4(p.x,p.y,3.9,open_ground(p.x,p.y)-.75))
			falls.append(Vector4(p.x,p.y,a,pools[-1].w))
		for i in plan.boxes.size():
			var b:=plan.boxes[i]
			var level:=open_ground(b.x,b.y)
			if i<FieldPlan.FARM:level=.6
			pads.append(Vector4(b.x,b.y,level,Vector2(b.z,b.w).length()+(.4 if i<FieldPlan.FARM else 1.6)))
		for i in [1,2]:pads.append(Vector4(bases[i].x,bases[i].y,open_ground(bases[i].x,bases[i].y),4.6))
		return
	pools=[Vector4(pond.x,pond.y,7.7,pond_y)]
	for a in FALLS:
		var p:=Vector2.from_angle(a)*(radius-2.4)
		pools.append(Vector4(p.x,p.y,3.9,open_ground(p.x,p.y)-.75))
		falls.append(Vector4(p.x,p.y,a,pools[-1].w))
	var mouth:=Vector2(stream_x(radius),radius)
	mouth=mouth.normalized()*(radius-2.)
	pools.append(Vector4(mouth.x,mouth.y,3.6,pond_y))
	falls.append(Vector4(mouth.x,mouth.y,mouth.angle(),pond_y))
	for point in CABINS+[TOWER,Rules.BASES[1],Rules.BASES[2]]:
		if point.length()<radius-6:pads.append(Vector4(point.x,point.y,open_ground(point.x,point.y),4.6))

# Work out the drawn plan once for each grid point. Plants, sounds, the map and
# the ground shader all read it back from here.
func survey_chart()->void:
	var rows:=[]
	rows.resize(GRID)
	for at in notable():plan.trail(at);plan.hut(at);plan.flowers(at);plan.trees(at)
	await share(GRID,func(j:int)->void:
		var row:=PackedColorArray()
		row.resize(GRID)
		for i in GRID:
			var p:=Vector2((i-HALF)*spacing,(j-HALF)*spacing)
			var out:=beyond(p.x,p.y)
			row[i]=Color(minf(plan.trail(p),99.),minf(plan.hut(p),99.),clampf(out,-99.,99.),plan.flowers(p)) if out<40. else Color(99.,99.,99.,0.)
		rows[j]=row,.24,.28)
	var data:=PackedColorArray()
	for row in rows:data.append_array(row)
	chart=data

func terrain()->void:
	var source:=FastNoiseLite.new()
	source.frequency=.056;source.fractal_octaves=5
	sample=NoiseTexture2D.new()
	sample.noise=source;sample.width=512;sample.height=512;sample.seamless=true
	land.shader=preload("res://shaders/land.gdshader")
	land.set_shader_parameter("earth",sample)
	preload("res://scripts/world/materials.gd").forest_floor(land)
	var grass_color:Color=[Color("41582b"),Color("304626"),Color("786834"),Color("5f6b30")][map]
	land.set_shader_parameter("moss",grass_color)
	var basins:=PackedVector4Array()
	for p in pools:basins.append(p)
	while basins.size()<6:basins.append(Vector4(9999.,9999.,1.,-99.))
	land.set_shader_parameter("pools",basins)
	if plan:
		var sheet:=ImageTexture.create_from_image(Image.create_from_data(GRID,GRID,false,Image.FORMAT_RGBAF,chart.to_byte_array()))
		land.set_shader_parameter("charted",true)
		land.set_shader_parameter("chart",sheet)
		land.set_shader_parameter("chart_span",GRID*spacing)
	land.set_shader_parameter("outer",outer)
	land.set_shader_parameter("rim",radius)
	# PlaneMesh enumerates X and Z backwards. Build vertices in heightfield order
	# so the visible triangles match floor_at, the Jolt grid and planted objects.
	var vs:=PackedVector3Array()
	var ns:=PackedVector3Array()
	vs.resize(GRID*GRID)
	ns.resize(GRID*GRID)
	for j in vs.size():
		var column:=j%GRID
		var row:=j/GRID
		vs[j]=Vector3((column-HALF)*spacing,height_data[j],(row-HALF)*spacing)
		ns[j]=Vector3.UP
		if row>0 and row<GRID-1 and column>0 and column<GRID-1:
			ns[j]=Vector3(height_data[j-1]-height_data[j+1],2*spacing,height_data[j-GRID]-height_data[j+GRID]).normalized()
	# Visual patches share one continuous collision heightfield.
	for cz in range(0,GRID-1,48):
		for cx in range(0,GRID-1,48):
			var mesh:=ArrayMesh.new()
			var pv:=PackedVector3Array()
			var pn:=PackedVector3Array()
			var tri:=PackedInt32Array()
			for z in 49:
				var off:=(cz+z)*GRID+cx
				pv.append_array(vs.slice(off,off+49));pn.append_array(ns.slice(off,off+49))
				if z<48:
					for x in 48:
						var a:=z*49+x
						tri.append_array(PackedInt32Array([a,a+1,a+49,a+1,a+50,a+49]))
			var arrays:=[]
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[0]=pv;arrays[1]=pn;arrays[Mesh.ARRAY_INDEX]=tri
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			mesh.surface_set_material(0,land)
			var patch=F.instance(tile_parent,mesh)
			patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# One surface for the river, pond and plunge pools. The ground cuts the outline.
func flood()->void:
	water.shader=preload("res://shaders/water.gdshader")
	var waves:=FastNoiseLite.new()
	waves.seed=5;waves.frequency=.022;waves.fractal_octaves=3
	var ripple:=NoiseTexture2D.new()
	ripple.width=512;ripple.height=512;ripple.seamless=true;ripple.generate_mipmaps=true
	ripple.as_normal_map=true;ripple.bump_strength=9.;ripple.noise=waves
	water.set_shader_parameter("ripple",ripple)
	water.set_shader_parameter("noise",sample)
	water.set_shader_parameter("pond",Vector2(0.,9999.) if plan else pond)
	water.set_shader_parameter("mouth",radius)
	var under:=ShaderMaterial.new()
	under.shader=preload("res://shaders/underside.gdshader")
	under.set_shader_parameter("ripple",ripple)
	water.next_pass=under
	for p in pools:
		surface(disc(p.z+3.2),Vector3(p.x,p.w,p.y))
	if plan:return
	# The ribbon follows the bends, so the banks have no steps.
	var ps:=PackedVector3Array()
	var ns:=PackedVector3Array()
	var tri:=PackedInt32Array()
	var from:=pond.y+4.
	var n:=ceili(radius+1.-from)
	for i in n+1:
		var z:=from+i
		for side in [-3.75,3.75]:
			ps.append(Vector3(stream_x(z)+side,pond_y,z));ns.append(Vector3.UP)
		if i<n:tri.append_array(PackedInt32Array([i*2,i*2+1,i*2+2,i*2+1,i*2+3,i*2+2]))
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[0]=ps;arrays[1]=ns;arrays[Mesh.ARRAY_INDEX]=tri
	var ribbon:=ArrayMesh.new()
	ribbon.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	surface(ribbon,Vector3.ZERO)

# One flat sheet. A closed shape would show its lower side to a prone hunter.
func disc(r:float)->Mesh:
	var ps:=PackedVector3Array([Vector3.ZERO])
	var ns:=PackedVector3Array([Vector3.UP])
	var tri:=PackedInt32Array()
	for i in 40:
		var a:=TAU*i/40.
		ps.append(Vector3(cos(a)*r,0,sin(a)*r));ns.append(Vector3.UP)
		tri.append_array(PackedInt32Array([0,1+i,1+(i+1)%40]))
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[0]=ps;arrays[1]=ns;arrays[Mesh.ARRAY_INDEX]=tri
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func surface(mesh:Mesh,at:Vector3)->void:
	mesh.surface_set_material(0,water)
	var sheet:=F.instance(base,mesh,at)
	sheet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	sheet.add_to_group("water")

func near_hut(pt:Vector2,margin:float)->bool:
	# Margins count from the middle of a cabin, about three metres in.
	if plan:return (chart_at(pt.x,pt.y).g if !chart.is_empty() else plan.hut(pt))<margin-3.2
	for pos in CABINS:
		if pos.length()<radius-6 and pt.distance_squared_to(pos)<margin*margin:return true
	return pt.distance_squared_to(TOWER)<margin*margin

func tree_space(pt:Vector2)->bool:
	var bucket:=Vector2i(floori(pt.x/3.0),floori(pt.y/3.0))
	for x in range(-1,2):
		for z in range(-1,2):
			for other in grove_points.get(bucket+Vector2i(x,z),[]):
				if pt.distance_squared_to(other)<4.84:return false
	if !grove_points.has(bucket):grove_points[bucket]=[]
	grove_points[bucket].append(pt)
	return true

func populate(c:Vector2i)->void:
	var groups:=[[],[],[],[],[],[]]
	var random:=RandomNumberGenerator.new()
	random.seed=192111+map*91219+(c.x+19)*313+c.y
	for j in (420 if plan else 160):
		var x:float=(c.x+random.randf())*32
		var z:float=(c.y+random.randf())*32
		var pt:=Vector2(x,z)
		var dist:=pt.length()
		var out:=beyond(x,z)
		if out>34. or dist<6.6 or (out>-1.4 and out<12.6) or trail(x,z)<1.86:continue
		if pt.distance_to(bases[1])<4.3 or pt.distance_to(bases[2])<4.3:continue
		if near_hut(pt,6.3 if !plan else 8.4) or water_distance(x,z)<1.9 or in_stone(pt):continue
		var density:=sin(.105*x+.6*map)*cos(.114*z)+.48*cos(.17*x+.09*z)
		var grove:=smoothstep(-.65,.61,density)
		var b:=random.randf()
		var kind:int=3 if b<.365 else 4 if b<.400 else 5 if b<.416 else (1 if random.randf()<(.64 if map==1 else .28) else (0 if b>.68 else 2))
		if kind<3:
			if out<0. and random.randf()>(.34+.66*grove if !plan else .92)*woods(pt):continue
			if !tree_space(pt):continue
		elif kind==3:
			if random.randf()>(.48+.48*grove)*(1. if !plan else lerpf(.13,.62,smoothstep(.1,.6,woods(pt)))*(1.-.93*blossom(pt))):continue
		elif out>1. or (plan and (random.randf()<blossom(pt) or random.randf()<.8)):continue
		var y:=floor_at(x,z)
		var size:=random.randf_range(.74,1.31)
		if kind==2:size*=.67
		if kind==3:size*=.86
		var rot:=Basis(Vector3.UP,random.randf()*TAU)
		var xf:=Transform3D(rot.scaled(Vector3.ONE*size),Vector3(x,y,z))
		groups[kind].append(xf)
		if out>2.:continue
		if kind!=3:
			var mid:float=[3.04,4.35,3.04,0,.33,.21][kind]
			solid(shapes[kind],xf.translated(Vector3.UP*mid*size))
		var key:=Vector2i(floori(x/8),floori(z/8))
		if !cells.has(key):cells[key]=[]
		cells[key].append(Vector3(x,([.35,.31,.35,1.04,1.2,2.11][kind])*size,z))
		if kind<5 and out<=0.:cover.append(Vector3(x,kind,z))
	if !visual:return
	for i in groups.size():
		if groups[i].is_empty():continue
		var mm:=F.group(trees,plants.meshes[i],groups[i])
		if i<3:mm.lod_bias=.82
		if !plants.casters.has(plants.meshes[i]):
			vegetation.append(mm)
			continue
		mm.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var dark:=F.group(trees,plants.casters[plants.meshes[i]],groups[i])
		dark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		dark.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		dark.lod_bias=mm.lod_bias
		shades.append(dark)

# Open ridge and meadow, close woods to the south. Average cover stays level.
func blossom(pt:Vector2)->float:return chart_at(pt.x,pt.y).a if plan else 0.
func woods(pt:Vector2)->float:
	if plan:return maxf(0.,plan.trees(pt)*(1.-blossom(pt))*smoothstep(7.,16.,fall_distance(pt.x,pt.y)))
	var ridge:=exp(-pow((pt.y+80.)/17.,2)-pow(pt.x/76.,4))
	var glade:=exp(-pt.distance_squared_to(Vector2(44,-34))/230.)+exp(-pt.distance_squared_to(Vector2(-44,34))/230.)+exp(-pt.distance_squared_to(Vector2(8,66))/170.)
	var open:=1.-.66*ridge-.6*glade+.20*smoothstep(44.,72.,pt.y)
	# Leave the falls in view and thin the trees below the cliffs.
	open*=smoothstep(8.,24.,fall_distance(pt.x,pt.y))
	open*=lerpf(1.,.42,smoothstep(radius-15.,radius-5.,pt.length())*float(pt.length()<radius))
	return maxf(.03,open)

# One static body for each 32 m block. A single body for the whole field exceeds
# Jolt's compound shape limit on the widest size.
func solid(shape:Shape3D,at:Transform3D)->void:
	var key:=Vector2i(floori(at.origin.x/32),floori(at.origin.z/32))
	if !blocks.has(key):blocks[key]=StaticBody3D.new()
	var body:StaticBody3D=blocks[key]
	var id:=body.create_shape_owner(body)
	body.shape_owner_set_transform(id,at)
	body.shape_owner_add_shape(id,shape)
func solids()->int:
	var n:=0
	for body in blocks.values():n+=body.get_shape_owners().size()
	return n

func in_stone(pt:Vector2)->bool:
	for at in stones:
		if pt.distance_squared_to(at)<9.:return true
	return false

func rock_at(pt:Vector2,size:float,squash:float,turn:float,list:Array,sink:float=.18)->void:
	var xf:=Transform3D(Basis(Vector3.UP,turn).scaled(Vector3(size,size*squash,size)),Vector3(pt.x,floor_at(pt.x,pt.y)-sink*size,pt.y))
	list.append(xf)
	# Uniform spheres keep Jolt happy; lower rocks sit deeper instead of squashing.
	solid(shapes[4],Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*size*lerpf(.72,1.,squash)),Vector3(pt.x,xf.origin.y+.36*size*squash,pt.y)))
	var key:=Vector2i(floori(pt.x/8),floori(pt.y/8))
	if !cells.has(key):cells[key]=[]
	cells[key].append(Vector3(pt.x,1.2*size,pt.y))
	if beyond(pt.x,pt.y)<=0.:cover.append(Vector3(pt.x,4,pt.y))

# Tors and field walls are placed first. Plants grow around them.
func dress_stone()->void:
	var dice:=RandomNumberGenerator.new()
	dice.seed=4177+map*53
	var list:=[]
	for at in (plan.places(FieldPlan.TORS) if plan else TORS):
		if beyond(at.x,at.y)>-9. or (plan and (trail(at.x,at.y)<4. or near_hut(at,8.))):continue
		rock_at(at,dice.randf_range(2.1,2.7),1.15,dice.randf()*TAU,list)
		stones.append(at)
		for i in 5:
			var pt:Vector2=at+Vector2.from_angle(i*TAU/5.+dice.randf()*.7)*dice.randf_range(2.3,4.1)
			if trail(pt.x,pt.y)<2.2:continue
			rock_at(pt,dice.randf_range(.8,1.75),dice.randf_range(.75,1.1),dice.randf()*TAU,list)
			stones.append(pt)
	if visual:vegetation.append(F.group(trees,plants.meshes[4],list))
	list=[]
	for w in (FieldPlan.WALLS.map(func(v):return [plan.at(v[0]),v[1],v[2]]) if plan else WALLS):
		var ray:=Vector2.from_angle(w[1])
		var n:=int(w[2]/.92)
		for i in n:
			var pt:Vector2=w[0]+ray*(i-.5*(n-1))*.92
			if trail(pt.x,pt.y)<1.5:continue
			stones.append(pt)
			var y:=floor_at(pt.x,pt.y)
			# Broken ends and a sagging top read as an old wall.
			var courses:=1 if i==0 or i==n-1 else 2 if dice.randf()<.3 else 3
			for c in courses:
				var where:=Vector3(pt.x,y-.12+.37*c,pt.y)+Vector3(ray.x,0,ray.y)*dice.randf_range(-.16,.16)
				list.append(Transform3D(Basis(Vector3.UP,-w[1]+dice.randf_range(-.14,.14)+PI*(dice.randi()%2)).scaled(Vector3(.50,.46,.40)*dice.randf_range(.92,1.14)),where))
			var box:=BoxShape3D.new()
			var high:=.42*courses
			box.size=Vector3(.94,high+.5,.66)
			solid(box,Transform3D(Basis(Vector3.UP,-w[1]),Vector3(pt.x,y+high*.5-.25,pt.y)))
			var key:=Vector2i(floori(pt.x/8),floori(pt.y/8))
			if !cells.has(key):cells[key]=[]
			cells[key].append(Vector3(pt.x,.6,pt.y))
			if i%2==0:cover.append(Vector3(pt.x,4,pt.y))
	if visual:vegetation.append(F.group(trees,plants.meshes[4],list))

# A fire lookout on the ridge is the landmark to steer by. The cab is out of reach.
func lookout()->void:
	landmarks.append(TOWER)
	var y:=floor_at(TOWER.x,TOWER.y)
	var origin:=Vector3(TOWER.x,y,TOWER.y)
	var f=F.new()
	var timber:=Color("6a563f")
	for sx in [-1.,1.]:
		for sz in [-1.,1.]:
			var post:=CylinderShape3D.new()
			post.radius=.17;post.height=12.
			solid(post,Transform3D(Basis.IDENTITY,origin+Vector3(sx*1.9,5.6,sz*1.9)))
			if visual:f.rod(Vector3(sx*2.1,-.6,sz*2.1),Vector3(sx*1.6,11.6,sz*1.6),.27,timber)
	if !visual:return
	for j in 4:
		var lo:=.7+j*2.7
		var hi:=lo+2.5
		var a:=2.1-.5*lo/12.
		var b:=2.1-.5*hi/12.
		for k in 4:
			var turn:=Basis(Vector3.UP,k*PI*.5)
			f.rod(turn*Vector3(-a,lo,a),turn*Vector3(b,hi,b),.10,timber.darkened(.1))
			f.rod(turn*Vector3(a,lo,a),turn*Vector3(-b,hi,b),.10,timber.darkened(.16))
			f.rod(turn*Vector3(-b,hi,b),turn*Vector3(b,hi,b),.13,timber)
	f.add("box",Vector3(0,11.7,0),Vector3(4.7,.2,4.7),timber.darkened(.2))
	for k in 4:
		var turn:=Basis(Vector3.UP,k*PI*.5)
		f.add("box",turn*Vector3(0,12.3,1.5),Vector3(3.1,1.1,.12),Color("745d42"),turn)
		f.rod(turn*Vector3(1.5,11.8,1.5),turn*Vector3(1.5,14.1,1.5),.15,timber)
		f.rod(turn*Vector3(-2.3,12.7,2.3),turn*Vector3(2.3,12.7,2.3),.07,timber)
		f.rod(turn*Vector3(2.3,11.7,2.3),turn*Vector3(2.3,12.7,2.3),.09,timber)
	f.add("cone",Vector3(0,14.75,0),Vector3(5.4,1.5,5.4),Color("4a4036"))
	F.instance(base,f.bake(F.siding()),origin).gi_mode=GeometryInstance3D.GI_MODE_STATIC

# Coarse mountains and simple conifers carry the view on past the detailed ground.
func horizon()->void:
	var step:=12.
	var inner:=HALF*spacing
	var n:=ceili((radius+400.)/step)
	var side:=2*n+1
	var rows:=[]
	rows.resize(side)
	await share(side,func(j:int)->void:
		var row:=PackedVector3Array()
		row.resize(side)
		for i in side:
			var x:=(i-n)*step
			var z:=(j-n)*step
			var reach:=maxf(absf(x),absf(z))
			row[i]=Vector3(x,height(x,z)-(.4 if reach<=inner else 0.)-(2. if reach<inner else 0.),z) if reach>=inner-step else Vector3(x,-60,z)
		rows[j]=row,.50,.56)
	var vs:=PackedVector3Array()
	for row in rows:vs.append_array(row)
	var ns:=PackedVector3Array()
	ns.resize(vs.size())
	ns.fill(Vector3.UP)
	for j in range(1,side-1):
		for i in range(1,side-1):
			var c:=j*side+i
			if maxf(absf(vs[c].x),absf(vs[c].z))<inner:continue
			ns[c]=Vector3(height(vs[c].x-step,vs[c].z)-height(vs[c].x+step,vs[c].z),2.*step,height(vs[c].x,vs[c].z-step)-height(vs[c].x,vs[c].z+step)).normalized()
	for quarter in 4:
		var tri:=PackedInt32Array()
		for j in side-1:
			for i in side-1:
				var c:=j*side+i
				var mid:=Vector2(vs[c].x+step*.5,vs[c].z+step*.5)
				if maxf(absf(mid.x),absf(mid.y))<inner-step or int(mid.x>0)+2*int(mid.y>0)!=quarter:continue
				tri.append_array(PackedInt32Array([c,c+1,c+side,c+1,c+side+1,c+side]))
		var arrays:=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[0]=vs;arrays[1]=ns;arrays[Mesh.ARRAY_INDEX]=tri
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mesh.surface_set_material(0,land)
		F.instance(base,mesh).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var parts:=[]
	parts.resize(24)
	var each:=int(620.*radius/128.)
	await share(24,func(part:int)->void:
		var dice:=RandomNumberGenerator.new()
		dice.seed=map*77+part*911+5
		var data:=PackedFloat32Array()
		for i in each:
			# More of them close in, where gaps would show.
			var d:=27.+330.*pow(dice.randf(),1.35)
			var at:=edge((part+dice.randf())*TAU/24.,d)
			var x:=at.x
			var z:=at.y
			var bunch:=sin(x*.041+z*.022)*cos(z*.037-x*.013)
			if dice.randf()>.66+.5*bunch:continue
			var size:=dice.randf_range(.72,1.34)
			F.pack(data,Transform3D(Basis(Vector3.UP,dice.randf()*TAU).scaled(Vector3(size*1.1,size,size*1.1)),Vector3(x,height(x,z)-.8,z)))
		parts[part]=data,.56,.62)
	for data in parts:F.bulk(trees,plants.meshes[12],data,false)

func set_shadows(enabled:bool)->void:
	for obj in vegetation:obj.cast_shadow=1 if enabled else 0
	for obj in shades:obj.visible=enabled

func clear_at(pt:Vector2)->bool:
	var key:=Vector2i(floori(pt.x/8),floori(pt.y/8))
	for dx in range(-1,2):
		for dz in range(-1,2):
			for item in cells.get(key+Vector2i(dx,dz),[]):
				if pt.distance_squared_to(Vector2(item.x,item.z))<pow(item.y+1.18,2):return false
	if plan:
		if near_hut(pt,5.6):return false
	else:
		for l in landmarks:
			if pt.distance_to(l)<6:return false
	return water_distance(pt.x,pt.y)>3.1

# Oil lamps burn at night in the hall and in every second building. They hang in
# the same places for everyone and light the room, not the field: the lamp ends
# at the walls. The dark buildings between them stay a hiding place.
func lanterns()->void:
	var glass:=StandardMaterial3D.new()
	glass.albedo_color=Color("3a2a16");glass.roughness=.3
	glass.emission_enabled=true;glass.emission=Color("ffab52");glass.emission_energy_multiplier=0.
	var f=F.new()
	f.finish=F.STEEL
	f.lathe([Vector2(.10,.012),Vector2(.095,.045),Vector2(.065,.062),Vector2(.060,.040)],Vector2.ZERO,Color("3d403c"),14)
	f.lathe([Vector2(-.070,.045),Vector2(-.076,.064),Vector2(-.115,.064),Vector2(-.122,.05)],Vector2.ZERO,Color("3d403c"),14)
	for i in 4:
		var side:=Vector2.from_angle(i*PI*.5+.4)*.052
		f.rod(Vector3(side.x,side.y,-.07),Vector3(side.x,side.y,.066),.005,Color("3d403c"))
	var frame:Mesh=f.bake(F.fabric())
	var flame:=SphereMesh.new();flame.radius=.034;flame.height=.115;flame.radial_segments=12;flame.rings=6;flame.material=glass
	for i in plan.boxes.size()-plan.towers.size():
		if i%2 and i>0:continue
		var b:=plan.boxes[i]
		var ground:=floor_at(b.x,b.y)
		# The hall has two floors, and its upper one sits lower under a flat roof.
		for level in ([2.42,5.55] if i==0 else [2.3]):
			# A long room gets two, so that no light has to reach through a wall.
			var along:=Vector2(maxf(b.z-b.w,0.),maxf(b.w-b.z,0.))
			var spots:Array[Vector2]=[Vector2.ZERO]
			if along.length()>1.:
				along=along.normalized()*maxf(b.z,b.w)*.5
				spots=[along,-along]
			for at in spots:
				var hook:=Node3D.new();hook.position=Vector3(b.x+at.x,ground+level,b.y+at.y)
				base.add_child(hook)
				F.instance(hook,frame).rotation.x=-PI*.5
				var spark:=F.instance(hook,flame)
				spark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var cord:=CylinderMesh.new();cord.top_radius=.005;cord.bottom_radius=.005;cord.radial_segments=5;cord.rings=0
				cord.height=(.55 if i==0 else (3.5 if i>=FieldPlan.FARM else 2.75)+minf(b.z,b.w)*.72-level)
				var line:=StandardMaterial3D.new();line.albedo_color=Color("2b2620");cord.material=line
				F.instance(hook,cord,Vector3.UP*(.10+cord.height*.5))
				var glow:=OmniLight3D.new()
				glow.light_color=Color("ffc689");glow.omni_range=minf(minf(b.z,b.w)+1.1,6.5);glow.omni_attenuation=1.1
				glow.light_specular=.25;glow.light_volumetric_fog_energy=0.;glow.light_energy=0.;glow.visible=false
				glow.position.y=-.05;glow.add_to_group("lantern");glow.set_meta("flame",glass)
				hook.add_child(glow)

# A random place to arrive, well inside the edge.
func anywhere()->Vector2:
	if !plan:return Vector2.from_angle(rng.randf()*TAU)*sqrt(rng.randf_range(.02,.69))*radius
	for i in 40:
		var pt:=Vector2(rng.randf_range(-.92,.92),rng.randf_range(-.56,.56))*radius
		if pt.length()>7. and beyond(pt.x,pt.y)<-7.:return pt
	return Vector2(8.,0.)
func spawn_point(side:int,others:Dictionary)->Vector3:
	var best:float=-INF
	var spot:=Vector2.ZERO
	for i in 240:
		var pt:=anywhere()
		if side and pt.x*(1 if side==2 else -1)<radius*.26:continue
		if !clear_at(pt):continue
		var d:=65.0
		var nearest:=INF
		var enemy:=INF
		var near:Array=[]
		for p in others.values():
			if !p.alive() or p.life<=0:continue
			var gap:=pt.distance_to(Vector2(p.position.x,p.position.z))
			nearest=minf(nearest,gap)
			if side==0 or p.team!=side:
				d=minf(d,gap);enemy=minf(enemy,gap)
				if gap<130.:near.append(p.position)
			elif gap>8. and gap<34.:d+=2.
		if nearest<3:continue
		d+=minf(nearest,12)*.7
		d+=rng.randf()*8
		# On open farmland, arrive among trees, flowers or houses.
		if plan:d+=22.*maxf(smoothstep(.05,.5,plan.trees(pt)),maxf(blossom(pt),float(near_hut(pt,10.))))
		# A larger field must not strand people. Prefer a short stalk to the
		# nearest rival, without a clear view of anyone on arrival.
		if enemy<INF:d-=clampf((enemy-95.)*.35,0.,34.)
		# Avoid spawning directly into a wall of foliage or rocks.
		if clear_at(pt-pt.normalized()*3.4):d+=6.0
		if clear_at(pt-pt.normalized()*7.0):d+=3.0
		if d<=best:continue
		for eye in near:
			if open_view(pt,eye):d-=9.
		if d>best:
			spot=pt;best=d
	if best==-INF:
		# Crowded or unlucky draws still land on clear ground, on the right side.
		for i in 2000:
			var pt:=anywhere()
			if (side and pt.x*(1 if side==2 else -1)<radius*.1) or !clear_at(pt):continue
			spot=pt
			break
	return Vector3(spot.x,floor_at(spot.x,spot.y)+.22,spot.y)

# True when no rise in the ground hides one standing hunter from another.
func open_view(pt:Vector2,eye:Vector3)->bool:
	var a:=Vector3(pt.x,floor_at(pt.x,pt.y)+1.6,pt.y)
	var b:=eye+Vector3.UP*1.6
	var n:=clampi(int(a.distance_to(b)/5.),2,24)
	for i in range(1,n):
		var p:=a.lerp(b,float(i)/n)
		if floor_at(p.x,p.z)>p.y:return false
	return true

func landmark(point:Vector2)->void:
	landmarks.append(point)
	var origin:=Vector3(point.x,floor_at(point.x,point.y),point.y)
	var f=F.new()
	var blocks:=[[Vector3(-3,1.3,0),Vector3(.27,3.8,5)],[Vector3(3,1.3,0),Vector3(.27,3.8,5)],[Vector3(0,1.3,-2.5),Vector3(6,3.8,.24)],[Vector3(1.9,1.3,2.5),Vector3(2.23,3.8,.22)],[Vector3(-2,1.3,2.5),Vector3(2,3.8,.23)],[Vector3(0,3.26,0),Vector3(6.7,.25,5.84)]]
	for box in blocks:
		var shape:=BoxShape3D.new()
		shape.size=box[1]
		solid(shape,Transform3D(Basis.IDENTITY,origin+box[0]))
		if visual:f.add("box",box[0],box[1],Color("6b5439") if box[0].y<3 else Color("473a30"))
	if visual:
		for i in 15:
			var z:=i*.35-2.47
			for side in [-1,1]:f.add("box",Vector3(side*3.15,1.3,z),Vector3(.056,3.72,.325),Color("745d42").darkened(rng.randf()*.27))
		for i in 22:f.add("box",Vector3(-3.2+i*.3,3.41,0),Vector3(.065,.11,5.86),Color("574639"))
		f.add("box",Vector3(-1.9,3.83,-1),Vector3(.63,1.6,.61),Color("675141"))
		F.instance(base,f.bake(F.siding()),origin).gi_mode=GeometryInstance3D.GI_MODE_STATIC

# Rasterise only once. R8 contact and canopy fields do not participate in collision or spawning.
func bake_shade()->void:
	shade_size=2.*(radius+5.)
	var contact:=PackedByteArray()
	contact.resize(ATLAS*ATLAS)
	var crowns:=contact.duplicate()
	for pt in cover:
		var center:=(Vector2(pt.x,pt.z)/shade_size+Vector2(.5,.5))*ATLAS
		var r:=1.72 if pt.y<3. else 1.36
		stamp(contact,center,r*ATLAS/shade_size)
		if pt.y<3.:stamp(crowns,center,(3.8 if pt.y==0. else 2.62)*ATLAS/shade_size)
	# Cabins on the round maps have no floor. Keep the snow off the ground inside.
	if winter and !plan:
		for hut in landmarks_ahead():stamp(crowns,(hut/shade_size+Vector2(.5,.5))*ATLAS,5.4*ATLAS/shade_size)
	occlusion=Image.create_from_data(ATLAS,ATLAS,false,Image.FORMAT_R8,contact)
	canopy=Image.create_from_data(ATLAS,ATLAS,false,Image.FORMAT_R8,crowns)
	occlusion.generate_mipmaps()
	canopy.generate_mipmaps()
	var shade_map:=ImageTexture.create_from_image(canopy)
	for mat in [land,plants.grass]:
		mat.set_shader_parameter("tree_cover",shade_map)
		mat.set_shader_parameter("forest_span",shade_size)
		mat.set_shader_parameter("lush",.62 if plan else 0.)
	land.set_shader_parameter("footprints",ImageTexture.create_from_image(occlusion))
	land.set_shader_parameter("footprint_span",shade_size)

func landmarks_ahead()->Array:return CABINS.filter(func(p):return p.length()<radius-6.)
# How closely the crowns stand overhead, 0 to 1.
func sheltered(x:float,z:float)->float:
	if !canopy:return 0.
	return canopy.get_pixel(clampi(int((x/shade_size+.5)*ATLAS),0,ATLAS-1),clampi(int((z/shade_size+.5)*ATLAS),0,ATLAS-1)).r

func stamp(img:PackedByteArray,center:Vector2,r:float)->void:
	var bound:=ceili(r)
	for y in range(maxi(0,int(center.y)-bound),mini(ATLAS,int(center.y)+bound+1)):
		var sq:=(y+.5-center.y)*(y+.5-center.y)
		for x in range(maxi(0,int(center.x)-bound),mini(ATLAS,int(center.x)+bound+1)):
			var weight:=1.-(sq+(x+.5-center.x)*(x+.5-center.x))/(r*r)
			if weight>0.:img[y*ATLAS+x]=maxi(img[y*ATLAS+x],int(weight*weight*255.))

func overhead(eye:Vector3,light:Vector3)->float:
	var off:=light*minf(14.,4.4/maxf(.1,light.y))
	var uv:=(Vector2(eye.x+off.x,eye.z+off.z)/shade_size+Vector2(.5,.5))*ATLAS
	return canopy.get_pixel(clampi(int(uv.x),0,ATLAS-1),clampi(int(uv.y),0,ATLAS-1)).r

func atmosphere(p:Vector3,weather:int,dt:float=0.)->void:
	plants.react(p)
	fauna.display(dt,int(weather==2 and !winter))
	var cam:=get_viewport().get_camera_3d()
	var bucks:=fauna.shadows(cam.global_position if cam else p)
	land.set_shader_parameter("buck_a",bucks[0])
	land.set_shader_parameter("buck_b",bucks[1])
	land.set_shader_parameter("walker",p)
	var wet:=int(weather==2 and !winter)
	if rain_state!=wet:
		rain_state=wet
		plants.climate(wet==1)
		F.weather("rain",float(wet))
		F.weather("motion",plants.wind)
		var suits=preload("res://scripts/world/ghillie.gd")
		suits.weather("rain",float(wet))
		suits.weather("motion",plants.wind)
		land.set_shader_parameter("rain",float(wet))
		water.set_shader_parameter("rain",float(wet))

func debris(key:Vector2i)->void:
	var rng_local:=RandomNumberGenerator.new()
	rng_local.seed=991119+key.x*1233+key.y+map*731
	var group:=[]
	for j in 92:
		var x:float=(key.x+rng_local.randf())*TILE
		var z:float=(key.y+rng_local.randf())*TILE
		if water_distance(x,z)<0 or near_hut(Vector2(x,z),3.7 if !plan else 3.5) or beyond(x,z)>2.:continue
		var size:=rng_local.randf_range(.38,1.32)
		var up:=Vector3(floor_at(x-.32,z)-floor_at(x+.32,z),.64,floor_at(x,z-.32)-floor_at(x,z+.32)).normalized()
		var rot:=Basis(Quaternion(Vector3.UP,up))*Basis(Vector3.UP,rng_local.randf()*TAU)
		group.append(Transform3D(rot.scaled(Vector3.ONE*size),Vector3(x,floor_at(x,z),z)))
	if !group.is_empty():
		var bits:=F.group(base,plants.meshes[9],group,false)
		bits.visibility_range_end=28.
		bits.visibility_range_end_margin=3.
		accents.append(bits)

func refresh_detail(value:float)->void:
	detail=value
	for extra in accents:extra.multimesh.visible_instance_count=roundi(extra.multimesh.instance_count*clampf((detail-.45)/.8,0,1))

# Runs on worker threads: read shared data, return packed transforms.
func sow(key:Vector2i)->Array:
	var random:=RandomNumberGenerator.new()
	random.seed=65478+key.x*163+key.y+map*4495
	var cover_data:=PackedFloat32Array()
	var understory:=PackedFloat32Array()
	var brambles:=PackedFloat32Array()
	var blooms:=PackedFloat32Array()
	var extra:=PackedFloat32Array()
	var golds:=PackedFloat32Array()
	var tip_height:=tip_top
	var count:=0
	var tall:=0
	var total:=0.
	for j in CLUMPS:
		var x:float=(key.x+random.randf())*TILE
		var z:float=(key.y+random.randf())*TILE
		var pt:=Vector2(x,z)
		var dist:=pt.length()
		var out:=beyond(x,z)
		if out>2.6:continue
		var h:=floor_at(x,z)
		var bank:=water_distance(x,z)
		if bank<.9 and h<shore(x,z).y-.10:continue
		if plan and near_hut(pt,3.42):continue
		var path:=trail(x,z)
		var clusters:=.5+.25*sin(.48*x+.36*z)+.25*cos(.71*z-.17*x)
		var amount:=lerpf(.06,1.0,smoothstep(.65,2.32,path+.35*clusters))
		if near_hut(pt,4.8):amount*=.10
		elif dist<4.3 and !plan:amount*=.42+.58*smoothstep(1.5,4.3,dist)
		# Shorter growth along the border keeps the line in view.
		if out>-1.8:amount*=lerpf(1.,.34,smoothstep(-1.8,-.3,out))
		var drowned:=out>0. and fall_foot(pt)
		var length:=clampf(.96+clusters*.49+.09*cos(x*.23+z*.15)+random.randf_range(-.16,.18),.79,1.56)*amount
		if bank<2.3:length=minf(1.65,length*1.23)
		var pos:=Vector3(x,h,z)
		var turn:=Basis(Vector3.UP,random.randf()*TAU)
		# Flowers take the place of grass, at the same height.
		var gold:=plan!=null and path>1.2 and chart_at(x,z).a>random.randf()*.96+.02
		if gold:
			if j%2==0:F.pack(golds,Transform3D(turn.scaled(Vector3(1.12,length*1.04,1.12)),pos))
			elif j%4==1:F.pack(cover_data,Transform3D(turn.scaled(Vector3(1,length*.8,1)),pos))
		elif !drowned:F.pack(cover_data,Transform3D(turn.scaled(Vector3(1,length,1)),pos))
		if out<=0.:
			count+=1
			total+=tip_height*length
			if tip_height*length>=1:tall+=1
		# Keep the random stream as it was: only skip placing the plant.
		if drowned or gold:continue
		if j%7==0 and path>1.05:
			F.pack(extra,Transform3D(turn.scaled(Vector3(1.19,.31+.13*clusters,1.19)),pos))
		# Cosmetic batches use the same existing clumps and never advance
		# the random stream that fixes terrain, trunks, paths or tall cover.
		if j%13==0 and amount>.69 and (clusters>.57 or bank<3.5):
			var size:=.72+.38*clusters+.16*sin(x*4.+z)
			F.pack(brambles,Transform3D(turn.scaled(Vector3.ONE*size),pos))
		if j%29==0 and amount>.25 and (clusters<.47 or bank<3.1):
			F.pack(understory,Transform3D(turn.scaled(Vector3.ONE*(.81+clusters)),pos))
		if j%18==0 and amount>.16 and path<4.1:
			F.pack(blooms,Transform3D(turn.scaled(Vector3.ONE*(.6+clusters*.52)),pos))
	return [cover_data,extra,brambles,understory,blooms,count,tall,total,golds]

func plant_grass(key:Vector2i,data:Array)->void:
	grass_count+=data[5];tall_count+=data[6];height_sum+=data[7]
	if !data[8].is_empty():
		var field:=F.bulk(base,plants.meshes[13],data[8],false)
		field.lod_bias=.8
	if data[0].is_empty():return
	# Snow covers the leaf litter and the small flowers.
	if !winter:debris(key)
	var batch:=F.bulk(base,plants.meshes[6],data[0],false)
	batch.lod_bias=.8
	tips[key]=batch
	if !data[1].is_empty():
		var short_grass:=F.bulk(batch,plants.meshes[6],data[1],false)
		short_grass.lod_bias=.65
		short_grass.visibility_range_end=51
		accents.append(short_grass)
	if !data[2].is_empty():
		var brush:=F.bulk(batch,plants.meshes[10],data[2],false)
		brush.visibility_range_end=64
		brush.visibility_range_end_margin=4.
	if !data[3].is_empty():
		var ferns:=F.bulk(batch,plants.meshes[7],data[3],false)
		ferns.visibility_range_end=67
	if !data[4].is_empty() and !winter:
		var flowers:=F.bulk(batch,plants.meshes[8],data[4],false)
		flowers.visibility_range_end=46
