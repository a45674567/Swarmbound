"""Generate the field and inspection botany libraries.
blender -b --factory-startup --python tools/botany.py

Model X right, Y up and Z toward the viewer, converting to Blender at export.
Each plant is one smooth mesh. All species share a four-tile tissue atlas.
"""
from math import cos, sin, pi, sqrt
from pathlib import Path
import random
import bpy
from mathutils import Vector as V

ART = Path(__file__).resolve().parents[1] / 'godot' / 'art'
TAU = 2*pi
UP = V((0,1,0))
ZERO = V((0,0,0))
LEAF, GRASS, SILK, SKIN = range(4)


def ray(a):
    return V((cos(a), 0, sin(a)))


class Plant:
    def __init__(self):
        self.vertices, self.colors, self.uv, self.faces = [], [], [], []

    def point(self, p, color, shade=1, tile=SKIN, u=.5, v=.5):
        self.vertices.append((p.x,-p.z,p.y))
        self.colors.append(tuple(min(1,shade*int(color[i:i+2],16)/255) for i in (0,2,4))+(1.,))
        self.uv.append(((tile % 2 + .02 + .96*u)*.5, 1-(tile//2 + .02 + .96*v)*.5))
        return len(self.vertices)-1

    def grid(self, rows, cols, sample):
        for i in range(rows+1):
            ring = [sample(i/rows,j/cols) for j in range(cols+1)]
            if i:
                for j in range(cols):
                    self.faces.append((last[j], last[j+1], ring[j+1], ring[j]))
            last = ring

    def publish(self, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices, [], self.faces)
        mesh.update()
        uv = mesh.uv_layers.new()
        uv.data.foreach_set('uv', [a for l in mesh.loops for a in self.uv[l.vertex_index]])
        colors = mesh.color_attributes.new("Paint","BYTE_COLOR","POINT")
        colors.data.foreach_set("color_srgb",[a for c in self.colors for a in c])
        mesh.polygons.foreach_set('use_smooth',[True]*len(mesh.polygons))
        obj = bpy.data.objects.new(name,mesh)
        bpy.context.collection.objects.link(obj)
        print(name, len(mesh.vertices), "vertices")


def stem(a, b, r, tip, color, bend=ZERO, sides=6):
    axis = (b-a).normalized()
    e = axis.cross(V((0,0,1)) if abs(axis.z)<.95 else UP).normalized()
    f = axis.cross(e)
    def section(t,v):
        p = a.lerp(b,t)+bend*sin(pi*t)
        d = e*cos(TAU*v)+f*sin(TAU*v)
        return m.point(p+d*(r*(1-t)+tip*t),color,.59+.48*t,GRASS,t,v)
    m.grid(6 if bend.length and detailed else 2 if bend.length else 1, sides, section)


def bead(center, r, color, n=6):
    def section(t,v):
        d = ray(TAU*v)*sin(.01+(pi-.02)*t)
        p = V((d.x*r[0],cos(t*pi)*r[1],d.z*r[2]))
        return m.point(center+p,color,1-.36*t,SKIN,t,v)
    m.grid(max(3,n//2),n,section)


def spray(kind, variant):
    # The longitudinal folds catch rim light. Main and branch veins follow UVs.
    grass = kind == "Rush"
    fallen = kind == "Oak"
    count = 1 if fallen else (13,15,11)[variant] if grass else (5,6,4)[variant]
    for i in range(count):
        direction = ray(i*2.39996+rand(-.16,.16))
        side = direction.cross(UP)
        length = rand(.95,1.74) if not fallen else 1.87
        lean = rand(.5,1.38) if grass else 1.13
        root = ZERO if fallen else direction*rand(.05,.22) - UP*.12
        width = .057 if grass else .30 if fallen else rand(.135,.215)
        tint = random.choice(["a5be31","a5b32b","819e1d","71ac42","c1c93d"] if grass
            else ["bf6518","df9230","ac3f18"] if fallen else ["67a338","599230","8ab936","44863a"])
        curl = rand(-.28,.28)
        twist = rand(-1.,1.)
        lift = .07 if fallen else rand(.38,.62)
        def section(t,v):
            h = v*2-1
            bend = (.27*t+.73*t*t)*lean if grass else t*lean
            height = t*(1.66-.84*lean*t) if grass else sin(2.65*t)*lift
            w = (1-t**1.9)*(.98+.04*sin(10*t)) if grass else sin(pi*t)**.68*(.33+t)
            if fallen:
                w *= 1+.24*sin(t*8*pi+h*.68)
            elif not grass:
                w *= 1+.052*sin(t*19+h)
            w = width*max(.008,w)
            fold = abs(h)*(.36 if grass else .18)+.085*sin(t*10+h*2.7)*h*h
            rolled = h*sin(t*twist)*.44
            p = root + length*(direction*(bend-.21*w*abs(h))+UP*(height+w*(fold+rolled))
                               + side*(t*t*curl+h*w))
            return m.point(p,tint,(.49+.57*sin(t*1.54))*(1-.09*h+.07*h*h),GRASS if grass else LEAF,t,v)
        if grass:
            m.grid(13 if detailed else 7,4 if detailed else 2,section)
        else:
            m.grid(35 if detailed else 16,8 if detailed else 4,section)
        if fallen:
            stem(-direction*.33,direction*.62+UP*.096,.028,.016,"ad6424")


def flower(base, lily=False, desert=False):
    count = 16 if desert else 24 if lily else 21
    for i in range(count):
        theta = i*2.39996 + rand(-.028,.028)
        d = ray(theta)
        e = d.cross(UP)
        tilt = (.17+.94*i/count if lily or desert else .17*(i%2)-.14)+rand(-.08,.08)
        l = rand(.84,1.05)*(.69 if lily or desert else 1.19)
        w = rand(.12,.16) if lily or desert else rand(.148,.202)
        start = .05 if lily or desert else .255
        tint = ("fb9122" if i%2 else "ff5918") if desert else ("e85799" if i<13 else "ffd7de") if lily else "fff6eb"
        def petal(t,v):
            h = 2*v-1
            r = max(.016,sin(pi*t)**(.65 if lily or desert else .39))*(.72+.45*t)
            x = l*t*cos(tilt)
            y = l*t*sin(tilt)+.142*sin(t*pi)+h*h*.045*r-.034*t*t*h
            # Notched tips, tightly folded near the receptacle.
            x -= t**5*(.056*h*h+.013*cos(8*h))
            p = base+d*(start+x)+e*(h*w*r)+UP*y
            return m.point(p,tint,(.66+.34*sin(t*2.09))*(.93+.07*h*h),SILK,t,v)
        m.grid(13 if detailed else 7,6 if detailed else 4,petal)
    size = .17 if lily or desert else .46
    bead(base,(size,.52*size,size),"ee8614",22 if detailed else 12)
    n = 117 if detailed else 31
    for j in range(n):
        r = sqrt((j+.5)/n)
        d = ray(j*2.39996)*r + UP*.50*sqrt(1-r*r)
        col = ["ffd844","ffaf14","ffcd25","ffdb52"][j%4]
        if detailed:
            stem(base+d*size*.97,base+d*size*1.22+UP*.044*size,size*.096,size*.056,col,sides=5)
        else:
            bead(base+d*size,(.16*size,.118*size,.16*size),col,4)


def daisy(kind, variant):
    top = V((.14,1.38,-.06))
    stem(-UP*.19,top,.078,.058,"95b33d",ray(2*variant)*.115,10)
    bead(top-UP*.093,(.33,.123,.33),"68972d",10)
    flower(top)


def pad(kind, variant):
    def point(t,v):
        a = v*(TAU-.31)
        ripple = sin(a*6.0)+.56*sin(a*13+.55)
        radius = .006+t*(1+.023*ripple)
        p = ray(a)*radius+UP*(.085*t**4+.019*ripple*t*t)
        p.x += .19*t
        return m.point(p,["669533","479349","78a444"][variant],.75+.25*t,GRASS,t,v)
    m.grid(9 if detailed else 4,84 if detailed else 38,point)
    if kind == "Lotus":
        flower(UP*.11,True)


def clover(kind, variant):
    top = UP*.94
    stem(-UP*.65,top,.087,.039,"76a235",ray(variant)*.25)
    for i in range(3):
        d = ray(TAU*i/3+.14)
        side = d.cross(UP)
        def point(t,v):
            h = 2*v-1
            w = h*(.023+sin(pi*t)**.42)*(.55+.52*t)
            x = 1.8*t+(abs(h)-h*h*.84)*t*t*.73
            p = top+d*x+side*w+UP*(.47*t+.36*abs(w)-.2*t*t)
            shade = .76+.24*t+.26*max(0,1-abs(t-.55+.25*abs(w))*11)
            return m.point(p,["7fa321","69972e","6aa239"][variant],shade,LEAF,t,v)
        m.grid(13 if detailed else 6,8 if detailed else 4,point)


def amanita(kind,variant):
    stem(-UP*.46,UP*1.64,.39,.23,"ffdfbc",ray(variant)*.15,18)
    top = 1.57
    color = ["c13c16","d83910","d45a13"][variant]
    def cap(t,a):
        return ray(a)*(1.32*sin(t)*(1+.035*sin(a*4)))+UP*(top+.83*cos(t)+.042*sin(5*a)*sin(t))
    def section(t,v):
        return m.point(cap(.002+1.72*t,v*TAU),color,1.13-.28*t*t,SKIN,t,v)
    m.grid(22 if detailed else 9,64 if detailed else 26,section)
    def gills(t,v):
        r = ray(v*TAU)
        p = cap(1.72,v*TAU).lerp(UP*1.13,t)
        p.y -= .082*sin(pi*t)+.043*sin(pi*t)*cos(v*TAU*45)
        return m.point(p,"ffe1b0",.93-.5*t,GRASS,t,v)
    m.grid(6 if detailed else 3,180 if detailed else 26,gills)
    for i in range(33):
        angle = sqrt((i+.3)/33)*1.47
        radius = rand(.047,.122)
        bead(cap(angle,i*2.39996),(radius,.053,radius),"fff1cf",8 if detailed else 5)


def prickly(kind,variant):
    for x,y,angle in [(0,.71,0),(.49,1.13,.86),(-.41,1.18,-.66),(.06,1.98,.09)]:
        up = V((sin(angle),cos(angle),0))
        side = V((cos(angle),-sin(angle),0))
        center = V((x,y,0))
        def skin(t,a):
            r = sin(t)*(.965+.048*cos(a*10))
            return center+side*(.412*r*cos(a))+V((0,0,.306*r*sin(a)))+up*(.83*cos(t))
        def point(t,v):
            p = skin(.006+(pi-.012)*t,v*TAU)
            return m.point(p,"77a846",1.04-.33*t+.08*cos(v*TAU*10),SKIN,t,v)
        m.grid(20 if detailed else 11,40 if detailed else 20,point)
        for j in range(30):
            p = skin((j%3+.52)*pi/3,TAU*(j//3)/10)
            d = (p-center).normalized()
            stem(p-d*.012,p+d*.113,.023,.002,"ffe79b",sides=4)
            if detailed:
                for s in (-1,1):
                    stem(p-d*.008,p+d*.076+up*s*.076,.013,.001,"e9b96a",sides=4)
        if y>1.9:
            flower(center+up*.75,desert=True)


def puff(kind,variant):
    c = UP*1.81
    stem(-UP*.08,c,.074,.054,"9ab531",ray(variant)*.14)
    bead(c,(.19,.16,.19),"b08e4e",10)
    for j in range(81):
        y = j/41-.975
        d = (ray(j*2.39996)*sqrt(1-y*y)+UP*y).normalized()
        p = c+d*.715
        stem(c,p,.018,.011,"fff0c8",sides=4)
        if detailed:
            for k in range(7):
                a = d.orthogonal().normalized()
                tip = p+(a*cos(k*TAU/7)+d.cross(a)*sin(k*TAU/7))*.131+d*.077
                stem(p,tip,.013,.004,"fffcee",sides=3)
        bead(p,(.061,.065,.061),"fff6de",5)


bpy.ops.wm.read_factory_settings(use_empty=True)
for detailed in (False,True):
    for kind,generate in {"Rush":spray,"Dock":spray,"Oak":spray,"Daisy":daisy,"Pad":pad,
                          "Lotus":pad,"Clover":clover,"Amanita":amanita,"Prickly":prickly,"Puff":puff}.items():
        for variant in range(3):
            random.seed(kind+str(variant))
            rand = random.uniform
            m = Plant()
            generate(kind,variant)
            m.publish(kind+str(variant)+("Near" if detailed else "Far"))
bpy.ops.export_scene.gltf(filepath=str(ART/"botany.glb"),export_format='GLB',export_materials='NONE',
    export_vertex_color='ACTIVE',export_texcoords=True,export_normals=True,export_yup=True)
