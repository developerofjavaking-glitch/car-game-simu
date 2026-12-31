import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
from common import *
from smooth import SB
from mathutils import Matrix, Vector, Quaternion
OUT=sys.argv[-1]
FPS=30

def build(name, female):
    reset(); bpy.context.scene.render.fps=FPS
    M=lambda n,c,r=0.8: mat(n,c,r)
    skin=M('skin','#b9896c',0.55); shirt=M('shirt','#c9433a' if not female else '#7a4fb0'); pants=M('pants','#2f4a6e')
    hair=M('hair','#17100d',0.45); shoes=M('shoes','#eceae4',0.5); sole=M('sole','#23201d'); white=M('eyewhite','#f4f1ec',0.2)
    iris=M('iris','#3a2414',0.15); lips=M('lips','#9c5750',0.4); trim=M('trim','#202634'); metal=M('metal','#c9cdd4',0.3)
    sh=0.188 if female else 0.218; hipw=0.1
    bones={'hips':((0,0,0.95),(0,0,1.08),None),'spine':((0,0,1.08),(0,0,1.46),'hips'),'head':((0,0,1.5),(0,0,1.76),'spine')}
    for s,x in (('L',1),('R',-1)):
        bones['arm.'+s]=((x*sh,0,1.42),(x*(sh+0.035),0,1.13),'spine')
        bones['fore.'+s]=((x*(sh+0.035),0,1.13),(x*(sh+0.055),0,0.83),'arm.'+s)
        bones['thigh.'+s]=((x*hipw,0,0.94),(x*hipw,0,0.52),'hips')
        bones['shin.'+s]=((x*hipw,0,0.52),(x*hipw,0,0.08),'thigh.'+s)
    b=SB()
    def W(*p): return dict(p)
    def ell(z,a,bb,cy=0.0,n=16,flat=2.3):
        pts=[]
        for i in range(n):
            t=2*math.pi*i/n; c,sn=math.cos(t),math.sin(t)
            pts.append((a*math.copysign(abs(c)**(2/flat),c), cy+bb*math.copysign(abs(sn)**(2/flat),sn), z))
        return pts
    # torso: (z, half width, half depth, y offset, hips weight)
    if female:
        T=[(0.88,0.12,0.085,0,1),(0.95,0.165,0.11,0.008,1),(1.03,0.135,0.092,0,0.8),(1.1,0.112,0.08,0,0.45),(1.18,0.12,0.088,0,0.1),
           (1.27,0.138,0.102,-0.012,0),(1.33,0.15,0.11,-0.02,0),(1.4,0.165,0.092,-0.004,0),(1.45,0.155,0.072,0.004,0),(1.49,0.07,0.052,0.004,0)]
    else:
        T=[(0.88,0.12,0.085,0,1),(0.95,0.155,0.1,0.004,1),(1.03,0.142,0.092,0,0.8),(1.1,0.138,0.09,0,0.45),(1.18,0.15,0.098,0,0.1),
           (1.27,0.172,0.11,-0.006,0),(1.35,0.19,0.115,-0.008,0),(1.42,0.198,0.1,0,0),(1.47,0.165,0.078,0.004,0),(1.505,0.08,0.056,0.004,0)]
    low=[t for t in T if t[0]<=1.04]; up=[t for t in T if t[0]>=1.03]
    b.loft([(ell(z,a*1.02,c*1.04,cy),W(('hips',h),('spine',1-h))) for z,a,c,cy,h in low],pants)
    b.loft([(ell(z,a*1.04,c*1.05,cy),W(('hips',h),('spine',1-h))) for z,a,c,cy,h in up],shirt)
    # belt, buckle, pockets, zip, collar, hood
    b.loft([(ell(1.02,T[2][1]*1.08,T[2][2]*1.11),W(('hips',0.8),('spine',0.2))),(ell(1.055,T[2][1]*1.07,T[2][2]*1.1),W(('hips',0.7),('spine',0.3)))],trim,cap0=False,cap1=False)
    b.rbox((0,-T[2][2]*1.13,1.037),(0.045,0.012,0.032),metal,W(('hips',0.75),('spine',0.25)),0.005)
    for x in (-0.085,0.085): b.rbox((x,0.108,0.95),(0.07,0.012,0.08),trim,W(('hips',1)),0.006)
    fy=-(T[6][2]*1.05-T[6][3])
    b.tube([(0,-0.103,1.1),(0,fy-0.004,1.33),(0,-0.082,1.45)],[0.006,0.006,0.006],metal,[W(('spine',1))]*3,6)
    b.tube([(math.cos(t)*0.07,math.sin(t)*0.06+0.004,1.5+0.012*math.sin(t)) for t in [i*math.pi/8 for i in range(17)]],[0.014]*17,trim,[W(('spine',1))]*17,6,False)
    b.ball((0,0.085,1.43),0.09,shirt,W(('spine',1)),12,8,(1.3,0.65,0.85))
    # neck
    b.tube([(0,0.006,1.47),(0,0.0,1.55),(0,-0.004,1.6)],[0.052 if female else 0.062,0.048 if female else 0.056,0.05],skin,
           [W(('spine',1)),W(('spine',0.4),('head',0.6)),W(('head',1))],12)
    # head
    def shape(p):
        x,y,z=p
        if z<0:
            k=min(1,-z/0.13); x*=1-(0.34 if female else 0.24)*k*k
            if y<0: y*=1-0.08*k
        if y<0: y*=0.93
        return Vector((x,y,z))
    H=Vector((0,-0.004,1.66)); hw=W(('head',1))
    b.ball(H,0.112,skin,hw,24,18,(0.93,1.0,1.17),shape)
    for x in (-0.037,0.037):
        b.ball((x,-0.094,1.672),0.0135,white,hw,10,7,(1.35,0.7,0.9))
        b.ball((x,-0.1035,1.672),0.0068,iris,hw,8,6)
        b.tube([(x-0.02,-0.101,1.682),(x,-0.108,1.687),(x+0.02,-0.101,1.682)],[0.0028,0.0032,0.0028],skin,[hw]*3,6)
        b.tube([(x-0.024,-0.1,1.698),(x,-0.108,1.704),(x+0.025,-0.098,1.699)],[0.004,0.005,0.0025],hair,[hw]*3,6)
    b.tube([(0,-0.101,1.682),(0,-0.112,1.652),(0,-0.119,1.636),(0,-0.104,1.63)],[0.008,0.01,0.015,0.009],skin,[hw]*4,10)
    for x in (-0.011,0.011): b.ball((x,-0.106,1.633),0.008,skin,hw,8,6)
    b.tube([(-0.026,-0.094,1.599),(-0.01,-0.103,1.602),(0,-0.103,1.6),(0.01,-0.103,1.602),(0.026,-0.094,1.599)],[0.002,0.0055,0.005,0.0055,0.002],lips,[hw]*5,8)
    b.tube([(-0.022,-0.095,1.595),(0,-0.102,1.588),(0.022,-0.095,1.595)],[0.002,0.0065,0.002],lips,[hw]*3,8)
    for x in (-0.106,0.106):
        b.ball((x,0.008,1.655),0.028,skin,hw,10,8,(0.4,0.8,1.15))
        b.ball((x*1.05,0.004,1.655),0.014,lips if False else skin,hw,8,6,(0.4,0.7,1.1))
    # hair cap with a hairline
    def cap(p): 
        front=-p.y/0.12
        return p.z > (0.058 if front>0.55 else (0.02 if front>0.1 else -0.055 if female else -0.03))
    b.ball(H+Vector((0,0.008,0.008)),0.12,hair,hw,28,20,(0.97,1.03,1.17),shape,cap)
    if female:
        path=[(0,0.07,1.73),(0,0.125,1.66),(0,0.13,1.55),(0,0.125,1.44),(0,0.13,1.33)]
        b.tube(path,[0.075,0.08,0.07,0.055,0.012],hair,[hw,hw,W(('head',0.7),('spine',0.3)),W(('spine',1)),W(('spine',1))],14,True,(1.25,0.55))
        for x in (-1,1):
            b.tube([(x*0.07,-0.07,1.755),(x*0.108,-0.035,1.68),(x*0.108,-0.01,1.58),(x*0.095,0.0,1.52)],[0.022,0.022,0.018,0.004],hair,[hw]*4,8)
        for x in (-0.108,0.108): b.ball((x,0.006,1.622),0.008,metal,hw,8,6)
    else:
        # soft swept quiff and sideburns
        b.ball((0.008,-0.045,1.772),0.062,hair,hw,18,12,(1.35,1.15,0.62))
        b.ball((-0.028,-0.066,1.768),0.038,hair,hw,14,10,(1.25,1.0,0.75))
        b.ball((0.012,0.01,1.775),0.075,hair,hw,18,12,(1.2,1.35,0.5))
        for x in (-0.104,0.104): b.ball((x,-0.026,1.688),0.02,hair,hw,10,8,(0.35,0.9,1.5))
    for s,x in (('L',1),('R',-1)):
        A='arm.'+s; F='fore.'+s; TH='thigh.'+s; SN='shin.'+s
        k=0.86 if female else 1.0
        sx=x*sh
        # arm: shoulder to wrist, weights blend at the elbow
        b.tube([(sx*0.78,0,1.43),(sx*1.02,0,1.425),(x*(sh+0.012),0,1.33),(x*(sh+0.025),0,1.22),(x*(sh+0.035),0,1.145),(x*(sh+0.036),0,1.115),(x*(sh+0.042),0,1.05),(x*(sh+0.048),0,0.975)],
               [0.04*k,0.054*k,0.049*k,0.046*k,0.042*k,0.042*k,0.043*k,0.037*k],shirt,
               [W(('spine',0.6),(A,0.4)),W((A,0.85),('spine',0.15)),W((A,1)),W((A,1)),W((A,0.7),(F,0.3)),W((A,0.3),(F,0.7)),W((F,1)),W((F,1))],12)
        b.tube([(x*(sh+0.047),0,0.99),(x*(sh+0.048),0,0.955)],[0.04*k,0.04*k],trim,[W((F,1))]*2,12)
        b.tube([(x*(sh+0.048),0,0.965),(x*(sh+0.053),0,0.9),(x*(sh+0.057),0,0.845)],[0.031*k,0.025*k,0.02*k],skin,[W((F,1))]*3,10)
        hx=x*(sh+0.058); hw_=W((F,1))
        b.rbox((hx,-0.002,0.805),(0.03*k,0.072*k,0.08*k),skin,hw_,0.012,True)
        for i,(yy,ln) in enumerate(((-0.026,0.058),(-0.008,0.066),(0.01,0.062),(0.027,0.048))):
            b.tube([(hx,yy*k,0.772),(hx-x*0.004,yy*k,0.772-ln*0.55),(hx-x*0.012,yy*k,0.772-ln)],[0.0095*k,0.0088*k,0.007*k],skin,[hw_]*3,6)
        b.tube([(hx-x*0.004,-0.03*k,0.825),(hx-x*0.014,-0.052*k,0.795),(hx-x*0.018,-0.056*k,0.765)],[0.013*k,0.0105*k,0.0075*k],skin,[hw_]*3,6)
        # leg
        lx=x*hipw
        b.tube([(lx,0.004,0.975),(lx,0.004,0.88),(lx,0,0.74),(lx,0,0.6),(lx,-0.004,0.535),(lx,-0.004,0.505),(lx,0.01,0.4),(lx,0.006,0.25),(lx,0.004,0.11)],
               [0.085*k,0.092*k,0.075*k,0.06,0.056,0.056,0.058*k,0.046,0.043],pants,
               [W(('hips',0.8),(TH,0.2)),W((TH,0.85),('hips',0.15)),W((TH,1)),W((TH,1)),W((TH,0.7),(SN,0.3)),W((TH,0.3),(SN,0.7)),W((SN,1)),W((SN,1)),W((SN,1))],14)
        sw=W((SN,1))
        def foot(z,a,f,back,n=16):
            return [(lx+a*math.cos(t), (f if math.sin(t)<0 else back)*math.sin(t)-0.0, z) for t in [2*math.pi*i/n for i in range(n)]]
        b.loft([(foot(0.0,0.058,0.155,0.072),sw),(foot(0.03,0.062,0.162,0.076),sw)],sole)
        b.loft([(foot(0.03,0.059,0.157,0.073),sw),(foot(0.065,0.056,0.145,0.07),sw),(foot(0.09,0.05,0.095,0.062),sw),(foot(0.125,0.046,0.05,0.052),sw)],shoes)
        for i in range(3):
            b.tube([(lx-0.026,-0.052-i*0.022,0.097-i*0.009),(lx+0.026,-0.052-i*0.022,0.097-i*0.009)],[0.0045,0.0045],trim,[sw]*2,5)
    ob=b.obj(name+'_mesh')
    arm=bpy.data.armatures.new('Rig'); rig=bpy.data.objects.new('Rig',arm)
    bpy.context.scene.collection.objects.link(rig); bpy.context.view_layer.objects.active=rig
    bpy.ops.object.mode_set(mode='EDIT')
    for n,(h,t,p) in bones.items():
        eb=arm.edit_bones.new(n); eb.head=h; eb.tail=t
        if p: eb.parent=arm.edit_bones[p]
    bpy.ops.object.mode_set(mode='OBJECT')
    groups={n:ob.vertex_groups.new(name=n) for n in bones}
    for i,w in enumerate(b.w):
        for n,v in (w or {}).items():
            if v>0.001: groups[n].add([i],v,'REPLACE')
    ob.parent=rig; md=ob.modifiers.new('Armature','ARMATURE'); md.object=rig
    animate(rig)
    export(os.path.join(OUT,name+'.glb'),anim=True)
    print('CHAR',name,tris(),len(bpy.data.actions))

def animate(rig):
    pb=rig.pose.bones
    R={b.name:b.bone.matrix_local.to_3x3() for b in pb}
    for b in pb: b.rotation_mode='QUATERNION'
    rig.animation_data_create()
    X=Vector((1,0,0)); Y=Vector((0,1,0)); Z=Vector((0,0,1))
    def q(axis,deg): return Quaternion(axis,math.radians(deg))
    def action(name, frames, fn):
        act=bpy.data.actions.new(name); rig.animation_data.action=act
        for f in frames:
            t=(f-frames[0])/max(1,frames[-1]-frames[0])
            P=fn(t)
            for b in pb:
                v=P.get(b.name,{})
                sw=v.get('sw',0); out=v.get('out',0); tw=v.get('tw',0)
                side=1 if b.name.endswith('.L') else -1
                if b.name.startswith(('arm','fore','thigh')): Q=q(Y,-side*out)@q(X,-sw)@q(Z,tw)
                elif b.name.startswith('shin'): Q=q(X,sw)
                else: Q=q(Z,tw)@q(Y,out)@q(X,sw)
                M=R[b.name]
                b.rotation_quaternion=(M.inverted()@Q.to_matrix()@M).to_quaternion()
                b.keyframe_insert('rotation_quaternion',frame=f)
                if b.name=='hips':
                    b.location=M.inverted()@Vector(v.get('pos',(0,0,0)))
                    b.keyframe_insert('location',frame=f)
        tr=rig.animation_data.nla_tracks.new(); tr.name=name
        tr.strips.new(name,int(frames[0]),act); tr.mute=True
        rig.animation_data.action=None
    s=math.sin; c=math.cos; TAU=2*math.pi
    def both(P,key,l,r):
        P[key+'.L']=l; P[key+'.R']=r
    def idle(t):
        b=s(t*TAU)
        P={'spine':{'sw':1.5*b},'head':{'sw':-1*b,'tw':4*s(t*TAU)},'hips':{'pos':(0,0,0.006*b)}}
        both(P,'arm',{'out':7+b,'sw':2*b},{'out':7+b,'sw':2*b}); both(P,'fore',{'sw':12},{'sw':12})
        return P
    def gait(t, leg, knee, arm, elbow, lean, bob, tw):
        a=t*TAU
        P={'hips':{'pos':(0,0,bob*abs(c(a))-bob*0.6),'tw':tw*s(a)},'spine':{'sw':lean,'tw':-tw*1.6*s(a)},'head':{'sw':-lean*0.7}}
        for side,ph in (('L',0),('R',math.pi)):
            th=leg*s(a+ph)
            P['thigh.'+side]={'sw':th+lean*0.3}
            P['shin.'+side]={'sw':6+knee*max(0,c(a+ph))**1.3}
            P['arm.'+side]={'sw':-arm*s(a+ph),'out':7}
            P['fore.'+side]={'sw':elbow+arm*0.35*max(0,-s(a+ph))}
        return P
    action('idle', list(range(0,61,5)), idle)
    action('walk', list(range(0,31,2)), lambda t:gait(t,30,55,26,18,4,0.045,5))
    action('run', list(range(0,21,1)), lambda t:gait(t,48,95,48,80,14,0.09,8))
    def keys(table):
        def fn(t):
            for i in range(len(table)-1):
                t0,a=table[i]; t1,b=table[i+1]
                if t0<=t<=t1:
                    u=(t-t0)/(t1-t0) if t1>t0 else 0; u=u*u*(3-2*u); out={}
                    for k in set(a)|set(b):
                        va=a.get(k,{}); vb=b.get(k,{}); d={}
                        for kk in set(va)|set(vb):
                            x=va.get(kk,(0,0,0) if kk=='pos' else 0); y=vb.get(kk,(0,0,0) if kk=='pos' else 0)
                            d[kk]=tuple(p+(q_-p)*u for p,q_ in zip(x,y)) if kk=='pos' else x+(y-x)*u
                        out[k]=d
                    return out
            return table[-1][1]
        return fn
    def pose(thigh=(0,0),shin=(0,0),arm=(0,0),fore=(10,10),out=(7,7),spine=0,hips=0,pos=(0,0,0),head=0,tw=0):
        P={'spine':{'sw':spine,'tw':tw},'hips':{'sw':hips,'pos':pos},'head':{'sw':head}}
        for i,side in enumerate('LR'):
            P['thigh.'+side]={'sw':thigh[i]}; P['shin.'+side]={'sw':shin[i]}
            P['arm.'+side]={'sw':arm[i],'out':out[i]}; P['fore.'+side]={'sw':fore[i]}
        return P
    R24=list(range(0,25,2))
    action('jump', R24, keys([(0,pose()),(0.18,pose((45,45),(80,80),(-40,-40),(20,20),spine=18,pos=(0,0,-0.22))),
        (0.45,pose((35,-5),(70,25),(140,140),(25,25),out=(20,20),spine=-5)),(0.75,pose((50,30),(75,55),(60,60),(30,30),out=(40,40))),
        (1,pose((15,15),(25,25),(0,0),pos=(0,0,-0.06)))]))
    def swim(t):
        a=t*TAU
        P={'hips':{'sw':78,'pos':(0,0,0.15+0.03*s(a*2)),'tw':0},'spine':{'sw':-6,'tw':12*s(a)},'head':{'sw':-55}}
        for side,ph in (('L',0),('R',math.pi)):
            u=((a+ph)/TAU)%1.0
            P['arm.'+side]={'sw':180*c((a+ph)) if False else (u*360)%360,'out':14}
            P['fore.'+side]={'sw':20+40*max(0,s(a+ph))}
            P['thigh.'+side]={'sw':18*s(a*3+ph)}; P['shin.'+side]={'sw':20+15*s(a*3+ph+1)}
        return P
    action('swim', list(range(0,37,2)), swim)
    def tread(t):
        a=t*TAU
        P=pose((25+15*s(a),25-15*s(a)),(55,55),(45+12*s(a),45+12*s(a)),(40,40),out=(45+15*c(a),45+15*c(a)),spine=8)
        P['hips']['pos']=(0,0,0.04*s(a))
        return P
    action('tread', list(range(0,41,4)), tread)
    action('punch', list(range(0,15,1)), keys([(0,pose(arm=(30,30),fore=(100,100))),(0.3,pose((10,-10),(10,15),(35,-25),(110,120),tw=-25)),
        (0.55,pose((-15,20),(5,20),(30,95),(120,0),spine=12,tw=28)),(1,pose(arm=(20,20),fore=(80,80)))]))
    action('door', list(range(0,31,2)), keys([(0,pose()),(0.3,pose(arm=(0,75),fore=(10,20),spine=12)),
        (0.6,pose((-8,12),(10,15),(0,40),(10,90),spine=-6,tw=-20)),(1,pose(arm=(10,10),fore=(30,30)))]))
    sit=pose((88,88),(78,78),(55,55),(35,35),out=(8,8),spine=-6,pos=(0,0,-0.42))
    action('sit', [0,10,20], lambda t:sit)
    lying=pose((25,5),(40,10),(100,130),(20,30),out=(55,70),hips=-88,pos=(0,0.55,-0.82),head=10)
    air=pose((50,20),(60,30),(120,90),(30,40),out=(50,60),hips=-40,pos=(0,0.25,-0.25),head=25)
    action('fall', R24, keys([(0,sit),(0.35,air),(0.8,lying),(1,lying)]))
    action('getup', list(range(0,31,2)), keys([(0,lying),(0.35,pose((95,95),(110,110),(-30,-30),(20,20),out=(25,25),hips=-30,spine=30,pos=(0,0.15,-0.68))),
        (0.7,pose((70,20),(110,70),(30,30),(30,30),spine=35,pos=(0,0,-0.38))),(1,pose())]))
    action('die', list(range(0,31,2)), keys([(0,pose()),(0.3,pose((10,10),(45,45),(-20,-20),spine=-20,head=-20,pos=(0,0,-0.2))),(0.75,air),(1,lying)]))
    for b in pb: b.rotation_quaternion=(1,0,0,0); b.location=(0,0,0)

build('char_male',False)
build('char_female',True)
