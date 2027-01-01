class_name Shelf
extends RefCounted
# Finished meshes by name. Any thread may look one up or put one away.
var made:Dictionary={}
var lock:=Mutex.new()

func has(key)->bool:
	lock.lock()
	var found:=made.has(key)
	lock.unlock()
	return found

func fetch(key):
	lock.lock()
	var it=made.get(key)
	lock.unlock()
	return it

# When two threads made the same thing, everybody uses the first.
func keep(key,it):
	lock.lock()
	if made.has(key):it=made[key]
	else:made[key]=it
	lock.unlock()
	return it
