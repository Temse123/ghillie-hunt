extends SceneTree
const Mode=preload("res://scripts/game_modes/match.gd")
const R=preload("res://resources/rules.gd")
const K=preload("res://resources/kit.gd")
const Scout=preload("res://scripts/movement/avatar.gd")
func _initialize()->void:call_deferred("run")
func run()->void:
	var rules:=R.DEFAULT.duplicate()
	var host:=Mode.new(rules,{},Callable(),Callable())
	var client:=Mode.new(rules,{},Callable(),Callable())
	assert(rules.cycle==10 and host.day==6.)
	for hour in [18.,6.,18.,6.]:
		for i in 18000:
			host.tick(1./60.)
			client.advance_clock(1./60.)
		assert(absf(host.day-hour)<.00001 and host.day==client.day)
	rules.cycle=0
	host.tick(300.)
	assert(absf(host.day-6.)<.00001)
	var body:=Scout.new()
	root.add_child(body)
	for style in 3:
		body.setup(style,style,style)
		var gun=body.gun_view
		var w=K.rifles[style]
		for empty in [false,true]:
			gun.report_age=10.
			gun.animate(0.,0.)
			if empty:gun.fire()
			var prev:Vector3=gun.wrist(0)
			for i in 301:
				var t:=i/300.
				body.pose(w.reload_time/300.,0.,0.,0.,false,false,false,t)
				assert(gun.transform.is_finite() and gun.clip.transform.is_finite())
				assert(prev.distance_to(gun.wrist(0))<.03)
				prev=gun.wrist(0)
				if t>.26 and t<.67 and empty:assert(gun.bolt.position.z>0.)
				if t>.17 and t<.66:
					var relative:Transform3D=gun.clip.transform.affine_inverse()*gun.hands[0].transform
					assert(relative.origin.distance_to(gun.hold_magazine().origin-gun.MAGAZINE)<.0001)
				if gun.work>.999:
					var contact:Vector3=gun.hands[1].transform*Vector3(-.004,-.032,-.112)
					assert(contact.distance_to(gun.bolt.transform*gun.KNOB)<.0005)
			assert(gun.wrist(0).is_equal_approx(gun.hold_fore().origin))
			assert(gun.wrist(1).is_equal_approx(gun.hold_grip().origin))
			assert(gun.clip.visible and gun.clip.position.is_equal_approx(gun.MAGAZINE))
			assert(absf(gun.bolt.position.z+.125)<.0001 and absf(gun.bolt.rotation.z)<.0001)
		gun.fire()
		gun.animate(.467*w.cycle,0.)
		assert(gun.bolt.position.z>0. and gun.casing.visible)
		gun.animate(.55*w.cycle,0.)
		assert(gun.work==0. and !gun.casing.visible)
	print("PASS two 5+5 minute cycles, fixed clock, three rifles, manual and empty reloads, grip and bolt contact")
	quit()
