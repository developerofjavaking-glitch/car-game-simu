import bpy, bmesh, math
from mathutils import Vector
from common import *

class SB:
    """smooth mesh builder with shared vertices, named materials and bone weights"""
    def __init__(self): self.v=[]; self.w=[]; self.f=[]; self.m=[]; self.mats=[]; self.sm=[]
    def mi(self,m):
        if m not in self.mats: self.mats.append(m)
        return self.mats.index(m)
    def vert(self,p,w=None):
        self.v.append(Vector(p)); self.w.append(w); return len(self.v)-1
    def face(self,ix,m,smooth=True):
        self.f.append(list(ix)); self.m.append(self.mi(m)); self.sm.append(smooth)
    def quad(self,pts,m,w=None,smooth=False):
        self.face([self.vert(p,w) for p in pts],m,smooth)
    def loft(self,rings,m,w=None,cap0=True,cap1=True,smooth=True):
        """rings: list of (points, weights). rings are closed, ccw around the loft direction"""
        ids=[[self.vert(p,wt) for p in pts] for pts,wt in rings]
        n=len(ids[0])
        for a,b in zip(ids,ids[1:]):
            for i in range(n):
                j=(i+1)%n; self.face([a[i],a[j],b[j],b[i]],m,smooth)
        if cap0: self.face(ids[0][::-1],m,smooth)
        if cap1: self.face(ids[-1],m,smooth)
    def tube(self,path,radii,m,weights=None,n=10,caps=True,sq=(1,1)):
        rings=[]; P=[Vector(p) for p in path]
        for k,p in enumerate(P):
            d=(P[min(k+1,len(P)-1)]-P[max(k-1,0)]).normalized()
            ref=Vector((0,1,0)) if abs(d.y)<0.9 else Vector((0,0,1))
            u=ref.cross(d).normalized(); v=d.cross(u)
            r=radii[k]
            rings.append(([p+u*math.cos(2*math.pi*i/n)*r*sq[0]+v*math.sin(2*math.pi*i/n)*r*sq[1] for i in range(n)], weights[k] if weights else None))
        self.loft(rings,m,cap0=caps,cap1=caps)
    def ball(self,c,r,m,w=None,n=12,k=8,sc=(1,1,1),shape=None,keep=None):
        c=Vector(c); ids={}
        def vid(i,j):
            key=(0 if j in (0,k) else i%n, j)
            if key not in ids:
                th=math.pi*j/k; ph=2*math.pi*i/n
                p=Vector((r*sc[0]*math.sin(th)*math.cos(ph), r*sc[1]*math.sin(th)*math.sin(ph), -r*sc[2]*math.cos(th)))
                if shape: p=shape(p)
                ids[key]=self.vert(c+p,w)
            return ids[key]
        for j in range(k):
            for i in range(n):
                q=[vid(i,j),vid(i+1,j),vid(i+1,j+1),vid(i,j+1)]
                u=[]
                for x in q:
                    if x not in u: u.append(x)
                if keep and not keep(sum((self.v[x] for x in u),Vector())/len(u)-c): continue
                self.face(u,m)
    def rbox(self,c,s,m,w=None,bev=0.02,smooth=False):
        """box with chamfered edges"""
        x,y,z=c; a,b,h=s[0]/2,s[1]/2,s[2]/2; e=min(bev,a*0.6,b*0.6,h*0.6)
        def ring(zz,ins):
            A,B=a-ins,b-ins
            return [(x-A+e,y-B,zz),(x+A-e,y-B,zz),(x+A,y-B+e,zz),(x+A,y+B-e,zz),(x+A-e,y+B,zz),(x-A+e,y+B,zz),(x-A,y+B-e,zz),(x-A,y-B+e,zz)]
        self.loft([(ring(z-h,e),w),(ring(z-h+e,0),w),(ring(z+h-e,0),w),(ring(z+h,e),w)],m,smooth=smooth)
    def obj(self,name,origin=(0,0,0)):
        o=Vector(origin)
        me=bpy.data.meshes.new(name)
        me.from_pydata([tuple(p-o) for p in self.v],[],self.f)
        for m in self.mats: me.materials.append(m)
        for i,p in enumerate(me.polygons):
            p.material_index=self.m[i]; p.use_smooth=self.sm[i]
        me.update()
        if not any(self.w):
            bm=bmesh.new(); bm.from_mesh(me)
            bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=0.0008)
            bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
            bm.to_mesh(me); bm.free()
            me.set_sharp_from_angle(angle=math.radians(38))
        else:
            bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(me); bm.free()
        me.update()
        ob=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(ob); ob.location=o
        return ob
