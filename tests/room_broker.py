# Mini-MQTT-Vermittler + STUN-Server für die Tests: broker.py <mqtt> <stun>
import asyncio,sys,struct,os
retained={};clients={}
def text(b,i): n=b[i]<<8|b[i+1]; return b[i+2:i+2+n],i+2+n
def match(f,t):
    f=f.split(b'/');t=t.split(b'/')
    return len(f)==len(t) and all(a==b or a==b'+' for a,b in zip(f,t))
def pub(t,p,r=0):
    b=struct.pack('>H',len(t))+t+p; n=len(b); h=bytes([0x30|r])
    while True:
        d=n%128;n//=128;h+=bytes([d|128 if n else d])
        if not n:break
    return h+b
def spread(t,p,r):
    if r:
        if p: retained[t]=p
        else: retained.pop(t,None)
    for w,(subs,_) in list(clients.items()):
        if any(match(s,t) for s in subs): w.write(pub(t,p))
async def serve(rd,w):
    clients[w]=(set(),None);will=None
    try:
        while True:
            k=(await rd.readexactly(1))[0];n=s=0
            while True:
                c=(await rd.readexactly(1))[0];n|=(c&127)<<s;s+=7
                if c<128:break
            b=await rd.readexactly(n);t=k>>4
            if t==1:
                f=b[7];_,i=text(b,10)
                if f&4: wt,i=text(b,i);wm,i=text(b,i);will=(wt,wm)
                w.write(b'\x20\x02\x00\x00')
            elif t==8:
                f,_=text(b,2);clients[w][0].add(f);w.write(b'\x90\x03'+b[:2]+b'\0')
                for tt,p in retained.items():
                    if match(f,tt): w.write(pub(tt,p,1))
            elif t==10: f,_=text(b,2);clients[w][0].discard(f)
            elif t==3: tt,i=text(b,0);spread(tt,b[i:],k&1)
            elif t==12: w.write(b'\xd0\0')
            elif t==14: will=None;break
    except Exception: pass
    clients.pop(w,None);w.close()
    if will: spread(will[0],will[1],1)
class S(asyncio.DatagramProtocol):
    def connection_made(s,t): s.t=t
    def datagram_received(s,d,a):
        if len(d)<20: return
        ip=[int(x) for x in a[0].split('.')];m=[0x21,0x12,0xa4,0x42]
        s.t.sendto(b'\1\1\0\x0c'+d[4:20]+b'\0\x20\0\x08\0\1'+struct.pack('>H',a[1]^0x2112)+bytes(x^y for x,y in zip(ip,m)),a)
async def main():
    l=asyncio.get_running_loop()
    await l.create_datagram_endpoint(S,local_addr=('0.0.0.0',int(sys.argv[2])))
    s=await asyncio.start_server(serve,'0.0.0.0',int(sys.argv[1]))
    await s.serve_forever()
asyncio.run(main())
