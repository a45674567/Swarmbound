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
                if k==7 and (f>.92 or .41<f<.475):
                    c=BONE if f>.92 else "35eff9"
                if j==0 or j==cols or i==rows:
                    c=BLACK
                ring.append(m.point((x,y,z),c,2+t if k==6 else 0,f))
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
        # Three lamellar rows ride on a continuous dark inner abdomen.
        plate(-.16,.081,.093,.062,.06,col,crest=.27)
        plate(-.397,.09,.195,.122,.131,tint(col,.36))
        for x0,x1,r0,r1 in [(-.568,-.422,.129,.198),(-.46,-.298,.206,.186),(-.348,-.193,.203,.073)]:
            lamella(x0,x1,r0,r1,col)
        return
    for i,((x0,r0),(x1,r1)) in enumerate(zip(profile,profile[1:])):
        seg=col if not bee or i%2 else DARK
        extent=x1-x0
        tube([(x0-.003,.066,0,r0*.9),(x0+.003,.066,0,r0*1.035),
              (x0+extent*.53,.069,0,(r0+r1)*.542),(x1,.061,0,r1),(x1+.007,.061,0,r1*.89)],
             [BLACK,tint(seg,1.24),seg,tint(seg,.79),BLACK],32 if high else 12)
    if bee:
        tube([(-.48,.063,0,.031),(-.59,.055,0,.018),(-.68,.024,0,.0001)],BLACK)

def lamella(x0,x1,r0,r1,col):
    # A flared, pointed lower skirt. Narrow bevels run in both axes.
    sectors=[(-.74,.74),(.735,1.91),(1.905,3.14),(-3.14,-1.905),(-1.91,-.735)]
    steps=[(0,.78),(.012,.98),(.043,1.),(.31,1.),(.6,1.),(.94,.99),(1,.89)]
    for left,right in sectors:
        for i,(t,wall) in enumerate(steps):
            arc=[]
            for f in ([0,.018,.043,.18,.36,.48,.5,.52,.64,.82,.957,.982,1] if high else [0,.07,.5,.93,1]):
                mid=1-abs(f*2-1)
                angle=left+(right-left)*f
                # Pointed edges stagger like the overlapping scales of a pinecone.
                x=x0+(x1-x0)*t-(.039*mid+.029*(1-cos(angle)))*(1.-.76*t)
                radius=r0+(r1-r0)*t+.027*sin(pi*t)
                radius*=wall*(.925+.093*mid+.014*mid**14)
                if f in (0,1):
                    radius*=.945
                y=.101+radius*cos(angle)*(.79 if cos(angle)<0 else 1.)+.036*(x+.38)
                c=tint(col,(.82+.18*cos(angle))*(.83+.18*mid)*(.74+.38*sin(pi*(t+.1))))
                if i==0 or f in (0,1) or i==len(steps)-1:
                    c=NAVY
                elif i==1 or f in (.018,.982):
                    c=tint(BRASS,.61+.49*max(cos(angle),0))
                elif i==2 or f in (.043,.957):
                    c=tint(col,1.32)
                arc.append(m.point((x,y,radius*sin(angle)),c,.5,t))
            if i:
                m.bridge(last,arc,False)
            last=arc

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
    plate(.298,.053,.143,h*.88,w*.982,base,-.17,crest=.025)
    plate(.407,.027,.063,.056,w*.62,tint(col,.76),-.24)
    # A peaked brow runs from the occiput to a pointed nose between the jaws.
    for s in [-1,1]:
        for i,(x,y,width,drop) in enumerate([(.168,.144,.071,.038),(.181,.187,.104,.046),
                                             (.258,.219,.154,.06),(.337,.212,.164,.071),
                                             (.399,.179,.14,.078),(.465,.121,.11,.062),
                                             (.498,.049,.049,.036)]):
            row=[]
            for f in (0,.044,.11,.51,.827,.94,.978,1.):
                px=x-(.04 if i<4 else .058)*f
                py=y-drop*f-.014*min(f*9,1)-.013*max(0,f-.94)*14
                c=tint(col,1.28 if f in (0,.94) else .91)
                if f==.978:
                    c=BONE if k==3 else BRASS
                if f==1:
                    c=NAVY
                row.append(m.point((px,py,width*s*f),c))
            if s<0:
                row.reverse()
            if i:
                m.bridge(last,row,False)
            last=row
        # A narrow metallic ridge outlines the lower rim of the brow.
        tube([(.19,.148,.082*s,.003),(.252,.158,.139*s,.004),(.312,.138,.158*s,.004),
              (.38,.092,.133*s,.003),(.45,.053,.087*s,.001)],BRASS,6)
        tube([(.264,.153,s*.089,.019),(.283,.181,s*.089,.024),(.291,.193,s*.089,.02)],
             [NAVY,tint(col,1.23),BRASS],10)
        # Cheek flanges and cheekbone ridges protect the recessed eyes.
        tube([(.169,.088,s*w*.52,.018),(.21,.082,s*w*.81,.04),
              (.249,.054,s*w*.92,.029),(.351,.008,s*w*.87,.014),
              (.42,.011,s*w*.67,.008)], [NAVY,col,tint(col,1.12),tint(col,.79),BRASS],flat=.82)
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
        reach=.205 if k==3 else (.137 if k in [0,2] else .097)
        root=.436
        enamel=BONE if k==3 else (tint(col,.88) if k==0 else NAVY)
        tube([(root-.048,.027,w*s*.58,.023),(root+.012,.012,w*s*.69,.046),
              (root+reach*.61,-.039,w*s*.738,.031),(root+reach*.91,-.095,w*s*.49,.019),
              (root+reach,-.145,.051*s,.0002)],enamel,flat=.87)
        if k in [0,3] or high:
            for i in range(3):
                x=root+(.24+i*.181)*reach
                y=-.006-.02*i
                tube([(x,y,w*s*.665,.013),(x+.018,y-.02,w*s*.28,.0003)],enamel,5)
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
    plate(.032,.034,.169,.098,.104,NAVY)
    r=.18 if k==5 else .151
    if k in (0,3,4):
        armor(-.065,.054,.118,.085,r,col)
        armor(.039,.066,.143,r,.082,col)
    else:
        armor(.014,.036,.195,r*1.16,r*.65,col)
    for s in [-1,1]:
        if k in [0,3,4]:
            tube([(-.082,.092,.054*s,.001),(.002,.134,.087*s,.032),
                  (.089,.14,.089*s,.033),(.151,.093,.071*s,.003)],
                 [BRASS,col,tint(col,.84),NAVY],flat=.64)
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

def leg(profile):
    # Rings run along the moving joint's local X axis. Y stays on the
    # outside of the bend, so the armour never rolls under a moving limb.
    n=16 if high else 8
    for i,(x,r,blade,shade) in enumerate(profile):
        row=[]
        for j in range(n):
            a=j*TAU/n
            q=cos(a)
            keel=max(0,q)**12
            # A raised central ridge and paired spurs taper down the shin.
            spur=abs(sin(a))**6
            offset=blade*(.38*keel+spur)
            y=r*(q+.20*keel+.09)
            z=r*sin(a)*(.84+.1*spur)
            col=tint(shade,.75+.18*q+.07*keel)
            row.append(m.point((x+offset,y,z),col))
        if i:
            m.bridge(last,row)
        last=row

def antenna(side):
    tube([(0,0,0,.012),(.022,.077,0,.012),(.024,.081,0,.011),(.042,.158,0,.012),(.054,.228,0,.014),(.054,.231,0,.009)], [NAVY,"297c65",BRASS,"22665d",NAVY,BRASS])
    for j in range(6):
        def p(t,r):
            return (.054+.235*t,.231-.051*t-.075*t*t,.105*t*side,r)
        r=.016 if j<5 else .017
        tube([p(j/6,.009),p((j+.13)/6,r),p((j+.62)/6,r*.9 if j==5 else r*.86),p((j+1)/6,.001 if j==5 else .01)],
             [BRASS,"268477",NAVY,BRASS],8 if high else 5)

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
    antenna(1)
    m.finish("Antenna")
    m=Sculpt()
    antenna(-1)
    m.finish("LeftAntenna")
    # Spindle and socket ends overlap the next segment. Along the spindle,
    # bevels return beneath each overlapping plate to form shadowed seams.
    shell="ddeaf2"
    edge="ffdf9d"
    for key,profile in {
        "Femur":[(-.06,.001,0,BLACK),(.04,.033,0,NAVY),(.21,.034,0,NAVY),
                 (.235,.046,0,edge),(.30,.048,0,shell),(.64,.041,.025,shell),
                 (.74,.038,.145,shell),(.754,.036,.145,edge),(.74,.022,.115,NAVY),
                 (.94,.024,0,NAVY),(1.04,.001,0,BLACK)],
        "Shin":[(-.108,.001,0,NAVY),(-.048,.037,0,shell),(.008,.049,0,edge),
                (.04,.051,0,shell),(.146,.052,.045,shell),(.205,.055,.158,shell),
                (.225,.055,.158,edge),(.211,.03,.082,BLACK),(.23,.03,.072,NAVY),
                (.262,.038,.068,shell),(.392,.034,.049,shell),(.68,.024,0,"869ca6"),
                (.788,.024,0,edge),(.808,.018,0,NAVY),(.959,.018,0,NAVY),
                (1.04,.001,0,BLACK)],
        "Claw":[(-.12,.001,0,BLACK),(0,.022,0,NAVY),(.154,.031,0,edge),
                (.26,.033,.024,shell),(.49,.027,.055,shell),(.816,.012,0,shell),
                (.94,.006,0,edge),(1,.0001,0,NAVY)],
    }.items():
        m=Sculpt()
        if not high:
            # Preserve the plate silhouettes on the overview camera.
            keep={"Femur":[0,2,4,6,8,10], "Shin":[0,3,5,7,10,12,15], "Claw":[0,3,5,7]}
            profile=[profile[i] for i in keep[key]]
        leg(profile)
        m.finish(key)
    path=OUT/("insects.glb" if high else "swarm.glb")
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_materials='NONE',
        export_vertex_color='ACTIVE',export_texcoords=True,export_normals=True,export_yup=True)
