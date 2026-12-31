extends SceneTree
# Checks the automatic port setup. With a UPnP router on the network, pass
# --expect=open. --via=address takes that address as both router and adapter,
# for a pretend router on this PC. Without one, the default expects a clear failure.
const Router=preload("res://scripts/networking/router.gd")
var bad:=0
func check(ok:bool,label:String)->void:
	if !ok:bad+=1;printerr("FAIL ",label)
func settle(r)->void:
	var limit:=Time.get_ticks_msec()+40000
	while (r.worker or r.state=="trying") and Time.get_ticks_msec()<limit:await process_frame
func _initialize()->void:run.call_deferred()
func run()->void:
	var expected:="failed"
	var device:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--expect="):expected=arg.get_slice("=",1)
		if arg.begins_with("--via="):device=arg.get_slice("=",1)
	for ip in ["8.8.8.8","100.63.1.1","100.128.0.1","172.32.0.1","203.0.113.9"]:check(Router.is_public(ip),ip)
	for ip in ["","0.0.0.0","10.1.2.3","100.64.0.1","100.127.9.9","127.0.0.1","169.254.3.3","172.16.0.1","172.31.9.9","192.168.1.4","224.0.0.1","fe80::1"]:check(!Router.is_public(ip),"private "+ip)
	var r=Router.new()
	if device:r.paths=[{"gate":device,"lan":device,"cost":1}]
	root.add_child(r)
	r.open(31950)
	check(r.state=="trying","starts trying")
	await settle(r)
	print("Router ",r.state,"  /  ","public address known" if r.public_ip else "no public address","  /  ",r.lan_ip,"  /  ",r.why,"  /  ",r.link.get("kind","none")," outside port ",r.public_port," manual ",r.manual)
	check(r.state==expected,"expected "+expected)
	check((r.mapped==31950)==(expected=="open"),"mapping record")
	check(r.why.is_empty()==(expected=="open"),"reason shown")
	if expected=="failed":
		r.retry()
		check(r.state=="trying","retry")
		await settle(r)
		check(r.state=="failed","retry result")
	else:
		r.renew_in=0
		await process_frame
		await process_frame
		await settle(r)
		check(r.state=="open" and r.renew_in>1000,"renewal")
	# Closing while a request is running must not leave a port open.
	r.close();r.open(31951);r.close()
	check(r.state=="off","closed")
	var limit:=Time.get_ticks_msec()+40000
	while !r.idle() and Time.get_ticks_msec()<limit:await process_frame
	check(r.idle(),"port released")
	# Hosting again on the same port straight after stopping starts over.
	r.open(31951)
	await process_frame
	await process_frame
	r.close();r.open(31951)
	await settle(r)
	check(r.state==expected and (r.mapped==31951)==(expected=="open"),"quick restart")
	r.close()
	limit=Time.get_ticks_msec()+40000
	while !r.idle() and Time.get_ticks_msec()<limit:await process_frame
	r.open(31952)
	await process_frame
	await process_frame
	r.free()
	print("ROUTER checks failed ",bad)
	quit(1 if bad else 0)
