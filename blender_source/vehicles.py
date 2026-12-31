import sys, os, math, json
sys.path.insert(0, os.path.dirname(__file__))
from common import *
from smooth import SB
from mathutils import Vector
OUT=sys.argv[-1]; META={}

def mats():
    return dict(paint=mat('paint','#c22f2f',0.25), glass=mat('glass','#7fb4d0',0.05,0.3), chrome=mat('chrome','#d7dbe2',0.15),
        plastic=mat('plastic','#15171a',0.6), tire=mat('tire','#101011',0.9), rim=mat('rim','#c3c8d0',0.25), disc=mat('disc','#6a6e76',0.4),
        head=mat('headlight','#fff4d6',0.1), tail=mat('taillight','#c8140f',0.15), amber=mat('indicator','#ff9d12',0.2),
        inside=mat('interior','#35302d',0.8), plate=mat('plate','#eeeeea',0.5), sign=mat('sign','#fff3b0',0.4), accent=mat('accent','#1c1c1c',0.4),
        cng=mat('cngpaint','#187a44',0.35), canopy=mat('canopy','#f0cf35',0.55), beam=mat('beam','#fff2c8',1.0,0.99))

PAINT={'v_sedan':'#b81d24','v_hatch':'#1f5fc4','v_suv':'#23272e','v_taxi':'#f2bd10','v_pickup':'#dfe2e4','v_sport':'#0b4fd6'}
def clear():
    for o in list(bpy.context.scene.objects): bpy.data.objects.remove(o)

def wheel(name,c,r,wd,M,spokes=6):
    b=SB(); x,y,z=c; s=1 if x>=0 else -1; n=24
    def ring(off,rad): return [(x+s*off, y+rad*math.cos(2*math.pi*i/n*s), z+rad*math.sin(2*math.pi*i/n*s)) for i in range(n)]
    prof=[(-wd/2,r*0.66),(-wd/2,r*0.9),(-wd*0.36,r*0.98),(-wd*0.18,r),(-wd*0.14,r*0.975),(-wd*0.1,r),(wd*0.1,r),(wd*0.14,r*0.975),(wd*0.18,r),(wd*0.36,r*0.98),(wd/2,r*0.9),(wd/2,r*0.66)]
    b.loft([(ring(o,q),None) for o,q in prof],M['tire'],cap0=False,cap1=False)
    b.loft([(ring(wd/2,r*0.66),None),(ring(wd/2+0.004,r*0.62),None),(ring(wd/2-0.035,r*0.58),None),(ring(wd*0.05,r*0.55),None)],M['rim'],cap0=False,cap1=False)
    b.loft([(ring(wd*0.05,r*0.55),None),(ring(wd*0.06,r*0.02),None)],M['plastic'],cap0=False,cap1=False)
    b.loft([(ring(wd*0.09,r*0.42),None),(ring(wd*0.11,r*0.42),None)],M['disc'])
    for k in range(spokes):
        a=2*math.pi*k/spokes; cs,sn=math.cos(a),math.sin(a)
        def P(rad,side,off): return (x+s*off, y+cs*rad-sn*side, z+sn*rad+cs*side)
        for dv in (-0.022,0.022):
            b.tube([P(r*0.1,dv*0.6,wd/2+0.012),P(r*0.36,dv,wd/2-0.008),P(r*0.6,dv*1.5,wd/2-0.012)],[0.016,0.013,0.012],M['rim'],None,6)
    b.ball((x+s*(wd/2+0.01),y,z),r*0.13,M['chrome'],None,12,6,(0.5,1,1))
    for k in range(5):
        a=2*math.pi*k/5+0.3
        b.ball((x+s*(wd/2+0.016),y+math.cos(a)*r*0.2,z+math.sin(a)*r*0.2),0.014,M['disc'],None,6,4)
    b.obj(name,c)

def interp(tab,y):
    if y<=tab[0][0]: return tab[0][1]
    for (a,va),(c,vc) in zip(tab,tab[1:]):
        if a<=y<=c:
            u=(y-a)/(c-a) if c>a else 0; return va+(vc-va)*u
    return tab[-1][1]

def car(name, L, W, roofz, cab0, cab1, ry0, ry1, deck, wr=0.36, base=0.24, pickup=False, sign=False, spoiler=False, stripe=False):
    clear(); M=mats(); M['paint']=mat('paint_'+name,PAINT[name],0.25); hw=W/2; front=-L/2; back=L/2; ax=L/2-0.82
    door0=cab0+0.04; door1=cab0+1.16
    wid=[(front,hw*0.72),(front+0.12,hw*0.9),(front+0.45,hw*0.985),(-ax,hw*1.02),(cab0,hw*0.97),(0,hw*0.96),(cab1,hw*0.98),(ax,hw*1.02),(back-0.3,hw*0.97),(back,hw*0.82)]
    deckz=[(front,deck[0])]+[(front+0.14,deck[1]),(front+0.6,deck[2]),(cab0,deck[3]),(cab1,deck[4]),(back-0.25,deck[5]),(back,deck[6])]
    botz=[(front,0.4),(front+0.25,base+0.04),(front+0.5,base),(back-0.5,base),(back-0.2,base+0.1),(back,0.45)]
    R=wr+0.065
    def zb(y):
        z=interp(botz,y)
        for c in (-ax,ax):
            if abs(y-c)<R: z=max(z,wr+math.sqrt(R*R-(y-c)**2))
        return z
    ys={front,back,cab0,cab1,door0,door1,front+0.05,back-0.05}
    y=front
    while y<back: ys.add(round(y,3)); y+=0.16
    for c in (-ax,ax):
        for i in range(17): ys.add(round(c+R*math.cos(math.pi*i/16),4))
    ys=sorted(v for v in ys if front<=v<=back)
    b=SB(); d=SB()
    def side_pts(y,s):
        w=interp(wid,y); belt=interp(deckz,y); z0=zb(y)
        flare=0.028 if min(abs(y-ax),abs(y+ax))<R+0.06 else 0.0
        def Z(z): return max(z,z0+0.012)
        return [(s*w*0.55,y,z0),(s*w*0.9,y,z0),(s*(w*0.975+flare),y,Z(z0+0.07)),(s*(w+flare),y,Z(min(0.62,belt-0.2))),
                (s*(w*0.985),y,Z(min(0.66,belt-0.17))),(s*w*0.99,y,Z(belt-0.11)),(s*w*0.95,y,belt-0.025),(s*w*0.86,y,belt)]
    mats_row=['plastic','plastic','paint','plastic' if stripe else 'paint','paint','paint','paint']
    for s in (-1,1):
        for ya,yb in zip(ys,ys[1:]):
            A=side_pts(ya,s); B=side_pts(yb,s)
            isdoor= s<0 and ya>=door0-1e-3 and yb<=door1+1e-3
            for i in range(len(A)-1):
                q=[A[i],B[i],B[i+1],A[i+1]] if s>0 else [A[i],A[i+1],B[i+1],B[i]]
                tgt=d if (isdoor and i>=2) else b
                m=M['accent'] if (stripe and i==3) else M['plastic' if i<2 else 'paint']
                tgt.quad(q,m,None,True)
            cab = cab0-1e-3<=ya and yb<=cab1+1e-3
            bed = pickup and ya>=cab1-1e-3 and yb<=back-0.12
            # deck (hood / trunk); the cabin and pickup bed stay open
            if not cab and not bed:
                def top(y,u): 
                    w=interp(wid,y)*0.86; return (s*w*u,y,interp(deckz,y)+0.055*(1-u*u))
                for u0,u1 in ((1,0.72),(0.72,0.4),(0.4,0)):
                    q=[top(ya,u0),top(yb,u0),top(yb,u1),top(ya,u1)]
                    if s<0: q=q[::-1]
                    b.quad(q,M['paint'],None,True)
            else:
                wa=interp(wid,ya); wb=interp(wid,yb); ta=interp(deckz,ya); tb=interp(deckz,yb)
                floor=base+0.16 if cab else 0.72
                for tgt_door in (isdoor,):
                    tgt=d if tgt_door else b
                    q=[(s*wa*0.86,ya,ta),(s*wb*0.86,yb,tb),(s*wb*0.8,yb,tb-0.02),(s*wa*0.8,ya,ta-0.02)]
                    tgt.quad(q if s>0 else q[::-1],M['paint'])
                    q=[(s*wa*0.8,ya,ta-0.02),(s*wb*0.8,yb,tb-0.02),(s*wb*0.8,yb,floor),(s*wa*0.8,ya,floor)]
                    tgt.quad(q if s>0 else q[::-1],M['inside'])
                q=[(0,ya,floor),(s*wa*0.8,ya,floor),(s*wb*0.8,yb,floor),(0,yb,floor)]
                b.quad(q if s>0 else q[::-1],M['inside'])
    # nose and tail caps
    for y,sg in ((front,-1),(back,1)):
        pts=side_pts(y,1); lf=side_pts(y,-1)
        ring=pts+[(interp(wid,y)*0.4,y,interp(deckz,y)+0.05),(-interp(wid,y)*0.4,y,interp(deckz,y)+0.05)]+lf[::-1]
        b.quad(ring if sg>0 else ring[::-1],M['paint'])
    # bulkheads
    for y,z in ((cab0,interp(deckz,cab0)),(cab1,interp(deckz,cab1))):
        w=interp(wid,y)*0.82; fl=base+0.16
        q=[(-w,y,fl),(w,y,fl),(w,y,z),(-w,y,z)]
        b.quad(q,M['inside']); b.quad(q[::-1],M['inside'])
    # greenhouse
    b0=interp(deckz,cab0); b1=interp(deckz,cab1); gw=hw*0.86; tw=hw*0.68
    N=5
    def arc(y,w,z,bulge):
        return [(w*(-1+2*i/N),y,z+bulge*(1-(-1+2*i/N)**2)) for i in range(N+1)]
    def strip(r0,r1,m,smooth=True):
        for i in range(N): b.quad([r0[i],r0[i+1],r1[i+1],r1[i]],M[m],None,smooth)
    base_f=arc(cab0,gw,b0,0.05); top_f=arc(ry0,tw,roofz-0.04,0.06); mid_f=arc((ry0+ry1)/2,tw*1.01,roofz,0.07)
    top_r=arc(ry1,tw,roofz-0.05,0.06); base_r=arc(cab1,gw,b1,0.05)
    strip(base_f,top_f,'glass'); strip(top_f,mid_f,'paint'); strip(mid_f,top_r,'paint'); strip(top_r,base_r,'glass')
    for r in (top_f,top_r): b.tube(r,[0.028]*(N+1),M['paint'],None,6)
    for s,i in ((-1,0),(1,N)):
        x0=s*gw; xt=s*tw
        A=(x0,cab0,b0); B_=(xt,ry0,roofz-0.04); C=(xt*1.01,(ry0+ry1)/2,roofz); D=(xt,ry1,roofz-0.05); E=(x0,cab1,b1)
        zmid=b0+(b1-b0)*((door1-cab0)/(cab1-cab0))
        bm=(x0,door1,zmid); bt=(xt*1.005,min(max(door1,ry0),ry1),roofz-0.02)
        for p in ((A,B_),(B_,C),(C,D),(D,E)): b.tube(list(p),[0.038,0.034],M['paint'],None,8)
        b.tube([bm,bt],[0.04,0.035],M['plastic'],None,8)
        fr=[A,bm,bt,B_] ; rr=[bm,E,D,bt]
        tgt=d if s<0 else b
        tgt.quad(fr if s<0 else fr[::-1],M['glass'])
        b.quad(rr if s<0 else rr[::-1],M['glass'])
        if s<0:
            for p in ((A,B_),(B_,bt),(bt,bm),(bm,A)): d.tube(list(p),[0.022,0.022],M['plastic'],None,6)
        b.tube([A,bm,E],[0.014]*3,M['chrome'],None,6)
    # wheel wells, skirts
    for c in (-ax,ax):
        for s in (-1,1):
            b.rbox((s*(hw-0.42),c,wr+0.12),(0.06,R*2.05,R*1.3),M['plastic'],None,0.02)
            b.tube([(s*(hw*1.035),c+R*math.cos(math.pi*i/14),wr+R*math.sin(math.pi*i/14)) for i in range(15)],[0.022]*15,M['plastic'],None,6)
    for s in (-1,1): b.rbox((s*(hw-0.05),0,base+0.02),(0.1,2*(ax-R)-0.02,0.1),M['plastic'],None,0.03)
    # front: grille, intakes, lamps
    fz=deck[1]
    fw=hw*0.72
    b.rbox((0,front-0.005,0.56),(fw*1.0,0.05,0.2),M['plastic'],None,0.02)
    for k in range(4): b.tube([(-fw*0.46,front-0.033,0.5+k*0.042),(fw*0.46,front-0.033,0.5+k*0.042)],[0.006,0.006],M['chrome'],None,5)
    b.rbox((0,front+0.02,0.4),(W*0.74,0.12,0.1),M['plastic'],None,0.03)
    b.rbox((0,front-0.04,0.33),(W*0.6,0.16,0.035),M['accent'],None,0.01)
    for s in (-1,1):
        x=s*fw*0.73
        b.rbox((x,front+0.012,fz-0.09),(fw*0.42,0.06,0.095),M['chrome'],None,0.03,True)
        b.rbox((x,front-0.016,fz-0.09),(fw*0.36,0.03,0.062),M['head'],None,0.015,True)
        b.rbox((x+s*0.03,front-0.012,fz-0.17),(0.16,0.03,0.022),M['amber'],None,0.008)
        b.ball((s*fw*0.82,front+0.0,0.44),0.04,M['head'],None,10,6,(1,0.5,1))
    # rear: lamps, plate, exhaust
    rz=deck[6]
    for s in (-1,1):
        x=s*hw*0.55
        b.rbox((x,back+0.0,rz-0.11),(hw*0.4,0.05,0.11),M['tail'],None,0.025,True)
        b.rbox((x,back+0.022,rz-0.19),(hw*0.3,0.02,0.025),M['amber'],None,0.008)
        b.tube([(s*hw*0.45,back-0.15,0.33),(s*hw*0.45,back+0.08,0.33)],[0.05,0.055],M['chrome'],None,12)
        b.tube([(s*hw*0.45,back+0.081,0.33),(s*hw*0.45,back+0.083,0.33)],[0.038,0.038],M['plastic'],None,12)
    b.rbox((0,back,0.45),(W*0.66,0.08,0.14),M['plastic'],None,0.04)
    for y,sg in ((front,-1),(back,1)):
        b.rbox((0,y+sg*0.045,0.46 if sg<0 else 0.62),(0.46,0.014,0.12),M['plate'],None,0.004)
        for k in range(7): b.rbox((-0.15+k*0.05,y+sg*0.054,0.46 if sg<0 else 0.62),(0.03,0.004,0.055),M['plastic'],None,0.002)
    # mirrors, handles, wipers, antenna
    for s in (-1,1):
        tgt=d if s<0 else b
        tgt.tube([(s*gw,cab0+0.16,b0+0.03),(s*(hw+0.09),cab0+0.14,b0+0.08)],[0.022,0.02],M['plastic'],None,8)
        tgt.rbox((s*(hw+0.14),cab0+0.14,b0+0.1),(0.17,0.09,0.11),M['paint'],None,0.035,True)
        tgt.rbox((s*(hw+0.14),cab0+0.188,b0+0.1),(0.14,0.008,0.085),M['chrome'],None,0.003)
    d.rbox((-hw*0.99,door1-0.2,interp(deckz,door1)-0.14),(0.03,0.16,0.035),M['chrome'],None,0.012,True)
    b.rbox((hw*0.99,door1-0.2,interp(deckz,door1)-0.14),(0.03,0.16,0.035),M['chrome'],None,0.012,True)
    b.rbox((hw*0.99,door1+0.55,interp(deckz,door1)-0.14),(0.03,0.16,0.035),M['chrome'],None,0.012,True)
    for x in (-0.35,0.15):
        b.tube([(x,cab0+0.02,b0+0.075),(x+0.42,cab0+0.11,b0+0.14)],[0.011,0.008],M['plastic'],None,6)
    b.tube([(0.3,ry1-0.1,roofz+0.03),(0.3,ry1+0.08,roofz+0.2)],[0.008,0.004],M['plastic'],None,6)
    # interior
    b.rbox((0,cab0+0.16,b0-0.1),(W*0.78,0.3,0.16),M['plastic'],None,0.06,True)
    b.rbox((0.0,cab0+0.34,0.66),(0.2,0.55,0.2),M['plastic'],None,0.04,True)
    for x in (-0.4,0.4):
        b.rbox((x,cab0+0.82,0.55),(0.5,0.5,0.14),M['inside'],None,0.06,True)
        b.rbox((x,cab0+1.1,0.88),(0.5,0.14,0.66),M['inside'],None,0.06,True)
        b.rbox((x,cab0+1.12,1.28),(0.26,0.1,0.16),M['inside'],None,0.045,True)
    c=Vector((-0.4,cab0+0.37,0.93))
    b.tube([c+Vector((0.165*math.cos(t),0.03*math.sin(t),0.165*math.sin(t))) for t in [i*math.pi/10 for i in range(21)]],[0.022]*21,M['plastic'],None,8,False)
    for a in (0,math.pi,-math.pi/2):
        b.tube([c,c+Vector((0.165*math.cos(a),0,0.165*math.sin(a)))],[0.018,0.016],M['chrome'],None,6)
    if sign:
        b.rbox((0,(ry0+ry1)/2,roofz+0.16),(0.5,0.22,0.15),M['sign'],None,0.05,True)
        for k in range(8): b.rbox((-0.28+k*0.08,(ry0+ry1)/2,roofz+0.07),(0.04,0.2,0.012),M['plastic'],None,0.002)
    if spoiler:
        z=interp(deckz,back-0.25)
        for s in (-1,1): b.tube([(s*0.55,back-0.28,z),(s*0.57,back-0.18,z+0.2)],[0.035,0.028],M['plastic'],None,8)
        b.rbox((0,back-0.14,z+0.22),(W*0.86,0.26,0.035),M['paint'],None,0.015,True)
    if pickup:
        for k in range(5): b.rbox((-0.6+k*0.3,(cab1+back)/2,0.73),(0.07,back-cab1-0.25,0.02),M['plastic'],None,0.006)
        for s in (-1,1): b.tube([(s*(hw-0.16),cab1+0.1,1.0),(s*(hw-0.2),cab1+0.14,1.5),(s*0.2,cab1+0.14,1.5)],[0.04]*3,M['chrome'],None,8)
    b.obj('Body')
    d.obj('Door',(-hw*0.97,door0,base+0.14))
    for nm,x,yy in (('WheelFR',-hw+0.17,-ax),('WheelFL',hw-0.17,-ax),('WheelRR',-hw+0.17,ax),('WheelRL',hw-0.17,ax)):
        wheel(nm,(x,yy,wr),wr,0.27,M,5 if spoiler else 7)
    export(os.path.join(OUT,name+'.glb'))
    META[name]={'length':L,'width':W,'height':roofz+0.12,'seat':[-0.4,0.62,-(cab0+0.82)],'door':[-hw-0.55,0,-(cab0+0.75)],
                'wheel_radius':wr,'front':L/2,'lamp_y':deck[1]-0.09,'lamp_x':hw*0.53,'tris':tris()}

#            L    W    roof  cab0   cab1  ry0   ry1   deck: nose, lip, hood mid, cowl, rear window base, trunk, tail
car('v_sedan',4.55,1.86,1.52,-0.98,1.42,-0.38,0.72,(0.74,0.82,0.92,1.02,1.04,1.02,0.96))
car('v_hatch',3.95,1.8,1.56,-0.92,1.58,-0.36,1.18,(0.72,0.82,0.92,1.02,1.06,1.05,1.0))
car('v_suv',4.7,2.0,1.86,-0.98,2.0,-0.46,1.82,(0.86,0.96,1.06,1.16,1.18,1.16,1.1),wr=0.43,base=0.34)
car('v_taxi',4.55,1.86,1.52,-0.98,1.42,-0.38,0.72,(0.74,0.82,0.92,1.02,1.04,1.02,0.96),sign=True,stripe=True)
car('v_pickup',5.1,1.96,1.82,-1.18,0.62,-0.66,0.5,(0.88,0.98,1.08,1.17,1.18,1.18,1.14),wr=0.43,base=0.36,pickup=True)
car('v_sport',4.45,1.96,1.3,-0.82,1.3,-0.02,0.62,(0.55,0.64,0.76,0.94,0.98,0.99,0.92),wr=0.37,base=0.2,spoiler=True)

# ---------------- CNG auto rickshaw ----------------
clear(); M=mats(); b=SB(); d=SB()
def nose(z,w,yf,yb,n=14):
    pts=[]
    for i in range(n):
        t=math.pi*i/(n-1)
        pts.append((-w*math.cos(t), yb-(yb-yf)*max(0,math.sin(t))**0.7, z))
    return pts
b.loft([(nose(0.5,0.3,-1.2,-0.92),None),(nose(0.62,0.38,-1.33,-0.9),None),(nose(0.95,0.43,-1.3,-0.9),None),(nose(1.12,0.45,-1.18,-0.9),None),(nose(1.18,0.45,-1.1,-0.9),None)],M['cng'])
b.rbox((0,0.15,0.42),(1.24,2.3,0.1),M['plastic'],None,0.03)
b.rbox((0,1.14,0.78),(1.38,0.52,0.66),M['cng'],None,0.14,True)
b.rbox((0,1.41,0.9),(0.9,0.02,0.26),M['plastic'],None,0.006)
for k in range(5): b.tube([(-0.42,1.43,0.8+k*0.052),(0.42,1.43,0.8+k*0.052)],[0.009,0.009],M['chrome'],None,6)
b.rbox((0.66,0.55,0.72),(0.07,0.72,0.56),M['cng'],None,0.03,True)
b.rbox((0.7,0.55,0.86),(0.012,0.6,0.07),M['canopy'],None,0.003)
b.rbox((0,0.72,0.68),(1.14,0.46,0.16),M['inside'],None,0.07,True)
b.rbox((0,0.99,1.02),(1.14,0.14,0.58),M['inside'],None,0.07,True)
for x in (-0.38,0,0.38): b.tube([(x,0.91,0.78),(x,0.91,1.28)],[0.008,0.008],M['plastic'],None,6)
b.rbox((0,-0.32,0.66),(0.42,0.44,0.13),M['inside'],None,0.06,True)
b.rbox((0,-0.1,0.95),(0.42,0.1,0.46),M['inside'],None,0.045,True)
# partition grille behind the driver
for x in (-0.6,-0.4,-0.2,0.2,0.4,0.6): b.tube([(x,0.12,0.48),(x,0.12,1.3)],[0.012,0.012],M['chrome'],None,6)
b.tube([(-0.62,0.12,1.3),(0.62,0.12,1.3)],[0.022,0.022],M['chrome'],None,8)
b.tube([(0,-1.02,0.85),(0,-0.86,1.1)],[0.035,0.03],M['plastic'],None,8)
b.tube([(-0.3,-0.82,1.1),(-0.1,-0.86,1.13),(0.1,-0.86,1.13),(0.3,-0.82,1.1)],[0.02]*4,M['chrome'],None,8)
for x in (-0.3,0.3): b.tube([(x,-0.82,1.1),(x*1.25,-0.8,1.09)],[0.032,0.032],M['plastic'],None,8)
b.rbox((0,-0.95,1.14),(0.2,0.08,0.09),M['plastic'],None,0.02,True)
# windscreen
b.quad([(-0.42,-1.08,1.19),(0.42,-1.08,1.19),(0.5,-0.9,1.78),(-0.5,-0.9,1.78)],M['glass'])
for x in (-1,1):
    b.tube([(x*0.43,-1.09,1.17),(x*0.51,-0.9,1.8)],[0.03,0.03],M['cng'],None,8)
    b.tube([(x*0.64,0.16,0.48),(x*0.62,0.16,1.82)],[0.028,0.028],M['cng'],None,8)
    b.tube([(x*0.66,1.28,1.08),(x*0.6,1.2,1.82)],[0.035,0.03],M['cng'],None,8)
    b.tube([(x*0.45,-1.1,1.0),(x*0.62,-1.04,1.28)],[0.01,0.01],M['chrome'],None,6)
    b.rbox((x*0.66,-1.04,1.32),(0.06,0.04,0.12),M['plastic'],None,0.015,True)
    b.ball((x*0.33,-1.23,0.9),0.045,M['amber'],None,10,6,(1,0.6,1))
    b.rbox((x*0.54,1.41,0.62),(0.16,0.03,0.14),M['tail'],None,0.012,True)
b.tube([(0.0,-1.12,1.2),(0.2,-1.02,1.5)],[0.009,0.006],M['plastic'],None,6)
b.tube([(-0.5,-0.9,1.8),(0.5,-0.9,1.8)],[0.03,0.03],M['cng'],None,8)
# rounded canopy
def roof(y,w,z,n=13): return [(-w+2*w*i/(n-1), y, z+0.15*max(0,math.sin(math.pi*i/(n-1)))**0.6) for i in range(n)]
rings=[(-1.0,0.5,1.74),(-0.85,0.62,1.79),(0.0,0.68,1.83),(0.9,0.68,1.83),(1.22,0.64,1.8),(1.34,0.56,1.72)]
for (ya,wa,za),(yb,wb,zb_) in zip(rings,rings[1:]):
    A=roof(ya,wa,za); B=roof(yb,wb,zb_)
    for i in range(len(A)-1):
        b.quad([A[i],A[i+1],B[i+1],B[i]],M['canopy'],None,True)
        b.quad([A[i],B[i],B[i+1],A[i+1]],M['plastic'])
for s in (-1,1):
    b.tube([(s*w,y,z) for y,w,z in rings],[0.022]*len(rings),M['cng'],None,8)
b.rbox((0,-1.02,1.83),(0.56,0.03,0.11),M['sign'],None,0.01)
b.ball((0,-1.34,0.98),0.085,M['chrome'],None,14,8,(1,0.6,1)); b.ball((0,-1.37,0.98),0.065,M['head'],None,14,8,(1,0.5,1))
b.rbox((0,-1.34,0.72),(0.34,0.015,0.11),M['plate'],None,0.004)
b.rbox((0,1.42,0.55),(0.4,0.015,0.12),M['plate'],None,0.004)
b.tube([(0.17*math.sin(0),-1.12-0.34*math.cos(t),0.28+0.34*math.sin(t)) for t in [math.pi*(0.15+0.7*i/8) for i in range(9)]],[0.05]*9,M['cng'],None,8)
for x in (-0.6,0.6): b.tube([(x,0.9-0.34*math.cos(t),0.28+0.34*math.sin(t)) for t in [math.pi*i/10 for i in range(11)]],[0.045]*11,M['plastic'],None,8)
# side gate (slides open)
for z in (0.55,0.75,0.95,1.28,1.56): d.tube([(-0.66,-0.43,z),(-0.66,0.43,z)],[0.017,0.017],M['cng' if z<1 else 'chrome'],None,8)
for i in range(7):
    y=-0.43+i*0.143
    d.tube([(-0.66,y,0.55),(-0.66,y,1.56)],[0.011,0.011],M['chrome'],None,6)
d.rbox((-0.665,0,0.72),(0.02,0.8,0.3),M['cng'],None,0.006)
b.obj('Body'); d.obj('Door',(-0.66,-0.45,0.5))
wheel('WheelF',(0,-1.12,0.28),0.28,0.16,M,5)
wheel('WheelRR',(-0.6,0.9,0.28),0.28,0.2,M,5); wheel('WheelRL',(0.6,0.9,0.28),0.28,0.2,M,5)
export(os.path.join(OUT,'v_cng.glb'))
META['v_cng']={'length':2.75,'width':1.4,'height':2.0,'seat':[0,0.72,0.32],'door':[-1.15,0,0.1],'wheel_radius':0.28,'front':1.37,'lamp_y':0.98,'lamp_x':0.0,'tris':tris()}
json.dump(META,open(os.path.join(OUT,'vehicles.json'),'w'))
print('META',{k:v['tris'] for k,v in META.items()})
