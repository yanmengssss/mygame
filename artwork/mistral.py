"""Mistral GT. Editable Blender 5.2 source and GLB export for the Godot garage.
Coordinates in metres. +Y is the nose and +Z is up. Curves are sampled at build time.
No Blender dependencies are needed by the game.
"""
from math import sin, cos, pi, tau, sqrt, atan2
from pathlib import Path
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parent
OUTPUT = ROOT.parent / "assets" / "vehicles"
OUTPUT.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
scene = bpy.context.scene
scene.name = "Mistral GT"
scene.unit_settings.system = "METRIC"

# Shader IDs are stable across GLB re-exports. Blender uses the same base colours.
materials = {}
def finish(name, color, metal=.15, rough=.32, emission=0.0):
    c = tuple((v / 255.)**2.2 for v in bytes.fromhex(color)) + (1.,)
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value = c
    p.inputs["Metallic"].default_value = metal
    p.inputs["Roughness"].default_value = rough
    m.diffuse_color = c
    if emission:
        p.inputs["Emission Color"].default_value = c
        p.inputs["Emission Strength"].default_value = emission
    materials[name] = m

finish("Lacquer", "ffa410", .58, .21)
finish("Carbon", "1c2430", .35, .38)
finish("Alloy", "c4d7e5", .85, .23)
finish("Glass", "16273a", .51, .11)
finish("Rubber", "191c23", .03, .74)
finish("Mesh", "0b0e14", .38, .56)
finish("Lens", "73081c", .38, .18)
finish("Ribbon", "ff1525", .1, .22, 1.35)
finish("Matrix", "d2faff", .1, .15, 1.42)
finish("Caliper", "fd4219", .42, .33)
finish("Jet", "22ceff", .0, .21, 1.58)

class Part:
    def __init__(self, name, origin=(0, 0, 0)):
        self.name = name
        self.origin = Vector(origin)
        self.verts, self.faces, self.mat, self.smooth = [], [], [], []
    def add(self, p):
        i = len(self.verts)
        self.verts.append(tuple(Vector(p)-self.origin))
        return i
    def f(self, ids, material, smooth=False):
        self.faces.append(ids)
        self.mat.append(material)
        self.smooth.append(smooth)
    def grid(self, rows, material, reverse=False, loop=False, close=False, caps=False, smooth=True):
        rings = [[self.add(v) for v in row] for row in rows]
        m, n = len(rings), len(rings[0])
        for i in range(m-1+int(close)):
            a,b = rings[i], rings[(i+1)%m]
            for j in range(n-1+int(loop)):
                k = (j+1)%n
                ids = (a[j],a[k],b[k],b[j])
                self.f(ids[::-1] if reverse else ids, material(i,j) if callable(material) else material, smooth)
        if caps:
            for ring, rev in [(rings[0],not reverse), (rings[-1],reverse)]:
                ids = [self.add(self.origin+Vector(self.verts[k])) for k in ring]
                self.f(ids[::-1] if rev else ids, material, False)
    def make(self):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.verts, [], self.faces)
        keys = list(dict.fromkeys(self.mat))
        for key in keys:
            mesh.materials.append(materials[key])
        for face, key, smooth in zip(mesh.polygons,self.mat,self.smooth):
            face.material_index = keys.index(key)
            face.use_smooth = smooth
        if mesh.validate(verbose=True):
            raise ValueError("Invalid mesh: "+self.name)
        mesh.update()
        node = bpy.data.objects.new(self.name,mesh)
        node.location = self.origin
        group.objects.link(node)
        tri_count = sum(len(f.vertices)-2 for f in mesh.polygons)
        print(f"{self.name}: {len(self.verts)} verts / {tri_count} triangles / {len(keys)} draws")
        return node

def lerp(a,b,t):
    return a+(b-a)*t

def ease(a,b,x):
    k = min(1,max(0,(x-a)/(b-a)))
    return k*k*(3-2*k)

def curve(nodes, steps=4):
    v = [Vector(x) for x in nodes]
    result = []
    for i in range(len(v)-1):
        a,b,c,d = v[max(0,i-1)],v[i],v[i+1],v[min(len(v)-1,i+2)]
        for k in range(steps):
            t = k/steps
            result.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    return result+[v[-1]]

def tube(obj, points, radius, material, steps=1, count=6, loop=False):
    pts = curve(points,steps) if steps>1 else [Vector(v) for v in points]
    out = []
    previous = None
    for i, pt in enumerate(pts):
        tangent = (pts[(i+1)%len(pts) if loop else min(i+1,len(pts)-1)] -
                   pts[i-1 if i or loop else 0]).normalized()
        if previous is None:
            previous = Vector((0,0,1)) if abs(tangent.z)<.91 else Vector((1,0,0))
        u = (previous-tangent*previous.dot(tangent)).normalized()
        v = tangent.cross(u)
        previous = u
        r = radius[i] if isinstance(radius,list) else radius
        out.append([pt+(u*cos(tau*j/count)+v*sin(tau*j/count))*r for j in range(count)])
    obj.grid(out,material,loop=True,close=loop,caps=not loop)

def prism(obj, points, offset, mat):
    a,b,c = map(Vector,points[:3])
    rev = (b-a).cross(c-a).dot(Vector(offset))<0
    obj.grid([points,[Vector(pt)+Vector(offset) for pt in points]],mat,reverse=rev,
             loop=True,caps=True,smooth=False)

def panel(obj, edge, mat, back=False):
    pts = [Vector(pt) for pt in edge]
    center = sum(pts,Vector())/len(pts)
    idx = obj.add(center)
    for i, pt in enumerate(pts):
        ids = (idx,obj.add(pts[i-1]),obj.add(pt))
        obj.f(ids[::-1] if back else ids,mat,False)

def ellipsoid(obj, pos, size, mat, n=16, m=8):
    o = Vector(pos)
    points = []
    for i in range(m+1):
        p = (-.499+.998*i/m)*pi
        points.append([o+Vector((size[0]*cos(tau*j/n)*cos(p),size[1]*sin(tau*j/n)*cos(p),
                                 size[2]*sin(p))) for j in range(n)])
    obj.grid(points,mat,loop=True,caps=True)

# Longitudinal design stations: Y, half track at shoulder, haunch high point, hood height.
BODY = [
    (-2.25,.912,.897,.901),(-2.19,.976,.94,.936),(-2.09,1.034,.972,.944),
    (-1.85,1.082,1.009,.948),(-1.51,1.114,1.035,.957),(-1.20,1.107,1.008,.924),
    (-.90,1.063,.962,.871),(-.53,1.010,.906,.830),(-.1,.981,.864,.795),
    (.44,.976,.842,.782),(.89,1.016,.87,.795),(1.29,1.055,.925,.772),
    (1.56,1.049,.895,.721),(1.86,1.018,.82,.662),(2.08,.951,.722,.597),
    (2.25,.825,.627,.55),(2.31,.70,.565,.526)]
REAR = -1.39
FRONT = 1.365
R = .37

def profile(y):
    # Cubic Hermite through each of the longitudinal design stations.
    n = next((i for i in range(1,len(BODY)) if BODY[i][0]>=y),len(BODY)-1)
    a,b,c,d = BODY[max(n-2,0)],BODY[n-1],BODY[n],BODY[min(n+1,len(BODY)-1)]
    length = c[0]-b[0]
    k = max(0,min(1,(y-b[0])/length))
    return tuple(lerp(b[j],c[j],k*k*(3-2*k))+
                 k*(1-k)*length*((1-k)*(c[j]-a[j])/(c[0]-a[0])-k*(d[j]-b[j])/(d[0]-b[0]))
                 for j in range(1,4))

def arch(d):
    if d<.423:
        return R+sqrt(max(.0,.423**2-d*d))
    return lerp(R,.143,ease(.423,.45,d))

def surface(y,side):
    w,h,z = profile(y)
    d = min(abs(y-REAR),abs(y-FRONT))
    f = ease(.61,.415,d)
    end = ease(1.7,2.3,abs(y))
    low = arch(d) + (.04*end if d>.43 else 0)
    b = h-.13
    # Front and rear corners wrap around, leaving a continuous character line.
    line = [(.0,z),(.23*w,z-.002),(.455*w,z-.019),(.55*w,z-.014),
            (.652*w,lerp(z,h,.48)),(.765*w,h-.009),(.832*w,h+.008),
            (.908*w,h-.01),(.965*w,h-.057),(.997*w,h-.11),(w,b),
            (.997*w,lerp(b,low,.145)),((.962+.034*f)*w,lerp(b,low,.38)),
            ((.934+.063*f)*w,lerp(b,low,.79)),((.975+.03*f)*w,low+.033),
            (w*(.98+.023*f),low+.008),(w*(.974+.014*f),low),
            (w*(.705),low-.018)]
    return [(side*x,y,v) for x,v in line]

def edge_at(y,z):
    row = surface(y,1)
    for (x,_,a),(u,_,b) in zip(row[7:],row[8:]):
        if b <= z <= a:
            return lerp(x,u,(a-z)/max(.0001,a-b))
    return row[9][0]

def coach(obj,lite):
    ys = [v[0] for v in BODY]
    for axle in [FRONT,REAR]:
        ys.extend([axle+.423*cos(pi*i/(10 if lite else 28)) for i in range(11 if lite else 29)])
        for s in [-1,1]:
            ys.extend([axle+.451*s,axle+.51*s])
    ys = sorted(set(ys))
    if not lite:
        ys = sorted(ys+[(a+b)*.5 for a,b in zip(ys,ys[1:]) if b-a>.049])
    for s in [1,-1]:
        use = [0,2,5,7,9,10,12,15,17] if lite else list(range(18))
        rings = [[surface(y,s)[k] for k in use] for y in ys]
        obj.grid(rings,lambda i,j: "Carbon" if use[j]>=16 else "Lacquer",reverse=s<0)
        for end in [0,-1]:
            ring = rings[end]
            foot = [(0,ring[0][1],ring[-1][2])]
            panel(obj,ring+foot,"Lacquer",(s>0)==(end==0))
        for axle in [REAR,FRONT]:
            pts = []
            n = 10 if lite else 32
            for k in range(n+1):
                y = axle+.426*cos(k*pi/n)
                w,h,z = profile(y)
                pts.append((s*w*1.003,y,R+.426*sin(k*pi/n)+.012))
            if not lite:
                tube(obj,pts,.012,"Lacquer",count=6)
            panel(obj,[(s*.693,y,h) for x,y,h in pts]+[(s*.693,axle-.42,.14),
                  (s*.693,axle+.42,.14)],"Rubber",s<0)
        # Aerodynamic outer sill folds up into a rear quarter intake.
        sill = [(s*x,y,z) for x,y,z in [(1.103,-.962,.15),(1.109,-.818,.256),
                (1.013,-.26,.205),(1.012,.65,.197),(1.053,.937,.245),
                (1.054,.934,.126),(1.018,.671,.1),(1.016,-.64,.108)]]
        prism(obj,sill,(-s*.12,0,0),"Carbon")
        scoop=[(s*x,y,z) for x,y,z in [(1.065,-.81,.756),(1.032,-.479,.712),
               (1.001,-.088,.584),(1.007,-.414,.311),(1.052,-.80,.226),(1.078,-.884,.548)]]
        panel(obj,scoop,"Mesh",s>0)
        tube(obj,scoop[:5],.018,"Lacquer",1 if lite else 3,4 if lite else 7)
        if not lite:
            tube(obj,[(s*1.035,-.605,.298),(s*1.008,-.355,.485),
                      (s*1.024,-.332,.647),(s*1.027,-.479,.704)],.017,"Carbon",3)
            for i in range(3):
                y = -.82+.105*i
                tube(obj,[(s*(1.069-i*.014),y,.36+i*.025),(s*(1.06-i*.015),y+.026,.684)],.008,"Carbon")
            seam_pts = curve([(0,.799,.829),(0,.851,.591),(0,.82,.346),
                              (0,.717,.255),(0,.12,.241),(0,-.294,.239),
                              (0,-.381,.328),(0,-.062,.612),(0,-.189,.742),
                              (0,-.245,.895)],12)
            seam = [(s*(edge_at(y,z)+.0025),y,z) for _,y,z in seam_pts]
            tube(obj,seam,.005,"Rubber",1,5)
            tube(obj,[(s*1.008,-.404,.772),(s*.998,-.254,.77)],.018,"Carbon",count=10)
            tube(obj,[(s*1.024,-.405,.783),(s*1.011,-.259,.781)],.006,"Alloy")
            line = []
            for i in range(17):
                y = lerp(1.03,2.253,i/16)
                w,h,z = profile(y)
                line.append((s*.55*w,y,z-.011))
            tube(obj,line,.0045,"Carbon",count=5)
    prism(obj,[(-.79,-2.16,.139),(.79,-2.16,.139),(.79,2.22,.139),(-.79,2.22,.139)],(0,0,.14),"Rubber")


def canopy(obj,lite):
    # Y, width at base of pillars, top width, base height, central glass height.
    stations = [
        (-1.67,.845,.733,.926,.962),(-1.40,.873,.702,.932,1.063),
        (-1.09,.90,.674,.932,1.177),(-.80,.893,.649,.915,1.277),
        (-.56,.884,.636,.903,1.317),(-.18,.876,.625,.875,1.335),
        (.123,.874,.624,.854,1.308),(.324,.875,.644,.842,1.251),
        (.62,.889,.7,.821,1.117),(.95,.90,.762,.819,.936),(1.142,.885,.793,.823,.821)]
    def arch_row(values,s):
        y,w,r,base,z = values
        return [(s*x,y,h) for x,h in [
            (0,z),(r*.38,z-.005),(r*.78,z-.022),(r*.92,z-.037),
            (r*.97,z-.046),(r*1.016,z-.067),(lerp(w,r,.67),lerp(z-.053,base,.33)),
            (lerp(w,r,.25),lerp(z-.047,base,.75)),(w,base+.012),(w,base-.055)]]
    count = 1 if lite else 3
    values = []
    for i,(a,b) in enumerate(zip(stations,stations[1:])):
        for k in range(count):
            values.append([lerp(v,u,k/count) for v,u in zip(a,b)])
    values.append(stations[-1])
    def tint(i,j):
        n = i//count
        if j in (3,4) or j>=8 or (j>4 and n<3): return "Lacquer"
        if j<3 and n in (4,5): return "Carbon"
        return "Glass"
    for s in [-1,1]:
        arr = [arch_row(row,s) for row in values]
        obj.grid(arr,tint,reverse=s<0)
        tube(obj,[row[8] for row in arr],.016,"Carbon",count=4)
        tube(obj,[row[4] for row in arr],.015,"Lacquer",count=5)
        points = [arr[3*count][5],arr[3*count][6],arr[3*count][7],arr[3*count][8]]
        tube(obj,points,.037,"Lacquer",count=5)
        tube(obj,[arr[5*count][5],arr[5*count][6],arr[5*count][7],arr[5*count][8]],.027,"Carbon",count=4)
        tube(obj,[arr[6*count][5],arr[8*count][5],arr[10*count][5]],.032,"Carbon",2,count=5)
        if not lite:
            # The side intakes are tucked between the buttresses and the rear glass.
            rim = [(s*x,y,z) for x,y,z in [(.631,-.749,1.239),(.713,-1.24,1.101),
                    (.817,-1.65,1.001),(.89,-1.352,1.02),(.861,-.97,.973)]]
            panel(obj,rim,"Carbon",s<0)
            tube(obj,rim[:3],.032,"Lacquer",3,8)
            for i in range(3):
                y = -1.41+.136*i
                a = 1.076+i*.049
                tube(obj,[(s*.716,y,a),(s*.825,y,a-.041)],.012,"Carbon")
            for low,high in [(4,6),(0,4),(6,10)]:
                tube(obj,[row[3] for row in arr[low*count:high*count+1]],.009,"Carbon",count=6)
        tube(obj,[(s*.85,.661,.82),(s*.989,.586,.94),(s*1.125,.547,.945)],.029,"Carbon",count=5)
        ellipsoid(obj,(s*1.124,.551,.961),(.134,.109,.061),"Lacquer",8 if lite else 16,4 if lite else 7)
        if not lite:
            ellipsoid(obj,(s*1.124,.486,.954),(.117,.047,.055),"Carbon")
            ellipsoid(obj,(s*1.124,.451,.959),(.099,.018,.041),"Alloy",12,6)
            tube(obj,[(s*1.238,.51,.955),(s*1.249,.572,.955),(s*1.199,.642,.955)],.007,"Matrix",2,5)
    if not lite:
        for i in range(6):
            y,w,r,b,z = values[1+i*2]
            tube(obj,[(s*r,y,z-.04+s*0) for s in [-.905,-.57]]+[(0,y,z+.001)]+
                 [(s*r,y,z-.04) for s in [.57,.905]],.004,"Carbon",3,4)
        for idx in [0,4,6,10]:
            row = arch_row(stations[idx],1)
            cut = [(-x,y,z) for x,y,z in row[1:4][::-1]]+row[:4]
            tube(obj,cut,.013,"Carbon",2,6)
    for i in range(3 if lite else 6):
        y = -2.048+i*.063
        z = profile(y)[2]
        for s in [-1,1]:
            v = [(s*.128,y,z+.012),(s*.551,y,z-.002),(s*.578,y+.044,z+.012),
                 (s*.131,y+.048,z+.022)]
            prism(obj,v,(0,0,-.034),"Carbon")
    if not lite:
        for s in [-1,1]:
            tube(obj,[(s*.10,-2.13,.948),(s*.10,-1.69,.958)],.006,"Alloy")

def rear(obj,lite,jet):
    # Wraparound tail glass with two joined LED light guides and dark vented bumper.
    def skin(x,z,offset=0):
        return (x,-2.275+.045*abs(x)**2+.23*(max(0,abs(x)-.75)**1.55)-offset,z)
    for s in [-1,1]:
        def tail(x,z,u=0):
            return skin(s*x,z,u)
        bands = [(0,.835,.600),(.276,.838,.602),(.41,.824,.622),(.796,.85,.628),
                 (.961,.861,.676),(1.014,.86,.767),(1.032,.852,.84)]
        rows = []
        for x,up,lo in bands:
            rows.append([tail(x,lo),tail(x,lo+.024,.018),tail(x,lerp(lo,up,.76),.022),tail(x,up,.008)])
        obj.grid(rows,"Glass",reverse=s>0)
        for i in (0,3):
            tube(obj,[p[i] for p in rows],.012,"Carbon",count=5)
        main = [(.037,.774),(.34,.77),(.542,.789),(.889,.813),(.943,.807),
                (.917,.756),(.882,.724),(.789,.708),(.584,.695),(.475,.694)]
        coords = [tail(x,z,.039) for x,z in main]
        tube(obj,coords,.036,"Lens",1 if lite else 3,4 if lite else 8)
        tube(obj,[tail(x,z,.061) for x,z in main],.018,"Ribbon",1 if lite else 3,5 if lite else 9)
        if not lite:
            for i in range(6):
                x = .537+i*.052
                tube(obj,[tail(x,.714+.028*i/6,.04),tail(x+.044,.77+.02*i/6,.04)],.008,"Ribbon",count=5)
            tube(obj,[tail(x,.65+.016*x,.038) for x in [.55,.805,.869]],.006,"Alloy")
        # Lower valence, honeycomb recess and flare.
        lower = [(.0,.475,.18),(.31,.479,.161),(.48,.554,.157),(.718,.58,.15),
                 (.929,.61,.175),(.985,.687,.268),(1.043,.767,.495)]
        rows = [[tail(x,l,.013),tail(x,lerp(l,u,.76),.02),tail(x,u,.006)] for x,u,l in lower]
        obj.grid(rows,"Mesh",reverse=s>0)
        tube(obj,[r[2] for r in rows],.025,"Carbon",count=6)
        tube(obj,[tail(x,z,.024) for x,z in [(.0,.166),(.297,.154),(.604,.134),(.905,.155),(.978,.208)]],
             .037,"Carbon",count=5)
        for x in [.163,.387,.557,.943]:
            prism(obj,[tail(x,.16,.115),tail(x,.319,.067),tail(x,.294,-.14),
                       tail(x,.098,-.139)],(s*.021,0,0),"Carbon")
        # Rolled titanium outlets and blue-hot inner throats.
        x = s*.749
        for r1,r2,f,b,key in [(.132,.116,-2.349,-2.166,"Carbon"),(.114,.104,-2.377,-2.34,"Alloy"),
                               (.091,.096,-2.376,-2.317,"Rubber")]:
            tube(obj,[(x,b,.382),(x,f,.382)],[r2,r1],key,count=12 if lite else 28)
        if not lite:
            tube(obj,[(x,-2.379,.382),(x,-2.386,.382)],.087,"Mesh",count=24)
            tube(jet,[(x,-2.39,.382),(x,-2.514,.382),(x,-2.79,.382),(x,-3.17,.382)],
                 [.067,.099,.061,.003],"Jet",count=12)
            tube(jet,[(x,-2.4,.382),(x,-2.66,.382),(x,-2.874,.382)],[.057,.058,.004],"Matrix",count=12)
            tube(obj,[tail(x,.504,.038) for x in [.833,.924,.961]],.014,"Ribbon")
        # Goose-neck supports for a shallow, curved, two-element wing.
        fin = [(s*.562,y,z) for y,z in [(-1.811,.927),(-1.94,1.114),
               (-2.087,1.174),(-2.231,1.16),(-2.236,1.101),(-2.109,1.097),(-2.009,.934)]]
        prism(obj,fin,(s*.037,0,0),"Carbon")
        if not lite:
            curve_line = [(.563,-2.164,1.11),(.563,-2.025,1.082),(.563,-1.963,.99)]
            tube(obj,[(s*x,y,z) for x,y,z in curve_line],.009,"Alloy")
        end = [(s*1.024,y,z) for y,z in [(-2.327,1.146),(-2.306,1.249),
               (-2.196,1.242),(-1.949,1.19),(-1.964,1.136),(-2.223,1.112)]]
        prism(obj,end,(s*.031,0,0),"Carbon")
        tube(obj,[(s*1.055,-2.29,1.221),(s*1.055,-2.054,1.181)],.011,"Lacquer",count=4)
    rows = []
    for j in range(-8,9):
        x = j*.129
        dz = .061*x**4
        dy = .081*x*x
        rows.append([(x,y+dy,z+dz) for y,z in [(-2.368,1.177),(-2.356,1.149),
            (-2.257,1.113),(-2.095,1.114),(-2.063,1.136),(-2.081,1.154),(-2.242,1.15)]])
    obj.grid(rows,"Carbon",loop=True,caps=True)
    tube(obj,[row[0] for row in rows],.011,"Lacquer",count=5)
    # Plate recess, fog lamp and enamel emblem.
    prism(obj,[(-.305,-2.294,.395),(.305,-2.294,.395),(.343,-2.294,.628),
               (-.343,-2.294,.628)],(0,-.02,0),"Carbon")
    prism(obj,[(-.257,-2.316,.424),(.257,-2.316,.424),(.257,-2.316,.585),
               (-.257,-2.316,.585)],(0,-.014,0),"Rubber")
    tube(obj,[(-.155,-2.321,.283),(.155,-2.321,.283)],.021,"Ribbon",count=5)
    if not lite:
        for s in [-1,1]:
            tube(obj,[(0,-2.345,.684),(s*.088,-2.345,.733),(s*.038,-2.345,.726),
                      (0,-2.345,.703)],.009,"Alloy",count=6)
        tube(obj,[(-.393,-1.746,.991),(0,-1.746,.999),(.393,-1.746,.991)],.014,"Ribbon",3,6)


def nose(obj,lite):
    for s in [-1,1]:
        # Three lower ducts and a splitter curl around the nose.
        def forward(x,z,offset=0):
            return (s*x,2.379-.422*x**8+offset,z)
        grille = [(0,.42,.169),(.31,.407,.151),(.455,.397,.15),(.537,.448,.156),
                  (.664,.48,.156),(.861,.515,.156),(.947,.509,.196),(1.01,.461,.212)]
        rows = [[forward(x,a),forward(x,lerp(a,b,.13),-.004),
                 forward(x,lerp(a,b,.9),.006),forward(x,b)] for x,a,b in grille]
        obj.grid(rows,"Mesh",reverse=s<0)
        tube(obj,[row[3] for row in rows],.052,"Carbon",count=5)
        tube(obj,[row[0] for row in rows],.023,"Lacquer",count=6)
        for x in [.462,.932]:
            tube(obj,[forward(x,.167,.025),forward(x+.057,.474,.021)],.04,"Lacquer",count=5)
        v = []
        for x,y,z in [(.407,2.311,.524),(.527,2.298,.54),(.695,2.262,.594),
                      (.847,2.206,.671),(.927,2.063,.717),(.964,1.939,.762)]:
            v.append([(s*x,y-.076,z-.078),(s*x,y+.025,z-.052),(s*x,y+.027,z+.021),
                      (s*(x-.061),y-.083,z+.058),(s*(x-.063),y-.147,z-.02)])
        obj.grid(v,"Glass",reverse=s>0)
        tube(obj,[r[2] for r in v],.015,"Matrix",1 if lite else 3,5 if lite else 8)
        for idx in (0,-1):
            panel(obj,v[idx],"Carbon")
        if not lite:
            tube(obj,[v[i][1] for i in [1,2,3,4]],.011,"Matrix",3,7)
            for i in range(3):
                x,y,z = v[i+1][2]
                ellipsoid(obj,(x,y+.009,z-.035),(.036,.021,.021),"Alloy",10,5)
            for i in range(3):
                tube(obj,[forward(x,.228+.066*i,.021) for x in [.565,.756,.884]],.013,"Carbon",3,5)
            tube(obj,[(s*.919,2.197,.22),(s*.999,2.047,.24),(s*1.069,1.826,.324)],.013,"Carbon")
            for i in range(3):
                y = 1.46+.094*i
                w,z0,z1 = profile(y)
                tube(obj,[(s*.682*w,y,z0-.032),(s*.776*w,y,z0+.009),(s*.885*w,y+.026,z0+.019)],
                     .019,"Carbon",2,5)
        tube(obj,[(0,2.379,.13),forward(.457,.127,.057),forward(.831,.137,.06),
                  (s*.997,2.142,.154),(s*1.074,1.81,.206)],.035,"Carbon",count=6)
    if not lite:
        tube(obj,[(-.054,2.216,.573),(0,2.272,.554),(.054,2.216,.573)],.009,"Alloy")

def wheels(s,front,lite,obj,hub):
    y = FRONT if front else REAR
    half = .142 if front else .16
    o = Vector(((.89 if front else .927)*s,y,R))
    p = obj if lite else Part("Wheel_"+("F" if front else "R")+("R" if s>0 else "L"),o)
    def ring(x,r,a):
        return o+Vector((x*s,r*sin(a),r*cos(a)))
    def lathe(contour,key,n):
        rows = [[ring(t,r,j*tau/n) for j in range(n)] for t,r in contour]
        p.grid(rows,key,loop=True,close=True,reverse=s<0)
    a = half
    if lite:
        lathe([(-a,.272),(-a,.352),(a,.365),(a,.257)],"Rubber",14)
        tube(p,[ring(.03,0,0),ring(a+.009,0,0)],.253,"Carbon",count=14)
        lathe([(a,.211),(a,.276),(a+.014,.249)],"Alloy",14)
        for j in range(5):
            t=j*tau/5
            for sign in [-1,1]:
                corners=[ring(a+.016,.046,t+sign*.15),ring(a+.016,.247,t+sign*.278),
                         ring(a+.016,.247,t+sign*.377),ring(a+.018,.08,t+sign*.316)]
                panel(p,corners,"Alloy")
        tube(p,[ring(a+.012,.0,0),ring(a+.026,0,0)],.054,"Alloy",count=9)
        return
    lathe([(-a+.007,.278),(-a,.317),(-a+.008,.349),(-a+.03,.365),
           (-a+.043,.369),(0,.37),(a-.043,.369),(a-.024,.364),(a-.008,.352),
           (a,.33),(a,.29),(a-.004,.272)],"Rubber",42)
    for k in [-.63,0,.63]:
        x = k*(a-.031)
        lathe([(x-.007,.367),(x-.006,.371),(x+.006,.371),(x+.007,.367)],"Mesh",36)
    lathe([(a-.141,.269),(a+.006,.282),(a+.013,.274),(a+.016,.252),
           (a+.012,.245),(a-.144,.234)],"Carbon",40)
    lathe([(a+.013,.272),(a+.018,.27),(a+.018,.256),(a+.012,.253)],"Alloy",42)
    lathe([(a+.004,.285),(a+.006,.289),(a+.004,.296)],"Carbon",46)
    tube(p,[ring(.016,0,0),ring(.048,0,0)],.211,"Alloy",count=32)
    tube(p,[ring(.049,0,0),ring(.074,0,0)],.143,"Carbon",count=32)
    for j in range(18):
        t = j*tau/18
        tube(p,[ring(.0485,.18,t),ring(.051,.18,t)],.009,"Carbon",count=5)
    a2 = pi*.52 if front else pi*1.48
    ellipsoid(hub,ring(.074,.179,a2),(.028,.057,.105),"Caliper",12,7)
    # Y-spokes, tapered offset faces and a deep centre.
    for i in range(5):
        t = i*tau/5
        for q in [-1,1]:
            fp = [ring(a-.006,.049,t-q*.27),ring(a-.009,.131,t+q*.018),
                  ring(a+.013,.263,t+q*.288),ring(a+.018,.262,t+q*.403),
                  ring(a+.005,.136,t+q*.23),ring(a,.057,t+q*.41)]
            prism(p,fp,(-s*.034,0,0),"Alloy")
            tube(p,[ring(a+.006,.121,t+q*.13),ring(a+.018,.232,t+q*.317)],.008,"Carbon",count=5)
        tube(p,[ring(a-.012,.048,t),ring(a+.016,.048,t)],.012,"Alloy",count=6)
    tube(p,[ring(a-.035,0,0),ring(a+.004,0,0)],.071,"Carbon",count=20)
    tube(p,[ring(a+.004,0,0),ring(a+.01,0,0)],.031,"Caliper",count=16)
    return p

def export(name, objects):
    bpy.ops.object.select_all(action="DESELECT")
    for node in objects:
        node.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.context.view_layer.update()
    for node in objects:
        assert all(v>0 for v in node.dimensions)
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT/(name+".glb")),use_selection=True,
        export_format="GLB",export_yup=True,export_tangents=False,export_normals=True,
        export_materials="EXPORT",export_animations=False,export_cameras=False,export_lights=False)

def assemble(lite):
    global group
    name = "MistralTraffic" if lite else "Mistral"
    group = bpy.data.collections.new(name)
    scene.collection.children.link(group)
    obj = Part("TrafficBody" if lite else "Monocoque")
    jet = Part("Afterburner",(0,-2.39,.382))
    hub = Part("Calipers")
    coach(obj,lite)
    canopy(obj,lite)
    rear(obj,lite,jet)
    nose(obj,lite)
    pieces = []
    for s in [-1,1]:
        for front in [False,True]:
            wheel = wheels(s,front,lite,obj,hub)
            if wheel:
                pieces.append(wheel.make())
    body = obj.make()
    if not lite:
        pieces.extend([hub.make(),jet.make()])
    print(name,"body dimensions",body.dimensions[:])
    export(name,[body]+pieces)
    if lite:
        group.hide_viewport = True
        group.hide_render = True
    else:
        pieces[-1].hide_set(True)
        pieces[-1].hide_render=True
    return body

if __name__ == "__main__":
    assemble(True)
    main = assemble(False)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = main
    main.select_set(True)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type=='VIEW_3D':
                space=area.spaces.active
                space.clip_start = .01
                space.region_3d.view_distance = 6.25
                space.region_3d.view_location = (0,0,.63)
                space.region_3d.view_rotation = (Vector((0,0,.63))-Vector((3.1,-5.3,2.51))).to_track_quat('-Z','Y')
                space.shading.color_type='MATERIAL'
                space.shading.light='MATCAP'
                space.overlay.show_overlays=False
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/"Mistral.blend"),compress=True)
