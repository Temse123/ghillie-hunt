class_name HuntDiscovery
extends Node
signal changed
const R=preload("res://resources/rules.gd")
const PORT=29837
const ID="GHUNT-v2"
var session
var receiver:PacketPeerUDP
var beacon:PacketPeerUDP
var found:Dictionary={}
var next:float=0

func listen()->void:
	stop()
	receiver=PacketPeerUDP.new()
	if receiver.bind(PORT,"0.0.0.0")!=OK:
		receiver=null

func stop()->void:
	if receiver:receiver.close()
	receiver=null
	found.clear()

func _process(delta:float)->void:
	next-=delta
	if session and session.active and session.is_host and session.rules.public:
		if !beacon:
			beacon=PacketPeerUDP.new()
			beacon.set_broadcast_enabled(true)
			beacon.set_dest_address("255.255.255.255",PORT)
		if next<=0:
			next=1.8
			beacon.put_packet(JSON.stringify([ID,session.port,session.rules.mode,session.rules.map,session.people.size(),int(R.winter(session.rules))]).to_utf8_buffer())
	elif beacon:
		beacon.close()
		beacon=null
	if !receiver:return
	var dirty:=false
	var now:=Time.get_ticks_msec()
	for i in mini(8,receiver.get_available_packet_count()):
		var packet:=receiver.get_packet()
		if packet.size()>96:continue
		var info=JSON.parse_string(packet.get_string_from_utf8())
		if !(info is Array) or info.size()!=6 or info[0]!=ID:continue
		if !info.slice(1).all(func(n):return (n is float or n is int) and n>=0 and n<=65535):continue
		if info[1]<1024 or info[2]>=R.MODES.size() or info[3]>=R.MAPS.size() or info[4]>16 or info[5]>1:continue
		var ip:=receiver.get_packet_ip()
		var addr:=ip+":"+str(int(info[1]))
		var title:String=R.MODES[int(info[2])]+"  /  "+R.place({"map":int(info[3]),"season":int(info[5])})
		if !found.has(addr) or found[addr].count!=info[4] or found[addr].title!=title:dirty=true
		found[addr]={"ip":ip,"title":title,"port":int(info[1]),"count":int(info[4]),"seen":now}
	for addr in found.keys():
		if now-found[addr].seen>6500:
			found.erase(addr)
			dirty=true
	if dirty:changed.emit()
