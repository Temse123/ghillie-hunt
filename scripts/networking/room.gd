class_name HuntRoom
extends Node
# Lets friends join with a short code instead of an address, without opening a
# port by hand. Both PCs learn how the internet sees them, tell each other through
# a message board, and then send to each other at the same moment, so that both
# routers take it for an answer. The match itself never passes the board.
#
# The board is the public service ntfy.sh. It is asked not to keep anything, and
# all it sees are sealed messages: only someone with the code can read them.
signal changed
# Where the host can be reached, best first, each [ip,port].
signal found(ways:Array,local_port:int)
signal missed(why:String)
const R=preload("res://resources/rules.gd")
# No letters or digits that are easily mixed up.
const LETTERS="ABCDEFGHJKMNPQRSTUVWXYZ23456789"
const LENGTH=8
const ROUNDS=4000
# Seconds to wait for the message board, and then for the host to answer.
const REACH=12.
const WAIT=8.
static var board:="https://ntfy.sh"
static var mirrors:=[["stun.l.google.com",19302],["stun.cloudflare.com",3478]]
# off, trying, ready or failed for a host. A guest is done once it has met the host.
var state:String="off"
var why:String=""
var code:String=""
# This router gives every destination another port, so a direct connection from
# outside only works once a port is open.
var strict:bool=false
var outside:Array=[]
var anchor:Array=[]
var local_port:int=0
var session
var router
var topic:String=""
var lock:PackedByteArray
var seal_key:PackedByteArray
var stream:HTTPClient
var asked:bool=false
var listening:bool=false
var pending:PackedByteArray
var quiet:float=0
var pause:float=0
var tries:int=0
var hunting:bool=false
var hunt_time:float=0
var knock_time:float=0
var wait:float=0
var nonce:String=""
var seen:Dictionary={}
var punching:Dictionary={}
var beat:float=0
var run:int=0
var probing:bool=false
# The code of the rooms this PC opens. It stays the same while the game runs.
var own:String=""

static func tidy(text:String)->String:
	var clean:=""
	for c in text.to_upper():
		if LETTERS.contains(c):clean+=c
		elif !(c in [" ","-"]):return ""
	return clean if clean.length()==LENGTH else ""
static func pretty(text:String)->String:return text.left(4)+"-"+text.substr(4)

static func invent()->String:
	var made:=""
	var crypto:=Crypto.new()
	while made.length()<LENGTH:
		var b:=crypto.generate_random_bytes(1)[0]
		# 248 is the largest multiple of 31 in a byte, so every letter is as likely.
		if b<248:made+=LETTERS[b%LETTERS.length()]
	return made

static func digest(key:PackedByteArray,data:PackedByteArray)->PackedByteArray:
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256,key,data)
func use_code(text:String)->void:
	code=text
	# Slow on purpose, so nobody can try out codes quickly.
	var key:=("ghillie-hunt/"+code).sha256_buffer()
	for i in ROUNDS:
		var h:=HashingContext.new()
		h.start(HashingContext.HASH_SHA256);h.update(key);key=h.finish()
	topic="gh"+digest(key,"topic".to_utf8_buffer()).hex_encode().left(30)
	lock=digest(key,"lock".to_utf8_buffer());seal_key=digest(key,"seal".to_utf8_buffer())

func seal(info:Dictionary)->String:
	var text:=JSON.stringify(info).to_utf8_buffer()
	var extra:=16-text.size()%16
	for i in extra:text.append(extra)
	var iv:=Crypto.new().generate_random_bytes(16)
	var aes:=AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT,lock,iv)
	var body:=iv+aes.update(text)
	aes.finish()
	return Marshalls.raw_to_base64(body+digest(seal_key,body))
func unseal(text:String)->Dictionary:
	if text.length()<88 or text.length()>1400:return {}
	var raw:=Marshalls.base64_to_raw(text)
	if raw.size()<64 or raw.size()%16!=0:return {}
	var body:=raw.slice(0,-32)
	if !Crypto.new().constant_time_compare(digest(seal_key,body),raw.slice(-32)):return {}
	var aes:=AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT,lock,body.slice(0,16))
	var open:=aes.update(body.slice(16))
	aes.finish()
	var extra:=open[-1]
	if extra<1 or extra>16:return {}
	var info=JSON.parse_string(open.slice(0,-extra).get_string_from_utf8())
	return info if info is Dictionary else {}

# --- How the internet sees this PC ---------------------------------------

static func question(id:PackedByteArray,answer:=true)->PackedByteArray:
	# RFC 8489: a binding request, or an indication that wants no answer.
	return PackedByteArray([0,1 if answer else 0x11,0,0,0x21,0x12,0xa4,0x42])+id
static func reply(data:PackedByteArray,id:PackedByteArray)->Array:
	if data.size()<20 or data[0]!=1 or data[1]!=1 or data.slice(8,20)!=id:return []
	var at:=20
	while at+4<=data.size():
		var kind:=data[at]<<8|data[at+1]
		var size:=data[at+2]<<8|data[at+3]
		if at+4+size>data.size():break
		if kind in [1,0x20] and size==8 and data[at+5]==1:
			var mask:=PackedByteArray([0x21,0x12,0xa4,0x42]) if kind==0x20 else PackedByteArray([0,0,0,0])
			var port:=(data[at+6]^mask[0])<<8|(data[at+7]^mask[1])
			var ip:=PackedStringArray()
			for i in 4:ip.append(str(data[at+8+i]^mask[i]))
			return [".".join(ip),port]
		at+=4+size+(4-size%4)%4
	return []
func lookup(host:String)->String:
	if host.is_valid_ip_address():return host
	var q:=IP.resolve_hostname_queue_item(host,IP.TYPE_IPV4)
	if q==IP.RESOLVER_INVALID_ID:return ""
	var limit:=Time.get_ticks_msec()+1500
	while IP.get_resolve_item_status(q)==IP.RESOLVER_STATUS_WAITING and Time.get_ticks_msec()<limit:await get_tree().process_frame
	var ip:=IP.get_resolve_item_address(q) if IP.get_resolve_item_status(q)==IP.RESOLVER_STATUS_DONE else ""
	IP.erase_resolve_item(q)
	return ip
# Asks from the very port the match will use, then lets go of it. The router
# keeps the way open for a while, long enough for the match to take over.
func probe(port:int)->void:
	var mine:=run
	outside=[];strict=false;local_port=port;anchor=[]
	# A room that was just closed may still hold the port for a moment.
	while session and session.parting:await get_tree().process_frame
	var ips:=[]
	for m in mirrors:
		var ip:String=await lookup(m[0])
		if mine!=run:return
		if !ip.is_empty():ips.append([ip,m[1]])
	var udp:=PacketPeerUDP.new()
	if ips.is_empty() or udp.bind(port)!=OK:return
	local_port=udp.get_local_port()
	var id:=Crypto.new().generate_random_bytes(12)
	var heard:={}
	for go in 3:
		for i in ips.size():
			if heard.has(ips[i][0]):continue
			udp.set_dest_address(ips[i][0],ips[i][1]);udp.put_packet(question(id))
		var limit:=Time.get_ticks_msec()+450
		while Time.get_ticks_msec()<limit and heard.size()<ips.size():
			while udp.get_available_packet_count()>0:
				var data:=udp.get_packet()
				var place:=reply(data,id)
				if !place.is_empty():heard[udp.get_packet_ip()]=place
			await get_tree().process_frame
			if mine!=run:udp.close();return
		if heard.size()==ips.size():break
	udp.close()
	if heard.is_empty():return
	anchor=ips[0]
	var places:=heard.values()
	outside=places[0]
	strict=places.any(func(a):return a!=places[0])

func ways()->Array:
	var list:=[]
	if router and router.state=="open" and !router.public_ip.is_empty():list.append([router.public_ip,router.public_port])
	if !outside.is_empty() and !list.has(outside):list.append(outside)
	return list

# --- Hosting and looking for a host --------------------------------------

func host()->void:
	hunting=false
	if own.is_empty():own=invent()
	use_code(own)
	set_state("trying")
	connect_board()

func seek(text:String)->void:
	close()
	var mine:=run
	use_code(text)
	hunting=true;hunt_time=0;knock_time=0;wait=0
	nonce=Crypto.new().generate_random_bytes(8).hex_encode()
	set_state("trying")
	probing=true
	await probe(0)
	if mine==run:probing=false;connect_board()

func close()->void:
	run+=1
	if stream:stream.close()
	stream=null;listening=false;hunting=false;tries=0;pause=0
	probing=false;code=""
	set_state("off")
	punching.clear();seen.clear()

func set_state(value:String,reason:="")->void:
	if state==value and why==reason:return
	state=value;why=reason;changed.emit()

func lan()->Array:
	# The router knows best which network adapter faces it.
	var ip:String=router.lan_ip if router and !router.lan_ip.is_empty() else session.local_ip()
	return [ip,session.port if session.is_host else local_port]

func say(info:Dictionary)->void:
	var h:=HTTPRequest.new()
	h.timeout=8
	add_child(h)
	h.request_completed.connect(func(_r,_c,_h,_b):h.queue_free())
	if h.request(board+"/"+topic,["Cache: no","Firebase: no"],HTTPClient.METHOD_POST,seal(info))!=OK:h.queue_free()

func connect_board()->void:
	stream=HTTPClient.new()
	asked=false;listening=false;pending=PackedByteArray();quiet=0
	var secure:=board.begins_with("https")
	var place:=board.get_slice("://",1)
	var port:=place.get_slice(":",1).to_int() if place.contains(":") else 443 if secure else 80
	if stream.connect_to_host(place.get_slice(":",0),port,TLSOptions.client() if secure else null)!=OK:lost_board()

func lost_board()->void:
	if stream:stream.close()
	stream=null;listening=false
	tries+=1
	pause=minf(60.,2.*pow(1.7,tries))
	if !hunting and tries>=2:set_state("failed","The service that matches room codes cannot be reached.")

func _process(dt:float)->void:
	if probing or state in ["off","met"]:return
	if stream==null:
		pause-=dt
		if pause<=0:connect_board()
	else:read_board(dt)
	if hunting:search(dt)
	else:tend(dt)

func read_board(dt:float)->void:
	stream.poll()
	quiet+=dt
	match stream.get_status():
		HTTPClient.STATUS_CONNECTED:
			if asked:lost_board();return
			asked=true
			if stream.request(HTTPClient.METHOD_GET,"/"+topic+"/json",["Accept: application/x-ndjson"])!=OK:lost_board()
		HTTPClient.STATUS_BODY:
			if stream.get_response_code()!=200:lost_board();return
			for i in 16:
				var chunk:=stream.read_response_body_chunk()
				if stream==null or chunk.is_empty():break
				quiet=0
				pending.append_array(chunk)
			if pending.size()>32768:lost_board();return
			while true:
				var end:=pending.find(10)
				if end<0:break
				var line:=pending.slice(0,end).get_string_from_utf8()
				pending=pending.slice(end+1)
				var note=JSON.parse_string(line)
				if note is Dictionary:take(note)
				if stream==null:return
		HTTPClient.STATUS_RESOLVING,HTTPClient.STATUS_CONNECTING,HTTPClient.STATUS_REQUESTING:
			if quiet>12:lost_board()
		_:lost_board()
	# The board says something at least every 45 seconds.
	if stream and quiet>110:lost_board()

func take(note:Dictionary)->void:
	if note.get("event")=="open":
		listening=true;tries=0
		if !hunting:set_state("ready")
		return
	if note.get("event")!="message":return
	var info:=unseal(str(note.get("message","")))
	if hunting:
		if info.get("k")=="here" and info.get("id")==nonce:answered(info)
	elif info.get("k")=="knock":knocked(info)

static func address(a)->Array:
	if !(a is Array) or a.size()!=2 or !(a[0] is String) or !(a[1] is float or a[1] is int):return []
	if !a[0].is_valid_ip_address() or a[1]<1 or a[1]>65535:return []
	return [a[0],int(a[1])]
static func private(ip:String)->bool:
	return ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("127.") or ip.begins_with("172.") and int(ip.get_slice(".",1)) in range(16,32)

func knocked(info:Dictionary)->void:
	var id:=str(info.get("id","")).left(32)
	if id.is_empty() or seen.size()>200:return
	# Asking again only repeats the answer, in case it got lost.
	var now:=Time.get_ticks_msec()
	if seen.has(id) and now-seen[id]<1500:return
	seen[id]=now
	var from:=address(info.get("out"))
	var near:=address(info.get("lan"))
	if !from.is_empty() and punching.size()<16:punching[from[0]+":"+str(from[1])]=[from,now+30000,0]
	if !near.is_empty() and private(near[0]) and same_home(from) and punching.size()<16:punching[near[0]+":"+str(near[1])]=[near,now+30000,0]
	say({"k":"here","id":id,"v":R.NET_REV,"ways":ways(),"lan":lan(),"strict":strict and (router==null or router.state!="open")})
func same_home(from:Array)->bool:
	return !from.is_empty() and !outside.is_empty() and from[0]==outside[0]

func answered(info:Dictionary)->void:
	hunting=false
	if stream:stream.close()
	stream=null
	set_state("met")
	if int(info.get("v",0))!=R.NET_REV:
		missed.emit("This room uses a different version of Ghillie Hunt. Get the same version as the host.");return
	var list:=[]
	for w in info.get("ways",[]):
		var a:=address(w)
		if !a.is_empty():list.append(a)
	var near:=address(info.get("lan"))
	# On the same home network the direct way comes first.
	var home:bool=list.any(func(a):return !outside.is_empty() and a[0]==outside[0]) or list.is_empty() or outside.is_empty()
	if !near.is_empty() and home:
		list.erase(near);list.push_front(near)
	found.emit(list.slice(0,4),local_port)

func search(dt:float)->void:
	hunt_time+=dt
	knock_time-=dt
	if listening:wait+=dt
	if listening and knock_time<=0:
		knock_time=2.5
		say({"k":"knock","id":nonce,"v":R.NET_REV,"out":outside,"lan":lan()})
	if wait>WAIT or hunt_time>REACH+WAIT or wait==0. and hunt_time>REACH:
		var heard:=wait>2.
		hunting=false;set_state("met")
		if stream:stream.close()
		stream=null
		missed.emit("No open room has this code. Check it with the host." if heard else "The service that matches room codes cannot be reached. Check your internet connection.")

# While hosting: keep the way through the router open, and meet whoever knocks.
func tend(dt:float)->void:
	if !session or !session.is_host or !session.net or !session.net.host:return
	var udp:ENetConnection=session.net.host
	beat-=dt
	if beat<=0 and !anchor.is_empty():
		beat=15.
		udp.socket_send(anchor[0],anchor[1],question(Crypto.new().generate_random_bytes(12),false))
	var now:=Time.get_ticks_msec()
	for key in punching.keys():
		var p:Array=punching[key]
		if now>p[1]:punching.erase(key);continue
		if now>=p[2]:
			p[2]=now+120
			udp.socket_send(p[0][0],p[0][1],question(PackedByteArray([0,0,0,0,0,0,0,0,0,0,0,0]),false))
