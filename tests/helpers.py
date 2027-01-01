#!/usr/bin/env python3
# Stand-ins for testing online play without the internet: a message board like
# ntfy.sh on TCP 18080, a STUN server on UDP 13478, and a bad line that passes
# UDP between --from and --to with --delay and --spread in ms and --loss in %.
import argparse, heapq, json, queue, random, select, socket, struct, threading, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
a = argparse.ArgumentParser()
for n, d in [("from", 31950), ("to", 31934), ("delay", 60), ("spread", 15), ("loss", 3)]: a.add_argument("--" + n, type=int, default=d)
o = vars(a.parse_args())
subs = {}
class Board(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def log_message(self, *_): pass
    def do_POST(self):
        text = self.rfile.read(int(self.headers["Content-Length"])).decode()
        topic = self.path.strip("/")
        for q in list(subs.get(topic, [])): q.put(json.dumps({"event": "message", "topic": topic, "message": text}))
        print("BOARD", topic[:6], len(text), flush=True)
        self.send_response(200); self.send_header("Content-Length", "2"); self.end_headers(); self.wfile.write(b"{}")
    def do_GET(self):
        q = queue.Queue(); topic = self.path.strip("/").split("/")[0]
        subs.setdefault(topic, []).append(q); q.put('{"event":"open"}')
        self.send_response(200); self.send_header("Transfer-Encoding", "chunked"); self.end_headers()
        try:
            while True:
                line = (q.get() + "\n").encode()
                self.wfile.write(b"%x\r\n%s\r\n" % (len(line), line)); self.wfile.flush()
        except OSError: subs[topic].remove(q)
ThreadingHTTPServer.daemon_threads = True
try: threading.Thread(target=ThreadingHTTPServer(("127.0.0.1", 18080), Board).serve_forever, daemon=True).start()
except OSError: pass  # another copy already has the board
def stun():
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try: s.bind(("127.0.0.1", 13478))
    except OSError: return
    while True:
        d, w = s.recvfrom(999)
        if d[:2] != b"\0\1": continue
        ip = bytes(x ^ y for x, y in zip(socket.inet_aton(w[0]), b"\x21\x12\xa4\x42"))
        s.sendto(struct.pack(">HH", 0x101, 12) + d[4:20] + struct.pack(">HHBBH", 0x20, 8, 0, 1, w[1] ^ 0x2112) + ip, w)
threading.Thread(target=stun, daemon=True).start()
front = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); front.bind(("127.0.0.1", o["from"]))
backs, heap, n, sent, since = {}, [], 0, 0, time.time()
while True:
    wait = max(0, heap[0][0] - time.time()) if heap else 1
    for s in select.select([front, *backs], [], [], wait)[0]:
        try: d, w = s.recvfrom(2048)
        except OSError: continue
        if s is front:
            b = next((k for k, v in backs.items() if v == w), None)
            if b is None: b = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); b.bind(("127.0.0.1", 0)); backs[b] = w
            job = (b, d, ("127.0.0.1", o["to"]))
        else: job = (front, d, backs[s]); sent += len(d)
        if random.random() * 100 < o["loss"]: continue
        n += 1; heapq.heappush(heap, (time.time() + (o["delay"] + random.random() * o["spread"]) / 1000, n, job))
    while heap and heap[0][0] <= time.time(): _, _, (s, d, w) = heapq.heappop(heap); s.sendto(d, w)
    if time.time() - since > 5: print("LINE host sends %.1f kB/s" % (sent / 5000), flush=True); sent = 0; since = time.time()
