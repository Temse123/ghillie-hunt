extends SceneTree
# Room codes over the real internet, without the game: one pretend host and one
# pretend guest on this PC find each other through the real message board and
# address servers, and a real ENet connection is made with what they learned.
# Needs internet access, takes about 15 seconds and prints no addresses.
const Room=preload("res://scripts/networking/room.gd")
class Fake extends Node:
	var is_host:=true
	var port:=29846
	var net:ENetMultiplayerPeer
	var active:=true
	var parting=null
	func local_ip()->String:
		for ip in IP.get_local_addresses():
			if ip.begins_with("192.168.") or ip.begins_with("10."):return ip
		return "127.0.0.1"
var bad:=0
func check(ok:bool,label:String)->void:
	if ok:print("ok   ",label)
	else:bad+=1;print("FAIL ",label)
func _initialize()->void:run.call_deferred()
func until(test:Callable,ms:int)->bool:
	var limit:=Time.get_ticks_msec()+ms
	while !test.call():
		if Time.get_ticks_msec()>limit:return false
		await process_frame
	return true
func run()->void:
	var h:=Room.new();var g:=Room.new()
	var fh:=Fake.new();var fg:=Fake.new();fg.is_host=false
	root.add_child(fh);root.add_child(fg);h.session=fh;g.session=fg
	root.add_child(h);root.add_child(g)
	var t:=Time.get_ticks_msec()
	await h.probe(fh.port)
	check(!h.outside.is_empty(),"address servers answer in %d ms"%(Time.get_ticks_msec()-t))
	if !h.outside.is_empty():print("     same port outside: ",h.outside[1]==fh.port,", strict router: ",h.strict)
	fh.net=ENetMultiplayerPeer.new()
	check(fh.net.create_server(fh.port,16,4)==OK,"room opened")
	h.host()
	t=Time.get_ticks_msec()
	check(await until(func():return h.state=="ready",15000),"message board ready in %d ms %s"%[Time.get_ticks_msec()-t,h.why])
	var got:=[]
	g.found.connect(func(w,p):got.append([w,p]))
	g.missed.connect(func(w):print("     ",w);got.append([]))
	t=Time.get_ticks_msec()
	g.seek(h.code)
	check(await until(func():return !got.is_empty(),16000) and !got[0].is_empty(),"the guest hears from the host in %d ms"%(Time.get_ticks_msec()-t))
	check(h.punching.size()>0,"the host sends towards the guest")
	if !got.is_empty() and !got[0].is_empty():
		var i:=0
		for w in got[0][0]:
			var kind:="inside the home network" if Room.private(w[0]) else "through the router and back"
			var c:=ENetMultiplayerPeer.new()
			c.create_client(w[0],w[1],4,0,0,got[0][1])
			var limit:=Time.get_ticks_msec()+5000
			while c.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTING and Time.get_ticks_msec()<limit:
				c.poll();fh.net.poll();await process_frame
			print("     way ",i+1," (",kind,"): ","connected" if c.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED else "no connection")
			c.close();i+=1
	# A wrong code must say so, not hang.
	got.clear();g.close();t=Time.get_ticks_msec()
	g.seek(Room.invent())
	check(await until(func():return !got.is_empty(),16000) and got[0].is_empty(),"a wrong code is turned away in %d ms"%(Time.get_ticks_msec()-t))
	h.close();g.close();fh.net.close()
	print("BOARD ",bad," failed");quit(mini(bad,1))
