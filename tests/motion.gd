extends SceneTree
const Rules=preload("res://resources/rules.gd")
const Pawn=preload("res://scenes/hunter.tscn")
func _initialize()->void:
	call_deferred("test")
func test()->void:
	var floor_body:=StaticBody3D.new()
	var col:=CollisionShape3D.new()
	col.shape=WorldBoundaryShape3D.new()
	floor_body.add_child(col)
	root.add_child(floor_body)
	var h=Pawn.instantiate()
	root.add_child(h)
	var r:=Rules.DEFAULT.duplicate();r.hopping=true
	h.deploy(Vector3(0,.08,0),r)
	h.yaw=0
	var apex:=0.0
	var hops:=0
	var slid:=false
	var max_speed:=0.0
	for i in 190:
		await physics_frame
		var b:=1
		if i==40:b+=4
		if i>86:b+=2
		var cmd:=PackedFloat32Array([i+1,1,0,1,0,0,0,b])
		h.predict(cmd,r)
		if h.sliding>0:slid=true
		if h.velocity.y>5.2:hops+=1
		apex=maxf(apex,h.position.y)
		max_speed=maxf(max_speed,Vector2(h.velocity.x,h.velocity.z).length())
		if i==110 or i==50:
			var packet=h.packet()
			var p=h.position
			h.reconcile(packet,true,r)
			assert(h.position.distance_to(p)<0.001)
	# Stance changes take time, never jump, and end where they should.
	var smooth:=true
	var spent:=[]
	for goal in [1,2,1,0,2,0]:
		var ticks:=0
		while h.posture!=float(goal) and ticks<200:
			await physics_frame
			var before:float=h.eye_height()
			h.predict(PackedFloat32Array([1000+ticks,1,0,0,0,0,goal,0]),r)
			smooth=smooth and absf(h.eye_height()-before)<.065 and absf(h.capsule.height-h.between(h.HEIGHT,h.posture))<.001
			ticks+=1
		spent.append(snappedf(ticks/60.,.01))
	print("Stance seconds: crouch, prone, kneel, stand, straight down, straight up ",spent," smooth ",smooth)
	assert(smooth and spent.min()>.25 and spent.max()<1.2)
	print("MOTION slide ",slid," apex ",apex," speed cap ",max_speed," hop impulses ",hops," endpoint ",h.position)
	quit(0 if slid and hops>=3 and apex>.63 and max_speed<=9.11 else 1)
