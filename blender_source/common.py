import bpy, math
from mathutils import Vector, Matrix

def lin(h):
    h=h.lstrip('#'); c=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    return tuple((x/12.92 if x<=0.04045 else ((x+0.055)/1.055)**2.4) for x in c)

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name, color=None, rough=0.85, alpha=1.0, emit=None):
    m=bpy.data.materials.get(name)
    if m: return m
    m=bpy.data.materials.new(name); m.use_nodes=True
    nt=m.node_tree; b=nt.nodes['Principled BSDF']
    b.inputs['Roughness'].default_value=rough
    b.inputs['Metallic'].default_value=0.0
    if color is None:
        a=nt.nodes.new('ShaderNodeVertexColor'); a.layer_name='Col'
        nt.links.new(a.outputs['Color'], b.inputs['Base Color'])
    else:
        b.inputs['Base Color'].default_value=(*lin(color),1)
    if alpha<1:
        b.inputs['Alpha'].default_value=alpha; m.blend_method='BLEND'
    return m

class MB:
    """mesh builder: flat shaded, vertex colours"""
    def __init__(self): self.v=[]; self.f=[]; self.c=[]; self.mi=[]; self.mats=[]; self.w=[]
    def _mi(self, m):
        if m not in self.mats: self.mats.append(m)
        return self.mats.index(m)
    def face(self, pts, col, m=None, bone=None):
        n=len(self.v); self.v+= [tuple(p) for p in pts]
        self.f.append(list(range(n,n+len(pts))))
        self.c.append(lin(col)); self.mi.append(self._mi(m or mat('vc')))
        self.w+=[bone]*len(pts)
    def hexa(self, p, col, m=None, bone=None, skip=()):
        # p: 8 points, bottom 0-3 ccw seen from above, top 4-7
        F={'bottom':(0,3,2,1),'top':(4,5,6,7),'front':(0,1,5,4),'right':(1,2,6,5),'back':(2,3,7,6),'left':(3,0,4,7)}
        for k,ix in F.items():
            if k not in skip: self.face([p[i] for i in ix], col, m, bone)
    def box(self, c, s, col, m=None, bone=None, skip=(), top=(1.0,1.0), shift=(0,0)):
        x,y,z=c; a,b,h=s[0]/2,s[1]/2,s[2]/2; tx,ty=top; sx,sy=shift
        p=[(x-a,y-b,z-h),(x+a,y-b,z-h),(x+a,y+b,z-h),(x-a,y+b,z-h),
           (x-a*tx+sx,y-b*ty+sy,z+h),(x+a*tx+sx,y-b*ty+sy,z+h),(x+a*tx+sx,y+b*ty+sy,z+h),(x-a*tx+sx,y+b*ty+sy,z+h)]
        self.hexa(p,col,m,bone,skip)
    def tube(self, p0, p1, r0, r1, col, n=8, m=None, bone=None, caps=True):
        p0=Vector(p0); p1=Vector(p1); d=(p1-p0).normalized()
        u=d.orthogonal().normalized(); w=d.cross(u)
        ring=lambda p,r:[p+(u*math.cos(2*math.pi*i/n)+w*math.sin(2*math.pi*i/n))*r for i in range(n)]
        a=ring(p0,r0); b=ring(p1,r1)
        for i in range(n):
            j=(i+1)%n; self.face([a[i],a[j],b[j],b[i]],col,m,bone)
        if caps:
            self.face(a[::-1],col,m,bone); self.face(b,col,m,bone)
    def ball(self, c, r, col, n=10, k=6, m=None, bone=None, scale=(1,1,1)):
        c=Vector(c)
        def P(i,j):
            th=math.pi*j/k; ph=2*math.pi*i/n
            return c+Vector((r*scale[0]*math.sin(th)*math.cos(ph), r*scale[1]*math.sin(th)*math.sin(ph), -r*scale[2]*math.cos(th)))
        for j in range(k):
            for i in range(n):
                q=[P(i,j),P(i+1,j),P(i+1,j+1),P(i,j+1)]
                if j==0: q=[q[0],q[2],q[3]]
                elif j==k-1: q=q[:3]
                self.face(q,col,m,bone)
    def obj(self, name, origin=(0,0,0), parent=None):
        o=Vector(origin)
        me=bpy.data.meshes.new(name)
        me.from_pydata([tuple(Vector(p)-o) for p in self.v], [], self.f)
        for m in self.mats: me.materials.append(m)
        ca=me.color_attributes.new('Col','FLOAT_COLOR','CORNER')
        li=0
        for pi,poly in enumerate(me.polygons):
            poly.material_index=self.mi[pi]
            for _ in poly.loop_indices:
                ca.data[li].color=(*self.c[pi],1); li+=1
        me.update()
        ob=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(ob)
        ob.location=o
        if parent:
            ob.parent=parent; ob.location=o-parent.location
        return ob

def export(path, anim=False):
    kw=dict(filepath=path, export_format='GLB', export_yup=True, export_apply=False,
            export_animations=anim)
    if anim:
        kw.update(export_animation_mode='ACTIONS', export_force_sampling=True, export_anim_slide_to_zero=True)
    bpy.ops.export_scene.gltf(**kw)

def tris():
    return sum(len(p.vertices)-2 for o in bpy.context.scene.objects if o.type=='MESH' for p in o.data.polygons)
