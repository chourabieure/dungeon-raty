"""Mauvaise connexion simulée : relais UDP 24690 -> 24680 avec délai, gigue et pertes. Args : délai ms, gigue ms, pertes %."""
import heapq, random, select, socket, sys, time
delay, jitter, loss = (float(x) for x in (sys.argv[1:4] or (80, 30, 3)))
front = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); front.bind(("127.0.0.1", 24690))
back, who, queue, n, end = {}, {}, [], 0, time.time() + 120
while time.time() < end:
    now = time.time()
    while queue and queue[0][0] <= now:
        _, _, s, data, to = heapq.heappop(queue)
        try: s.sendto(data, to)
        except OSError: pass
    ready, _, _ = select.select([front] + list(back.values()), [], [], max(0.0, min(0.005, queue[0][0] - now) if queue else 0.005))
    for s in ready:
        try: data, addr = s.recvfrom(65535)
        except OSError: continue
        if random.random() * 100 < loss: continue
        if s is front:
            if addr not in back:
                b = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); b.bind(("127.0.0.1", 0)); back[addr] = b; who[b] = addr
            out, to = back[addr], ("127.0.0.1", 24680)
        else: out, to = front, who[s]
        n += 1; heapq.heappush(queue, (time.time() + (delay + random.random() * jitter) / 2000, n, out, data, to))
