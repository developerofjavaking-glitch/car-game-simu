import sys, os, math, random
sys.path.insert(0, os.path.dirname(__file__))
from common import *
from mathutils import Vector
OUT=sys.argv[-1]
R=random.Random(7)
report={}

def emit(name, mb):
    reset_objs(); mb.obj(name); export(os.path.join(OUT,name+'.glb')); report[name]=tris()

def reset_objs():
    for o in list(bpy.context.scene.objects): bpy.data.objects.remove(o)

WIN=lambda: mat('window'); LITW=lambda: mat('litwindow')

def facade_windows(mb, w, d, z0, floors, fh, cols_w, cols_d, glass, lit, wfrac=0.62, hfrac=0.55, frame=None):
    e=0.06
    for side in range(4):
        L = w if side%2==0 else d
        half = d/2 if side%2==0 else w/2
        n = cols_w if side%2==0 else cols_d
        ang=side*math.pi/2; cs,sn=math.cos(ang),math.sin(ang)
        def P(u,z,off): 
            x,y=u,-(half+off)
            return (x*cs-y*sn, x*sn+y*cs, z)
        cw=L/n
        for fl in range(floors):
            z=z0+fl*fh+fh*0.25
            for i in range(n):
                u=-L/2+cw*(i+0.5); a=cw*wfrac/2
                isl=R.random()<0.3
                col=glass
                if frame:
                    mb.face([P(u-a-.12,z-.12,e*.5),P(u+a+.12,z-.12,e*.5),P(u+a+.12,z+fh*hfrac+.12,e*.5),P(u-a-.12,z+fh*hfrac+.12,e*.5)],frame)
                mb.face([P(u-a,z,e),P(u+a,z,e),P(u+a,z+fh*hfrac,e),P(u-a,z+fh*hfrac,e)],col,LITW() if isl else WIN())
                if frame:
                    mb.face([P(u-a-.18,z-.2,e*3),P(u+a+.18,z-.2,e*3),P(u+a+.18,z-.08,e*3),P(u-a-.18,z-.08,e*3)],'#d8d4ca')
                    mb.face([P(u-.035,z,e*1.6),P(u+.035,z,e*1.6),P(u+.035,z+fh*hfrac,e*1.6),P(u-.035,z+fh*hfrac,e*1.6)],frame)

def door_front(mb, d, col='#3a2e28', canopy='#c0392b', w=3.0):
    mb.box((0,-d/2-0.1,1.4),(w,0.2,2.8),col)
    mb.box((0,-d/2-0.7,3.0),(w+1.6,1.4,0.18),canopy)

def roofstuff(mb,w,d,z):
    mb.box((0,0,z+0.35),(w,d,0.7),'#8a8f96')
    mb.box((0,0,z+0.72),(w-0.8,d-0.8,0.1),'#5c626b')
    for _ in range(4):
        mb.box((R.uniform(-w/3,w/3),R.uniform(-d/3,d/3),z+1.4),(R.uniform(1.4,3),R.uniform(1.4,3),1.3),'#b9bec5')
    mb.tube((w/4,d/4,z+1.6),(w/4,d/4,z+3.2),1.0,1.0,'#7d5a44',12); mb.tube((w/4,d/4,z+3.2),(w/4,d/4,z+3.8),1.05,0.1,'#5c4233',12)
    for sx in (-0.6,0.6):
        for sy in (-0.6,0.6): mb.tube((w/4+sx,d/4+sy,z+.7),(w/4+sx,d/4+sy,z+1.6),0.08,0.08,'#444a52',5)
    for x in (-w/2+0.15,w/2-0.15): mb.box((x,0,z+1.25),(0.08,d,0.08),'#444a52')
    for y in (-d/2+0.15,d/2-0.15): mb.box((0,y,z+1.25),(w,0.08,0.08),'#444a52')
    for i in range(9):
        for x,y in ((-w/2+w/8*i,-d/2+0.15),(-w/2+w/8*i,d/2-0.15),(-w/2+0.15,-d/2+d/8*i),(w/2-0.15,-d/2+d/8*i)):
            mb.box((x,y,z+0.98),(0.07,0.07,0.55),'#444a52',skip=('bottom','top'))

def tower(name, w,d,floors, body, glass, lit, stepped=False, spire=False, cols=6):
    mb=MB(); fh=3.4; z=4.4
    mb.box((0,0,2.2),(w,d,4.4),'#4b5058',skip=('bottom',))
    facade_windows(mb,w,d,0.2,1,4.4,cols,cols,'#7fc4e8','#ffe7a3',0.85,0.62)
    parts=[(w,d,floors)] if not stepped else [(w,d,int(floors*.55)),(w*.78,d*.78,int(floors*.3)),(w*.55,d*.55,floors-int(floors*.55)-int(floors*.3))]
    for (a,b,n) in parts:
        h=n*fh
        mb.box((0,0,z+h/2),(a,b,h),body,skip=('bottom',))
        facade_windows(mb,a,b,z,n,fh,cols,cols,glass,lit,0.84,0.7)
        for k in range(n):
            mb.box((0,0,z+k*fh+0.1),(a+0.22,b+0.22,0.16),'#cfd5dc',skip=('bottom',))
        for i in range(1,cols):
            for sx in (-1,1):
                mb.box((-a/2+a/cols*i,sx*(b/2+0.08),z+h/2),(0.14,0.14,h),'#aab2bc',skip=('bottom','top'))
                mb.box((sx*(a/2+0.08),-b/2+b/cols*i,z+h/2),(0.14,0.14,h),'#aab2bc',skip=('bottom','top'))
        for sx in (-1,1):
            for sy in (-1,1):
                mb.box((sx*a/2,sy*b/2,z+h/2),(0.55,0.55,h),'#e8ecf0',skip=('bottom','top'))
        z+=h
        mb.box((0,0,z+0.2),(a+0.6,b+0.6,0.4),'#e8ecf0')
        z+=0.4
    a,b,_=parts[-1]
    roofstuff(mb,a*.8,b*.8,z)
    if spire:
        mb.tube((0,0,z),(0,0,z+14),0.45,0.08,'#dfe3e8',6); mb.ball((0,0,z+14),0.35,'#ff4438',6,4)
    door_front(mb,d,'#1f2933','#2d3e50',5)
    emit(name,mb)

def round_tower(name, r, floors, glass, ring):
    mb=MB(); z=0
    mb.tube((0,0,0),(0,0,4.4),r+1,r+1,'#4b5058',16)
    z=4.4
    for i in range(floors):
        mb.tube((0,0,z),(0,0,z+2.8),r,r,glass if R.random()>.12 else '#ffe7a3',16,caps=False)
        mb.tube((0,0,z+2.8),(0,0,z+3.4),r+.35,r+.35,ring,16)
        z+=3.4
    mb.tube((0,0,z),(0,0,z+3),r*.7,r*.3,'#e8ecf0',16)
    mb.tube((0,0,z+3),(0,0,z+11),0.3,0.05,'#dfe3e8',6)
    door_front(mb,(r+1)*2,'#1f2933',ring,4)
    emit(name,mb)

def apartment(name,w,d,floors,wall,accent):
    mb=MB(); fh=3.2; h=floors*fh+0.6
    mb.box((0,0,h/2),(w,d,h),wall,skip=('bottom',))
    facade_windows(mb,w,d,3.6,floors-1,fh,5,4,'#35506b','#ffd98a',0.5,0.55,'#f4f1ea')
    for fl in range(1,floors):
        z=fl*fh+0.55
        for x in (-w/3.2,0,w/3.2):
            mb.box((x,-d/2-0.55,z),(3.2,1.1,0.16),accent)
            mb.box((x,-d/2-1.05,z+0.55),(3.2,0.1,0.9),accent)
    mb.box((0,0,3.3),(w+0.4,d+0.4,0.35),accent)
    for fl in range(1,floors):
        for side in (-1,1):
            if R.random()<0.7:
                y=R.uniform(-d/3,d/3); z=fl*fh+0.5
                mb.box((side*(w/2+0.22),y,z),(0.44,0.9,0.55),'#e4e6e8'); mb.box((side*(w/2+0.45),y,z),(0.03,0.6,0.4),'#596068')
    for x,y in ((-w/2-0.1,-d/2+0.5),(w/2+0.1,d/2-0.5)): mb.tube((x,y,0),(x,y,h),0.09,0.09,'#8a8f96',6)
    door_front(mb,d,'#4a342a',accent)
    for x in (-w/3.2,w/3.2): mb.box((x,-d/2-0.05,1.5),(4,0.1,2.2),'#6fb4d6')
    roofstuff(mb,w-0.4,d-0.4,h)
    emit(name,mb)

def shop(name,w,d,wall,awn):
    mb=MB()
    mb.box((0,0,4.2),(w,d,8.4),wall,skip=('bottom',))
    facade_windows(mb,w,d,4.4,1,3.6,5,4,'#35506b','#ffd98a',0.55,0.6,'#ffffff')
    for i,x in enumerate((-w/3,0,w/3)):
        mb.box((x,-d/2-0.04,1.55),(w/3-1,0.08,2.7),'#8fd0e8' if i!=1 else '#2b2b2b')
    for i in range(12):
        x=-w/2+w/12*(i+.5); c=awn if i%2==0 else '#f7f3e9'
        a=w/24
        mb.face([(x-a,-d/2,3.7),(x-a,-d/2-1.5,3.0),(x+a,-d/2-1.5,3.0),(x+a,-d/2,3.7)],c)
        mb.face([(x-a,-d/2,3.69),(x+a,-d/2,3.69),(x+a,-d/2-1.5,2.99),(x-a,-d/2-1.5,2.99)],c)
    mb.box((0,-d/2-0.15,4.05),(w*0.7,0.25,0.7),awn)
    mb.box((0,0,8.65),(w+0.5,d+0.5,0.5),'#d9d3c5')
    mb.box((0,0,8.93),(w-0.6,d-0.6,0.1),'#77706a')
    mb.box((3,3,9.6),(3,3,1.3),'#b9bec5')
    for i in range(9): mb.box((-w*0.3+i*w*0.075,-d/2-0.29,4.05),(w*0.045,0.03,0.34),'#fff3c4',mat('glow'))
    for x in (-w/2+0.3,-w/6,w/6,w/2-0.3): mb.box((x,-d/2-0.12,1.6),(0.35,0.24,3.2),'#f1ede3')
    for x in (-w/2+2,w/2-2):
        mb.box((x,-d/2-1.1,0.3),(1.2,0.5,0.6),'#8d5a3b'); mb.ball((x-.25,-d/2-1.1,0.75),0.35,'#3f8a37',8,5,mat('leaf')); mb.ball((x+.3,-d/2-1.1,0.7),0.3,'#4ba344',8,5,mat('leaf'))
    emit(name,mb)

tower('b_tower_blue',20,20,26,'#2f5f8a','#76c3ef','#fff0b0',spire=True)
tower('b_tower_teal',22,18,20,'#1f6f6b','#8fe0d6','#fff0b0')
tower('b_tower_step',24,24,28,'#8d7b68','#4f7ea8','#ffe29a',stepped=True,spire=True,cols=7)
tower('b_tower_dark',18,22,22,'#2b2f3a','#5b6f95','#ffd36e',stepped=True,cols=5)
round_tower('b_round',9.5,22,'#5aaad6','#f0f2f4')
apartment('b_apart_cream',22,16,9,'#e9d8a6','#9b5d42')
apartment('b_apart_pink',20,18,7,'#d8978c','#f3ede0')
apartment('b_apart_green',22,18,11,'#9fbf9a','#f3ede0')
apartment('b_apart_white',24,16,6,'#e8e6e1','#3d6f8e')
shop('b_shop_red',22,16,'#e3c08d','#c0392b')
shop('b_shop_blue',20,18,'#b9cbd6','#1f6fb2')
shop('b_shop_green',24,16,'#d9b8a0','#2e8b57')

# ---- ground pieces (roads run along Blender Y) ----
ROAD='#4e525b'; WALK='#bdb7aa'; CURB='#8f8a80'
def flat(mb,x0,y0,x1,y1,z,col,m='road'): mb.face([(x0,y0,z),(x1,y0,z),(x1,y1,z),(x0,y1,z)],col,mat(m))
def puddle(mb,cx,cy,rx,ry):
    pts=[]
    for i in range(12):
        t=i*math.pi/6; k=R.uniform(0.7,1.15)
        pts.append((cx+math.cos(t)*rx*k,cy+math.sin(t)*ry*k,0.035))
    mb.face(pts,'#2a2f38',mat('puddle'))
def road():
    mb=MB(); L=32
    flat(mb,-5.5,-L,5.5,L,0.02,ROAD)
    for s in (-1,1):
        flat(mb,min(s*5.5,s*8),-L,max(s*5.5,s*8),L,0.03,WALK,'walk')
        flat(mb,min(s*5.5,s*5.8),-L,max(s*5.5,s*5.8),L,0.045,CURB,'walk')
        flat(mb,min(s*5.0,s*5.15),-L,max(s*5.0,s*5.15),L,0.05,'#e9e9e4')
    for i in range(-5,6):
        flat(mb,-0.1,i*5-1.4,0.1,i*5+1.4,0.05,'#f2c230')
    for s in (-1,1):
        y=s*(L-2.2)
        for k in range(-4,5):
            flat(mb,k*1.1-0.3,y-1.5,k*1.1+0.3,y+1.5,0.06,'#f4f4f0')
    puddle(mb,3.6,-19,1.3,3.2); puddle(mb,-4.1,6,0.9,2.6); puddle(mb,2.2,17,0.8,1.5)
    for y in (-12,9): mb.tube((-2.7,y,0.0),(-2.7,y,0.03),0.45,0.45,'#4a4d54',14,mat('road'))
    emit('g_road',mb)
def cross():
    mb=MB()
    flat(mb,-8,-8,8,8,0.02,ROAD)
    for sx in (-1,1):
        for sy in (-1,1):
            flat(mb,min(sx*5.5,sx*8),min(sy*5.5,sy*8),max(sx*5.5,sx*8),max(sy*5.5,sy*8),0.03,WALK,'walk')
    emit('g_cross',mb)
def block(name,base,park=False):
    mb=MB()
    flat(mb,-32,-32,32,32,0.015,base,'grass' if park else 'walk')
    if park:
        flat(mb,-2.5,-32,2.5,32,0.03,'#cfc3a5','walk'); flat(mb,-32,-2.5,32,2.5,0.032,'#cfc3a5','walk')
        mb.tube((0,0,0),(0,0,0.7),6,6,'#d6d2c8',20); mb.tube((0,0,0.7),(0,0,0.75),5.4,5.4,'#53b6e0',20,mat('puddle'))
        mb.tube((0,0,0.75),(0,0,3),0.7,0.35,'#d6d2c8',10); mb.ball((0,0,3.2),0.9,'#8fd8f2',10,6)
    else:
        for i in range(-3,4):
            flat(mb,i*8-0.08,-32,i*8+0.08,32,0.02,'#99948a','walk')
    emit(name,mb)
road(); cross(); block('g_block','#a8a398'); block('g_park','#5fa04a',True)

# ---- props ----
def clump(mb,p,r,col,n=9,k=6):
    c=Vector(p); rr={}
    def P(i,j):
        key=(0 if j in (0,k) else i%n,j)
        if key not in rr: rr[key]=R.uniform(0.8,1.18)
        th=math.pi*j/k; ph=2*math.pi*(i+(j%2)*0.5)/n; q=r*rr[key]
        return c+Vector((q*math.sin(th)*math.cos(ph),q*math.sin(th)*math.sin(ph),-q*0.85*math.cos(th)))
    m=mat('leaf')
    for j in range(k):
        for i in range(n):
            q=[P(i,j),P(i+1,j),P(i+1,j+1),P(i,j+1)]
            if j==0: q=[q[0],q[2],q[3]]
            elif j==k-1: q=q[:3]
            mb.face(q,col,m)
def tree_round():
    mb=MB()
    mb.tube((0,0,0),(0,0,1.7),0.3,0.2,'#6b4a2f',10); mb.tube((0,0,1.7),(0,0,3.2),0.2,0.13,'#6b4a2f',8)
    for e in ((1.0,0.3,3.4),(-0.9,-0.3,3.6),(0.1,0.8,3.9)): mb.tube((0,0,2.1),e,0.11,0.05,'#6b4a2f',6)
    for (p,r,c) in [((0,0,4.1),1.35,'#3f8f3a'),((1.15,0.3,3.6),0.95,'#4ba344'),((-1.05,-0.4,3.7),1.0,'#367d33'),((0.1,0.9,4.3),0.9,'#43953a'),((0.2,-0.9,3.9),0.85,'#3a8636'),((0.1,-0.1,5.2),0.95,'#57b04c')]:
        clump(mb,p,r,c)
    mb.box((0,0,0.12),(1.6,1.6,0.24),'#9a948a'); mb.box((0,0,0.25),(1.3,1.3,0.04),'#5a3f2a')
    emit('p_tree',mb)
def tree_far():
    mb=MB()
    mb.tube((0,0,0),(0,0,2.6),0.28,0.16,'#6b4a2f',5,caps=False)
    mb.ball((0,0,4.1),1.75,'#3f8f3a',7,4,mat('leaf')); mb.ball((0.1,0,5.0),1.1,'#4f9f44',6,3,mat('leaf'))
    emit('p_tree_far',mb)
def pine():
    mb=MB()
    mb.tube((0,0,0),(0,0,1.6),0.24,0.2,'#5e4128',7)
    for i,(z,r) in enumerate([(1.3,1.8),(2.5,1.45),(3.7,1.05)]):
        mb.tube((0,0,z),(0,0,z+2.0),r,0.02,'#2f7a46' if i%2==0 else '#3a8d52',14,mat('leaf'))
    emit('p_pine',mb)
def palm():
    mb=MB()
    pts=[(0,0,0),(0.15,0,1.6),(0.45,0,3.2),(0.9,0,4.8),(1.3,0,6.0)]
    for i in range(4): mb.tube(pts[i],pts[i+1],0.28-i*0.03,0.26-i*0.03,'#8a6a45',7)
    top=Vector(pts[-1])
    for k in range(7):
        a=k*2*math.pi/7; dv=Vector((math.cos(a),math.sin(a),0)); sd=Vector((-dv.y,dv.x,0))*0.5
        m1=top+dv*1.6+Vector((0,0,0.45)); end=top+dv*3.2+Vector((0,0,-0.7))
        for quad in ([top,m1+sd,m1-sd],[m1+sd,end,m1-sd]):
            mb.face(quad,'#3e9b45',mat('leaf')); mb.face(quad[::-1],'#34853b',mat('leaf'))
    for k in range(3): mb.ball(top+Vector((math.cos(k*2.1)*.3,math.sin(k*2.1)*.3,-.3)),0.22,'#6d4c2a',6,4)
    emit('p_palm',mb)
def lamp():
    mb=MB()
    mb.tube((0,0,0),(0,0,0.5),0.22,0.16,'#2e333b',8)
    mb.tube((0,0,0.5),(0,0,5.6),0.11,0.08,'#3d444e',8)
    mb.tube((0,0,5.6),(0,-1.3,6.0),0.08,0.06,'#3d444e',6)
    mb.box((0,-1.5,5.98),(0.42,0.75,0.2),'#2e333b')
    mb.box((0,-1.5,5.85),(0.3,0.55,0.08),'#fff2b8',mat('glow'))
    n=14
    ring=lambda r,z:[(r*math.cos(2*math.pi*i/n),-1.5+r*math.sin(2*math.pi*i/n),z) for i in range(n)]
    a,b=ring(0.22,5.8),ring(2.3,0.1)
    for i in range(n):
        j=(i+1)%n; mb.face([a[i],b[i],b[j],a[j]],'#ffd98a',mat('beam'))
    mb.face(ring(3.6,0.075),'#ffd98a',mat('pool'))
    emit('p_lamp',mb)
def bench():
    mb=MB()
    mb.box((0,0,0.45),(1.8,0.55,0.1),'#a9713f'); mb.box((0,0.3,0.85),(1.8,0.1,0.45),'#a9713f')
    for x in (-0.75,0.75): mb.box((x,0.05,0.22),(0.1,0.5,0.45),'#333840')
    emit('p_bench',mb)
def bush():
    mb=MB()
    for p,r in [((0,0,0.5),0.7),((0.6,0.1,0.35),0.5),((-0.55,-0.1,0.4),0.55)]: clump(mb,p,r,'#3f8a37',8,5)
    emit('p_bush',mb)
def boat():
    mb=MB()
    mb.box((0,0,0.5),(2.6,7,1.0),'#f4f4f0',top=(1.25,1.08))
    mb.box((0,0,1.05),(3.0,7.2,0.12),'#c0392b'); mb.box((0,0.8,1.8),(2,2.4,1.4),'#e8e8e8')
    mb.box((0,-0.45,2.0),(1.7,0.1,0.6),'#35506b'); mb.tube((0,1,2.5),(0,1,4.5),0.06,0.04,'#444444',6)
    emit('p_boat',mb)
tree_round(); tree_far(); pine(); palm(); lamp(); bench(); bush(); boat()
print('TRIS',report)
