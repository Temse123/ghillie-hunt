extends RefCounted
# Damped springs, solved exactly for any time step, so motion is the same at 60,
# 144 and 240 frames a second and never blows up after a long frame.
#
#   x'' = -w^2 (x - goal) - 2 z w x'
#
# `w` is the stiffness in radians a second and `z` the damping: 1 arrives as fast
# as it can without passing the goal, below 1 passes it and swings back, above 1
# creeps in. A moving goal is taken to travel in a straight line within a frame,
# which keeps the trail behind it independent of the frame rate. `held` says that
# the goal has jumped instead and stood at its new value for the whole frame.

class Damped extends RefCounted:
	# How offset and speed after `dt` follow from those before: x=a.x*x+a.y*v, v=a.z*x+a.w*v.
	static func carry(w:float,z:float,dt:float)->Vector4:
		if w<=0. or dt<=0.:return Vector4(1.,maxf(dt,0.),0.,1.)
		if absf(z-1.)<.0005:
			var fade:=exp(-w*dt)
			return Vector4((1.+w*dt)*fade,dt*fade,-w*w*dt*fade,(1.-w*dt)*fade)
		if z<1.:
			var wd:=w*sqrt(1.-z*z)
			var fade:=exp(-z*w*dt)
			var c:=cos(wd*dt)*fade
			var s:=sin(wd*dt)*fade/wd
			return Vector4(c+z*w*s,s,-w*w*s,c-z*w*s)
		var root:=w*sqrt(z*z-1.)
		var slow:=-z*w+root
		var fast:=-z*w-root
		var a:=exp(slow*dt)
		var b:=exp(fast*dt)
		var k:=1./(slow-fast)
		return Vector4((slow*b-fast*a)*k,(a-b)*k,slow*fast*(b-a)*k,(slow*a-fast*b)*k)

# The speed that throws a resting spring `peak` away from its goal.
static func shove(peak:float,w:float,z:float)->float:
	if z>=1.:
		var gap:=sqrt(z*z-1.)
		if gap<.02:return peak*w*exp(1.)
		var slow:=w*(z-gap)
		var fast:=w*(z+gap)
		var top:=log(fast/slow)/(fast-slow)
		return peak*(fast-slow)/(exp(-slow*top)-exp(-fast*top))
	var root:=sqrt(1.-z*z)
	return peak*w*exp(z/root*atan2(root,z))

# A smooth ceiling: small values pass unchanged, large ones close in on `most`.
static func soft(v:float,most:float)->float:
	return most*tanh(v/most)

class Line extends Damped:
	var x:=0.
	var v:=0.
	var goal:=0.
	var w:float
	var z:float
	func _init(stiff:float=12.,damp:float=1.,at:float=0.)->void:
		w=stiff;z=damp;snap(at)
	func snap(at:float)->void:
		x=at;goal=at;v=0.
	func push(speed:float)->void:v+=speed
	func to(next:float,dt:float,held:bool=false)->float:
		if dt<=0.:return x
		var pace:=0. if held else (next-goal)/dt
		var from:=next if held else goal
		var trail:=2.*z/w*pace
		var m:=carry(w,z,dt)
		var off:=x-from+trail
		var rate:=v-pace
		x=next-trail+m.x*off+m.y*rate
		v=pace+m.z*off+m.w*rate
		goal=next
		return x

class Point extends Damped:
	var x:=Vector3.ZERO
	var v:=Vector3.ZERO
	var goal:=Vector3.ZERO
	var w:float
	var z:float
	func _init(stiff:float=12.,damp:float=1.,at:Vector3=Vector3.ZERO)->void:
		w=stiff;z=damp;snap(at)
	func snap(at:Vector3)->void:
		x=at;goal=at;v=Vector3.ZERO
	func push(speed:Vector3)->void:v+=speed
	func to(next:Vector3,dt:float,held:bool=false)->Vector3:
		if dt<=0.:return x
		var pace:=Vector3.ZERO if held else (next-goal)/dt
		var from:=next if held else goal
		var trail:=2.*z/w*pace
		var m:=carry(w,z,dt)
		var off:=x-from+trail
		var rate:=v-pace
		x=next-trail+m.x*off+m.y*rate
		v=pace+m.z*off+m.w*rate
		goal=next
		return x

# Follows a heading the short way round and keeps count of whole turns.
class Angle extends Line:
	func to(next:float,dt:float,held:bool=false)->float:
		return super.to(goal+angle_difference(goal,next),dt,held)
	# How far the spring trails its goal.
	func lag()->float:return x-goal
