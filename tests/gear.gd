extends SceneTree
const Scout=preload("res://scripts/movement/avatar.gd")
func _initialize()->void:call_deferred("run")
func run()->void:
	var floor_body:=StaticBody3D.new()
	var col:=CollisionShape3D.new()
	col.shape=WorldBoundaryShape3D.new()
	floor_body.add_child(col);root.add_child(floor_body)
	var preview=Scout.new()
	root.add_child(preview)
	var count:=0
	var order:Array=preview.Tailor.K.ORDER.duplicate();order.sort()
	assert(order==range(preview.Tailor.K.NAMES.size()))
	for i in preview.Tailor.K.NAMES.size():
		for j in 3:
			preview.setup(i,j,i)
			preview.pose(.16,j,2.4,.05,false,false,false,.25)
			var rifle=preview.gun_view
			assert(rifle.barrel.mesh.get_surface_count()==2)
			assert(rifle.hands.size()==2 and rifle.hands[0].visible)
			for side in 2:
				var boots:Mesh=preview.footwear[side].mesh
				assert(boots.get_surface_count()==2)
				for point in boots.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]:
					assert(point.y>=-.091)
				assert(rifle.glove_covers[side].get_parent()==rifle.hands[side])
				assert(rifle.glove_covers[side].mesh.get_surface_count()==1)
			for part in preview.limbs:
				assert(part.mesh.get_surface_count()==2 and part.transform.is_finite())
			if j==0:
				for part in preview.limbs:
					var sides:={}
					for p in part.mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]:
						sides[Vector2i(int(p.x>0.),int(p.z>0.))]=true
					assert(sides.size()==4)
				var hood:Mesh=preview.limbs[1].mesh
				for color in hood.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
					assert(absf(color.a-Scout.F.NET)<.005)
				var veil:={}
				var crown:={}
				for point in hood.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]:
					if point.y>.174 and Vector2(point.x,point.z-.009).length()<.043:
						crown[Vector2i(int(point.x>0.),int(point.z>.009))]=true
					if point.z<-.14 and absf(point.y-.015)<.04:
						veil[roundi(point.x/.025)]=true
				assert(crown.size()==4)
				for band in range(-3,4):assert(veil.has(band))
			for side in 2:
				var at:=3+side*2
				var end:Vector3=preview.limbs[at].transform*(Vector3.DOWN*Scout.LENGTH[at]*.5)
				assert(end.distance_to(rifle.transform*rifle.wrist(side))<.0001)
			var cloth=rifle.barrel.mesh.surface_get_arrays(1)
			# Check each 10 cm section along the gun and both ends of the optic.
			var covered:={}
			var optic:={}
			for pt in cloth[Mesh.ARRAY_VERTEX]:
				var section:=floori(pt.z*10.)
				if pt.y<=-.052:
					covered[section]=true
				elif pt.y>=0.:
					assert(pt.z>=-.63 and pt.z<=.022)
					optic[section]=true
				var axis:=Vector2(pt.x,pt.y)
				if pt.z>.04 or pt.z<-.641:
					assert(axis.length()>rifle.RADIUS[j]*.76)
			for section in range(ceili((-rifle.Smith.LENGTH[j]+.2)*10.),3):
				assert(covered.has(section))
			assert(optic.has(-6) and optic.has(-4) and optic.has(-2) and optic.has(-1))
			rifle.fire()
			await process_frame
			count+=1
	var hand:Mesh=preview.gun_view.hands[0].mesh
	var prev:Mesh=preview.gun_view.barrel.mesh
	# The one-colour sets have their own gloves. The others share black ones.
	preview.setup(9,2,1)
	assert(preview.gun_view.hands[0].mesh!=hand and prev!=preview.gun_view.barrel.mesh)
	assert(preview.gun_view.wrap==1 and preview.style==9)
	preview.pose(.5,0,0,0,false,false,false,0)
	preview.position=Vector3.UP*1.6
	var holder:=Node3D.new()
	root.add_child(holder)
	var rag=preview.fall(holder,Vector3.ZERO,8)
	await physics_frame
	var sim=rag.get_child(0)
	var pelvis=sim.get_child(0)
	print("GEAR ",count," setups. physical bones ",sim.get_child_count(), " start ",pelvis.global_position," active ",pelvis.is_simulating_physics())
	for i in 170:await physics_frame
	print("end ",pelvis.global_position)
	quit(0 if pelvis.global_position.y<1 and pelvis.global_position.y>-.1 else 1)
