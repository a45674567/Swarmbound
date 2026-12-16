"""Rebuild both insect LODs with Blender 4.3. From the repository root run
blender -b --factory-startup --python tools/insects.py
Model in game coordinates (+X anterior, Y up) then convert to Blender Z up.
"""
from math import sin, cos, pi
from pathlib import Path
import bpy
from mathutils import Vector as V

OUT = Path(__file__).resolve().parents[1] / "godot" / "art"
TAU = pi * 2
BLACK = "100f19"
DARK = "241a20"
BRASS = "ce903b"
BONE = "f4d58a"
NAVY = "152c41"
SHELL = ["199f90","ffa61a","d8620d","226fce","ffcb19","4477ad","8fce17","11acc6"]

def rgb(hexcode):
    return tuple(int(hexcode[i:i+2],16)/255 for i in (0,2,4))

def tint(col, mult):
    return tuple(min(1.,c*mult) for c in (rgb(col) if isinstance(col,str) else col))

class Sculpt:
    def __init__(self):
        self.v, self.f, self.color, self.uv = [], [], [], []

    def point(self, p, col, style=0, u=0):
        x,y,z = p
        self.v.append((x,-z,y))
        self.color.append((*tint(col,1.),1.))
        self.uv.append((style, u))
        return len(self.v)-1

    def bridge(self, a, b, closed=True):
        for i in range(0 if closed else 1,len(a)):
            self.f.append((a[i-1],a[i],b[i],b[i-1]))

    def finish(self, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.v, [], self.f)
        mesh.update()
        uv = mesh.uv_layers.new()
        uv.data.foreach_set('uv', [f for l in mesh.loops for f in self.uv[l.vertex_index]])
        colors = mesh.color_attributes.new("Paint","BYTE_COLOR","POINT")
        colors.data.foreach_set("color_srgb",[f for col in self.color for f in col])
        for p in mesh.polygons:
            p.use_smooth = True
        obj = bpy.data.objects.new(name,mesh)
        bpy.context.collection.objects.link(obj)
        print(name,len(self.v),"vertices")

# Sweep arbitrary, tapered cross sections along a centre line.
def tube(points, col, sides=None, style=0, flat=1):
    n = sides or (9 if high else 5)
    path = [V(p[:3]) for p in points]
    basis = V((0,1,0))
    for j,p in enumerate(path):
        axis = (path[min(j+1,len(path)-1)]-path[max(0,j-1)]).normalized()
        if abs(axis.dot(basis))>.97:
            basis=V((0,0,1)) if abs(axis.z)<.95 else V((1,0,0))
        lateral = axis.cross(basis).normalized()
        basis = lateral.cross(axis)
        r = points[j][3]
        ring = []
        for i in range(n):
            t = TAU*i/n
            c = col[j] if isinstance(col,list) else col
            ring.append(m.point(p+(basis*flat*cos(t)+lateral*sin(t))*r,tint(c,.86+.14*cos(t)),style,j/len(path)))
        if j:
            m.bridge(last,ring)
        last = ring

def bead(p,r,col,style=0,n=None):
    x,y,z = p
    a,b,c = r
    n = n or (16 if high else 8)
    for i in range(n//2+1):
        t = pi*i/(n//2)
        ring = []
        for j in range(n):
            q = TAU*j/n
            h,w = cos(q)*sin(t),sin(q)*sin(t)
            ring.append(m.point((x-a*cos(t),y+b*h,z+c*w),tint(col,.84+.16*h),style,i/n))
        if i:
            m.bridge(last,ring)
        last=ring

def plate(x,y,length,h,w,col, taper=0, style=0, crest=0):
    # Bevelled carapace with a flat ventral face, flared collar and raised dorsal keel.
    sections = [(-1,.035),(-.98,.37),(-.87,.68),(-.54,.925),(-.14,1),
                (.42,.97),(.77,.85),(.95,.62),(1,.29),(1.01,.02)]
    if not high:
        sections=sections[::2]+sections[-1:]
    n=24 if high else 10
    for i,(u,r) in enumerate(sections):
        ring=[]
        for j in range(n):
            a=TAU*j/n
            q=cos(a)
            ry = q*(1 if q>0 else .7)+crest*max(q,0)**12
            c=tint(col,(.77+.23*q)*(.59 if i in [0,len(sections)-1] else 1.))
            ring.append(m.point((x+u*length,y+ry*h*r,sin(a)*w*r*(1.+u*taper)),c,style,u))
        if i:
            m.bridge(last,ring)
        last=ring

def wingcases(k,col):
    # Separate left/right elytra. Radial grooves follow each shell to its apex.
    length,height,width={2:(.301,.172,.177),5:(.306,.205,.217),6:(.29,.255,.255),7:(.34,.135,.191)}[k]
    cx,cy=-.201,.041
    plate(cx,cy-.023,length,height*.61,width*.967,DARK)
    rows,cols=(48,56) if high else (13,16)
    for s in [-1,1]:
        for i in range(rows+1):
            t=i/rows
            u=-cos(t*2.44)
            r=sin(t*2.44)
            x=cx+u*length*1.14+.041
            ring=[]
            for j in range(cols+1):
                f=j/cols
                a=.013+f*1.79
                rib=cos(f*TAU*(9 if k==2 else 7))
                scale=r*(1.+(.001 if k==6 else .012)*rib)
                y=cy+height*scale*cos(a)
                z=s*(.001+width*scale*sin(a))
                c=tint(col,(.96+.04*rib)*(.69+.31*cos(a)))
                if k==6:
                    for tx,ty,rad in [(.27,.31,.108),(.525,.149,.097),(.49,.586,.122),(.74,.356,.125),(.79,.809,.089)]:
                        if ((t-tx)*1.55)**2+(f-ty)**2 < rad*rad:
                            c=BLACK
                if k==7 and (f>.92 or .41<f<.475):
                    c=BONE if f>.92 else "35eff9"
                if j==0 or j==cols or i==rows:
                    c=BLACK
                ring.append(m.point((x,y,z),c,0,f))
            if s<0:
                ring.reverse()
            if i:
                m.bridge(last,ring,False)
            last=ring
    # Central scutellum locks into the elytra.
    plate(.034,cy+height*.71,.080,.025,.046,NAVY,-.03)

def tail(k,col):
    if k in (2,5,6,7):
        wingcases(k,col)
        return
    bee=k in (1,4)
    if k==1:
        profile=[(-.54,.008),(-.475,.102),(-.401,.156),(-.31,.17),(-.215,.148),(-.132,.071)]
    elif k==4:
        profile=[(-.636,.005),(-.53,.074),(-.448,.123),(-.34,.139),(-.234,.113),(-.125,.023)]
    else:
        # Overlapping scutes, flared on the lower edge like a leaf tip.
        plate(-.155,.058,.08,.062,.06,col,crest=.2)
        plate(-.361,.074,.196,.118,.111,tint(col,.36))
        for x,rad,front in [(-.558,.058,.18),(-.487,.176,.216),(-.36,.209,.184),(-.26,.172,.045)]:
            armor(x,.089,.118,rad,front,col)
        return
    for i,((x0,r0),(x1,r1)) in enumerate(zip(profile,profile[1:])):
        seg=col if not bee or i%2 else DARK
        extent=x1-x0
        tube([(x0-.003,.066,0,r0*.9),(x0+.003,.066,0,r0*1.035),
              (x0+extent*.53,.069,0,(r0+r1)*.542),(x1,.061,0,r1),(x1+.007,.061,0,r1*.89)],
             [BLACK,tint(seg,1.24),seg,tint(seg,.79),BLACK],32 if high else 12)
    if bee:
        tube([(-.48,.063,0,.031),(-.59,.055,0,.018),(-.68,.024,0,.0001)],BLACK)

def armor(x,y,length,r,end,col,stretch=1.0):
    sides=32 if high else 12
    # A dark undercut, gold bevel, and convex crown with a central ridge.
    for i,(t,width,shade) in enumerate([(0,.84,NAVY),(.01,.993,BONE),(.053,1,tint(col,1.37)),
                                        (.36,1.058,col),(.83,1,tint(col,.72)),(1,.913,NAVY)]):
        ring=[]
        for j in range(sides):
            a=j*TAU/sides
            q=cos(a)
            rad=(r+(end-r)*t)*width
            edge=max(0,1-abs(q+.16)*1.79)
            px=x+t*length-r*(.392*edge+.02*q*q)*(1-t*.81)
            py=y+rad*(q*(1 if q>0 else .71)+.087*max(0,q)**12)*stretch
            ring.append(m.point((px,py,rad*sin(a)),tint(shade,.76+.24*q),.5,t))
        if i:
            m.bridge(last,ring)
        last=ring

def head(k,col):
    bee=k in (1,4)
    wide=k in (3,5)
    w=.17 if wide else (.147 if k in [0,1,4] else .124)
    h=w*.85
    base=col if k in [0,3,5] else (NAVY if k==7 else DARK)
    plate(.31,.059,.15,h,w,base,-.13,crest=.085)
    plate(.417,.045,.068,.07,w*.71,col,-.24)
    # Angular forehead shield. Two sloped cheek ridges frame the compound eyes.
    for s in [-1,1]:
        for i,(x,y,width,drop) in enumerate([(.152,.146,.066,.035),(.19,.19,.111,.039),
                                             (.282,.223,.141,.058),(.385,.188,.125,.063),
                                             (.46,.12,.075,.044),(.497,.057,.004,.018)]):
            row=[]
            for f in (0,.11,.64,.95,1.):
                point=(x-.047*f,y-drop*f-.017*min(f*9,1),width*s*f)
                row.append(m.point(point, BONE if f==1 else tint(col,1.22 if f in (0,.95) else .85)))
            if s<0:
                row.reverse()
            if i:
                m.bridge(last,row,False)
            last=row
        size=.087 if bee else (.05 if k in (2,5,6,7) else .064)
        pos=(.353,.085,w*.921*s)
        start=len(m.v)
        bead(pos,(size*1.21,size*.82,.033),BRASS if bee or k==7 else tint(base,1.22))
        bead((pos[0]+.005,pos[1],pos[2]+s*.009),(size*1.23,size*.779,.038),BLACK,1,24 if high else 10)
        for idx in range(start,len(m.v)):
            x,z,y=m.v[idx]
            m.v[idx]=(x,z+s*(x-.353)*.29,y-.44*(x-.353))
        if k in (2,6,7):
            bead((.391,.044,s*w*.87),(.028,.02,.015),BONE)
        reach=.205 if k==3 else (.149 if k in [0,2] else .097)
        root=.436
        enamel=BONE if k==3 else (tint(col,.88) if k==0 else NAVY)
        tube([(root-.048,.027,w*s*.58,.023),(root+.012,.012,w*s*.68,.048),
              (root+reach*.61,-.029,w*s*.74,.034),(root+reach*.91,-.077,w*s*.47,.018),
              (root+reach,-.122,.014*s,.0002)],enamel,flat=.87)
        if k in [0,3] or high:
            for i in range(3):
                x=root+(.24+i*.181)*reach
                y=-.009-.017*i
                tube([(x,y,w*s*.55,.014),(x+.021,y-.013,w*s*.219,.0003)],enamel,5)
        if high:
            tube([(.402,.007,.062*s,.009),(.442,-.015,.07*s,.006),(.471,-.028,.042*s,.002)],BRASS,6)
    if k==5:
        tube([(.347,.118,0,.064),(.424,.156,0,.063),(.494,.209,0,.045),
              (.524,.269,0,.04),(.521,.347,0,.034),(.49,.412,0,.001)],NAVY,20 if high else 10)
        for s in [-1,1]:
            tube([(.521,.312,0,.029),(.528,.347,.054*s,.033),
                  (.517,.365,.098*s,.028),(.486,.415,.129*s,.018),(.455,.454,.118*s,.0001)],NAVY,12)
        tube([(.069,.245,0,.079),(.118,.334,0,.049),(.212,.372,0,.027),(.298,.352,0,.001)],base,12)

def thorax(k,col):
    plate(.032,.034,.192,.123,.126,NAVY)
    r=.18 if k==5 else .151
    if k in (0,3,4):
        armor(-.084,.041,.117,.115,r,col)
        armor(.027,.059,.14,r,.084,col)
    else:
        armor(.014,.036,.195,r*1.16,r*.65,col)
    for s in [-1,1]:
        for j in range(3):
            bead((-.081+.105*j,.002,.094*s),(.058,.053,.048),tint(col,.54),n=10 if high else 6)
        if k in (1,4,6,7):
            tube([(.063,.062,.123*s,.01),(.079,.148,.101*s,.02),(.089,.179,.007*s,.014)],BONE if k>4 else BLACK)
    if k==1:
        # The bee has a golden collar with pointed scales.
        for i in range(12 if high else 6):
            a=TAU*i/(12 if high else 6)
            tube([(.101,.05+cos(a)*.091,sin(a)*.096,.041),
                  (.068,.06+cos(a)*.172,sin(a)*.166,.028),
                  (.011,.06+cos(a)*.19,sin(a)*.181,.0003)],"ffc444",6)

def leg(profile,shade):
    # Normalized to unit length. Godot positions the ends on moving joints.
    n=10 if high else 6
    for i,(x,r,c) in enumerate(profile):
        row=[]
        for j in range(n):
            a=j*TAU/n
            q=cos(a)
            flared=.14*max(q,0)**3 if i==2 else 0
            row.append(m.point((x-flared,r*q,r*sin(a)*.83),tint(shade if c=='shell' else c,.82+.18*q)))
        if i:
            m.bridge(last,row)
        last=row

def antenna():
    tube([(0,0,0,.012),(.025,.136,0,.017),(.038,.183,0,.015)],NAVY)
    for j in range(6):
        def p(t,r):
            return (.038+.253*t,.183+.026*t-.131*t*t,.124*t,r)
        r=.02 if j<5 else .023
        tube([p(j/6,.009),p((j+.13)/6,r),p((j+.93)/6,r*.79),p((j+1)/6,.001 if j==5 else .01)],
             [BRASS,"487179",NAVY,BRASS],8 if high else 5)

for high in (False,True):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for k,col in enumerate(SHELL):
        m=Sculpt()
        tail(k,col)
        thorax(k,col)
        head(k,col)
        m.finish("Body"+str(k))
    m=Sculpt()
    for j in range(-2,3):
        z=j*.076
        y=.207-.017*abs(j)
        tube([(-.058,y,z,.046),(-.102,y+.09,z*1.13,.032),(-.148,y+.22-.03*abs(j),z*1.36,.001)],
             [BRASS,BONE,BRASS],10)
    m.finish("Crown")
    m=Sculpt()
    antenna()
    m.finish("Antenna")
    for key,profile in {
        "Femur":[(-.08,.005,BLACK),(0,.024,NAVY),(.25,.043,BRASS),(.29,.046,"shell"),
                 (.74,.041,"shell"),(.87,.023,NAVY),(1,.019,BLACK),(1.01,.001,BLACK)],
        "Shin":[(-.06,.001,BLACK),(.025,.028,NAVY),(.195,.043,BONE),(.219,.043,"shell"),
                (.61,.028,"shell"),(.77,.014,BLACK),(.83,.019,"shell"),(1.03,.011,NAVY)],
        "Claw":[(-.08,.001,NAVY),(0,.015,NAVY),(.37,.029,"shell"),(.54,.023,"shell"),(.89,.009,BRASS),(1,.001,BLACK)],
    }.items():
        m=Sculpt()
        leg(profile,"d6e6eb")
        m.finish(key)
    path=OUT/("insects.glb" if high else "swarm.glb")
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_materials='NONE',
        export_vertex_color='ACTIVE',export_texcoords=True,export_normals=True,export_yup=True)
