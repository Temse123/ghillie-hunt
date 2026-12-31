class_name HuntRouter
extends Node
# Asks the home router to forward the match port while hosting. It tries UPnP,
# then PCP and NAT-PMP. Only this home network is contacted.
# Router calls block, so they run on one worker thread at a time.
signal changed
const LEASE=3600
const RENEW=1500.0
const TITLE="Ghillie Hunt"
var state:String="off"
var public_ip:String=""
var lan_ip:String=""
var why:String=""
var gateway:String=""
# Whether forwarding the port by hand would help.
var manual:bool=false
var public_port:int=0
# Tests give their own list of network paths here.
var paths:Array=[]
var wanted:int=0
var mapped:int=0
var attempted:bool=false
var renew_in:float=0
var worker:Thread
var link:Dictionary={}
# Shared with the worker, so a long search ends early once hosting stops.
var job:Dictionary={"stop":false}

func open(port:int)->void:
	if wanted==port:return
	wanted=port;attempted=false
	job.stop=true
	update("trying")

func close()->void:
	if wanted==0:return
	wanted=0;public_ip="";public_port=0;lan_ip="";gateway="";manual=false
	job.stop=true
	update("off")

func retry()->void:
	if wanted==0 or state!="failed":return
	attempted=false
	update("trying")

func idle()->bool:return worker==null and mapped==0

func update(value:String,reason:String="")->void:
	state=value;why=reason
	changed.emit()

func _process(dt:float)->void:
	if worker:
		if worker.is_alive():return
		var result=worker.wait_to_finish()
		worker=null
		if result is Dictionary:finish(result)
	if mapped!=0 and mapped!=wanted:
		var old:=mapped
		mapped=0
		run(release.bind(link,old))
	elif wanted!=0 and !attempted:
		attempted=true
		# Register both UPnP classes on the main thread before the worker uses them.
		UPNPDevice.new()
		UPNP.new()
		job={"stop":false}
		run(request.bind(wanted,paths,job))
	elif mapped!=0:
		renew_in-=dt
		if renew_in<=0:attempted=false

func run(job:Callable)->void:
	worker=Thread.new()
	if worker.start(job)!=OK:
		worker=null
		if wanted!=0:update("failed","The router check could not start.")

func finish(r:Dictionary)->void:
	if r.opened:
		link=r.link;mapped=r.port;renew_in=RENEW
	elif r.port==mapped:mapped=0
	# The lobby may have closed or moved to another port meanwhile.
	if r.port!=wanted:return
	if !r.opened and r.why.is_empty():
		attempted=false
		return
	public_ip=r.ip;public_port=r.outside;lan_ip=r.lan;gateway=r.gate;manual=r.manual
	update("open" if r.opened else "failed",r.why)

static func release(by:Dictionary,port:int)->void:
	match str(by.get("kind","")):
		"upnp":by.upnp.delete_port_mapping(port,"UDP")
		"pcp":pcp(by.gate,by.lan,port,0,by.nonce)
		"pmp":pmp(by.gate,by.lan,port,0)

# Every adapter that leads to a router, the one Windows prefers first.
static func routes()->Array:
	var out:Array=[]
	if OS.get_name()=="Windows":
		var lines:Array=[]
		OS.execute("route",["print","-4"],lines)
		for line in ("\n".join(lines)).split("\n"):
			var part:=line.strip_edges().split(" ",false)
			if part.size()<5 or part[0]!="0.0.0.0" or part[1]!="0.0.0.0":continue
			out.append({"gate":part[2] if part[2].is_valid_ip_address() else "","lan":part[3],"cost":part[4].to_int()})
		out.sort_custom(func(x,y):return x.cost<y.cost)
	for ip in IP.get_local_addresses():
		if ip.contains(":") or ip.begins_with("127.") or ip.begins_with("169.254.") or is_public(ip):continue
		if !out.any(func(x):return x.lan==ip):out.append({"gate":"","lan":ip,"cost":9999})
	return out

static func request(port:int,given:Array,ask:Dictionary)->Dictionary:
	var out:={"link":{},"port":port,"outside":port,"opened":false,"ip":"","lan":"","gate":"","manual":false,"hidden":false,"why":""}
	var ways:=given if !given.is_empty() else routes()
	if ways.is_empty():
		out.why="This PC is not connected to a network."
		return out
	out.lan=ways[0].lan;out.gate=ways[0].gate
	out.manual=true
	var vpn:bool=given.is_empty() and str(ways[0].gate).is_empty() and ways[0].cost<9999
	# The router itself first, with a second and longer look at the end.
	var tries:Array=[[ways[0],"upnp",1000],[ways[0],"direct",0]]
	for i in range(1,mini(ways.size(),4)):
		tries.append([ways[i],"upnp",1000])
		tries.append([ways[i],"direct",0])
	tries.append([ways[0],"upnp",2000])
	for step in tries:
		if ask.stop:return out
		var done:bool=by_upnp(step[0],step[2],out) if step[1]=="upnp" else by_direct(step[0],out)
		if done:return out
	if vpn:
		out.manual=false
		out.why="A VPN is carrying this PC's internet traffic. Turn it off, then try again."
		return out
	if out.hidden:
		reachable(out)
		return out
	out.why="Your router does not open ports by itself, or its UPnP setting is off."
	if !str(out.gate).is_empty() and !ask.stop:out.ip=status_page(out.gate)
	return out

# Fills in the outcome. True means a router answered and there is nothing more to try.
static func by_upnp(way:Dictionary,wait:int,out:Dictionary)->bool:
	var upnp:=UPNP.new()
	upnp.discover_multicast_if=way.lan
	# The engine looks for both generations of router in turn.
	upnp.discover(wait,2,"InternetGatewayDevice")
	var gate:UPNPDevice=upnp.get_gateway() if upnp.get_device_count()>0 else null
	if !gate or !gate.is_valid_gateway():
		# A router without a public address of its own is found but not usable.
		for i in upnp.get_device_count():
			if upnp.get_device(i).igd_status==UPNPDevice.IGD_STATUS_DISCONNECTED:out.hidden=true
		return false
	out.lan=gate.igd_our_addr
	if !str(way.gate).is_empty():out.gate=way.gate
	out.ip=upnp.query_external_address()
	if !reachable(out):return true
	# A timed lease cleans itself up if the game stops unexpectedly.
	var code:=upnp.add_port_mapping(out.port,out.port,TITLE,"UDP",LEASE)
	if code!=UPNP.UPNP_RESULT_SUCCESS and code not in [UPNP.UPNP_RESULT_CONFLICT_WITH_OTHER_MAPPING,UPNP.UPNP_RESULT_NOT_AUTHORIZED]:
		code=upnp.add_port_mapping(out.port,out.port,TITLE,"UDP",0)
	match code:
		UPNP.UPNP_RESULT_SUCCESS:
			out.opened=true;out.why="";out.link={"kind":"upnp","upnp":upnp}
		UPNP.UPNP_RESULT_CONFLICT_WITH_OTHER_MAPPING:out.why="The router already forwards this port, perhaps to another device."
		_:out.why="Your router refused to open the port (code %d)."%code
	return true

static func reachable(out:Dictionary)->bool:
	if is_public(out.ip):return true
	out.manual=false
	out.why="Your provider shares one internet address between homes, so friends cannot reach this PC." if shared(out.ip) else "Your router has no public internet address of its own. There may be a second router in front of it."
	out.ip=""
	return false

static func shared(ip:String)->bool:
	var part:=ip.split(".")
	return part.size()==4 and part[0]=="100" and part[1].to_int()>=64 and part[1].to_int()<128

# PCP, then the older NAT-PMP. Both go straight to the router.
static func by_direct(way:Dictionary,out:Dictionary)->bool:
	if str(way.gate).is_empty():return false
	var nonce:=PackedByteArray()
	for i in 12:nonce.append(hash([OS.get_unique_id(),out.port,i])&255)
	for kind in ["pcp","pmp"]:
		var got:Dictionary=pcp(way.gate,way.lan,out.port,LEASE,nonce) if kind=="pcp" else pmp(way.gate,way.lan,out.port,LEASE)
		if got.is_empty():continue
		out.lan=way.lan;out.gate=way.gate;out.ip=got.ip;out.outside=got.port
		if !reachable(out):
			release({"kind":kind,"gate":way.gate,"lan":way.lan,"nonce":nonce},out.port)
			return true
		out.opened=true;out.why=""
		out.link={"kind":kind,"gate":way.gate,"lan":way.lan,"nonce":nonce}
		return true
	return false

static func number(value:int,bytes:int)->PackedByteArray:
	var out:=PackedByteArray()
	for i in bytes:out.append((value>>(8*(bytes-1-i)))&255)
	return out
static func inside(ip:String)->PackedByteArray:
	var out:=PackedByteArray([0,0,0,0,0,0,0,0,0,0,255,255])
	for part in ip.split("."):out.append(part.to_int())
	return out

# Sends to the router and waits for its own answer, asking again if it is slow.
static func exchange(gate:String,lan:String,data:PackedByteArray,op:int,size:int)->PackedByteArray:
	var peer:=PacketPeerUDP.new()
	if peer.bind(0,lan)!=OK:return PackedByteArray()
	peer.set_dest_address(gate,5351)
	for wait in [250,500,1000]:
		peer.put_packet(data)
		var limit:=Time.get_ticks_msec()+int(wait)
		while Time.get_ticks_msec()<limit:
			while peer.get_available_packet_count()>0:
				var back:=peer.get_packet()
				if peer.get_packet_ip()==gate and back.size()>=size and back[0]==data[0] and back[1]==op:
					peer.close()
					return back
			OS.delay_msec(10)
	peer.close()
	return PackedByteArray()

static func pcp(gate:String,lan:String,port:int,lease:int,nonce:PackedByteArray)->Dictionary:
	var ask:=PackedByteArray([2,1,0,0])
	ask.append_array(number(lease,4));ask.append_array(inside(lan))
	ask.append_array(nonce);ask.append_array(PackedByteArray([17,0,0,0]))
	ask.append_array(number(port,2));ask.append_array(number(port if lease else 0,2));ask.append_array(inside("0.0.0.0"))
	var back:=exchange(gate,lan,ask,129,60)
	if back.is_empty() or back[3]!=0 or back.slice(24,36)!=nonce:return {}
	return {"port":back[42]*256+back[43],"ip":"%d.%d.%d.%d"%[back[56],back[57],back[58],back[59]]}

static func pmp(gate:String,lan:String,port:int,lease:int)->Dictionary:
	var ask:=PackedByteArray([0,1,0,0])
	ask.append_array(number(port,2));ask.append_array(number(port if lease else 0,2));ask.append_array(number(lease,4))
	var back:=exchange(gate,lan,ask,129,16)
	if back.is_empty() or back[2]!=0 or back[3]!=0:return {}
	if lease==0:return {"port":0,"ip":""}
	var where:=exchange(gate,lan,PackedByteArray([0,0]),128,12)
	if where.is_empty() or where[2]!=0 or where[3]!=0:
		pmp(gate,lan,port,0)
		return {}
	return {"port":back[10]*256+back[11],"ip":"%d.%d.%d.%d"%[where[8],where[9],where[10],where[11]]}

# AT&T gateways have no automatic setup, but show the public address on a page
# that needs no password. Other routers simply do not have the page.
static func status_page(gate:String)->String:
	var web:=HTTPClient.new()
	if web.connect_to_host(gate,80)!=OK:return ""
	var limit:=Time.get_ticks_msec()+3000
	var sent:=false
	var body:=PackedByteArray()
	while Time.get_ticks_msec()<limit and body.size()<200000:
		web.poll()
		var now:=web.get_status()
		if now==HTTPClient.STATUS_CONNECTED:
			if sent:break
			sent=true
			web.request(HTTPClient.METHOD_GET,"/cgi-bin/broadbandstatistics.ha",PackedStringArray())
		elif now==HTTPClient.STATUS_BODY:
			if web.get_response_code()!=200:return ""
			body.append_array(web.read_response_body_chunk())
		elif now not in [HTTPClient.STATUS_CONNECTING,HTTPClient.STATUS_RESOLVING,HTTPClient.STATUS_REQUESTING]:break
		OS.delay_msec(5)
	web.close()
	var find:=RegEx.create_from_string("Broadband IPv4 Address\\s*</th>\\s*<td[^>]*>\\s*([0-9.]+)")
	var hit:=find.search(body.get_string_from_utf8())
	return hit.get_string(1) if hit and is_public(hit.get_string(1)) else ""

# Home, link-local and carrier-shared ranges cannot be reached by friends.
static func is_public(ip:String)->bool:
	var part:=ip.split(".")
	if !ip.is_valid_ip_address() or part.size()!=4:return false
	var a:=part[0].to_int()
	var b:=part[1].to_int()
	if a in [0,10,127] or a>=224:return false
	if a==100 and b>=64 and b<128:return false
	if a==172 and b>=16 and b<32:return false
	return !((a==192 and b==168) or (a==169 and b==254) or (a==198 and b in [18,19]))

func _exit_tree()->void:
	job.stop=true
	if worker:
		var result=worker.wait_to_finish()
		worker=null
		if result is Dictionary:finish(result)
	if mapped!=0:release(link,mapped)
	mapped=0
