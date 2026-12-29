"""Editable models for the shoreline and mountain passes. Run in background Blender 5.2."""
from pathlib import Path
from math import sin,cos,pi,tau,exp
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent))
import mistral as base
from mistral import bpy, Vector, Part, tube, prism, ellipsoid, panel, finish, materials, lerp
ROOT=Path(__file__).resolve().parent
OUT=ROOT.parent/"assets"/"world"
OUT.mkdir(parents=True,exist_ok=True)
bpy.context.scene.name="Punta Verde"
palette={"Ivory":"fff6dc","Stone":"bcad95","Window":"294359","Steel":"486077",
         "Coral":"e95336","Sky":"7cd7ee","Walnut":"a76949","Red":"c72d28",
         "Cream":"ffeecc","Navy":"1f3f67","Turquoise":"1ea4b1","Bronze":"8b4a12",
         "Flag":"f5b12a","Gold":"ffbf22","Lamp":"fff387","Edge":"fffbdd",
         "Reef":"759373","Sail":"fffdf5","Aqua":"149ac5","Cliff":"b7b9ac",
         "Ash":"959690","Calx":"dde1d9","Igneous":"a0a5a6","Olive":"8e995d"}
for name,c in palette.items():
    finish(name,c)
finish("Packed","ffffff")
def packed_export(part,location):
    original=part.make()
    copy=original.copy()
    mesh=original.data.copy()
    copy.data=mesh
    copy.name=part.name+"Asset"
    base.group.objects.link(copy)
    # Store a colour per corner. Every prop is a single draw after export.
    colors=mesh.color_attributes.new(name="Col",type="BYTE_COLOR",domain="CORNER")
    for face in mesh.polygons:
        m=mesh.materials[face.material_index]
        rgb=tuple(min(1.,max(.0,v))**(1./2.2) for v in m.diffuse_color[:3])
        for idx in face.loop_indices:
            colors.data[idx].color=rgb+(1.,)
        face.material_index=0
    mesh.materials.clear()
    mesh.materials.append(materials["Packed"])
    mesh.update()
    bpy.ops.object.select_all(action="DESELECT")
    copy.select_set(True)
    bpy.context.view_layer.objects.active=copy
    bpy.context.view_layer.update()
    print(part.name, "size",tuple(round(x,3) for x in copy.dimensions))
    bpy.ops.export_scene.gltf(filepath=str(OUT/(part.name+".glb")),use_selection=True,
                            export_format="GLB",export_yup=True,export_tangents=False,export_normals=True,
                            export_vertex_color="ACTIVE",export_all_vertex_colors=True,
                            export_materials="EXPORT",export_animations=False,export_cameras=False,
                            export_lights=False)
    bpy.data.objects.remove(copy,do_unlink=True)
    bpy.data.meshes.remove(mesh)
    original.location=location
    return original

def begin(name):
    base.group=bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(base.group)
    return Part(name)

def revolve(p,contour,key,n=24,ox=0,oy=0,flat=False):
    rows=[[(ox+r*cos(i*tau/n),oy+r*sin(i*tau/n),z) for i in range(n)] for z,r in contour]
    p.grid(rows,key,loop=True,caps=True,smooth=not flat)

def deck(p,label,coords,z,h):
    prism(p,[(x,y,z) for x,y in coords],(0,0,h),label)

def box(p,o,s,key):
    x,y,z=o
    a,b,c=(v*.5 for v in s)
    deck(p,key,[(x-a,y-b),(x+a,y-b),(x+a,y+b),(x-a,y+b)],z-c,2*c)

def ring(p,radius,z,width,key,n=28):
    tube(p,[(radius*cos(i*tau/n),radius*sin(i*tau/n),z) for i in range(n)],width,key,count=5,loop=True)

def reef():
    for k in range(2):
        name=["Gneiss","Schist"][k]
        obj=begin(name)
        # Eroded layers shift laterally. Secondary lobes interrupt the silhouette.
        blocks=[(0,0,1.,1.,.94,.0),(-.44,.23,.54,.77,.75,.39),
                (.41,-.31,.59,.5,.69,.74),(-.48,-.46,.42,.4,.51,.63)]
        if k==1: blocks=blocks[:2]
        for index,(dx,dy,wx,wy,wz,ph) in enumerate(blocks):
            sides=[11,9,23][k]
            bands=[(-.21,.93),(.14,.97),(.57,.85),(.77,.761),(.89,.552),(.96,.163)]
            if k==1: bands=[(-.22,1.0),(.43,.87),(.72,.7),(.90,.405),(.97,.178)]
            rows=[]
            for j,(z,r) in enumerate(bands):
                row=[]
                for i in range(sides):
                    a=i*tau/sides+ph+k*.283+sin(i*2.3+1.31*j)*.043
                    notch=.12*sin(a*3+j*.1+5.*k)+.067*cos(a*5.+.48*j)+.031*cos(a*8.+j*1.46)
                    u=r*(1.+notch)
                    shift=.127*sin(z*2.+ph+k)
                    x=dx+wx*(cos(a)*u+shift)
                    y=dy+wy*(sin(a)*u+z*.086)
                    h=wz*(z+.045*sin(a*4.+j*.39)+.052*cos(a*2.-j*.19))
                    row.append((x,y,h))
                rows.append(row)
            obj.grid(rows,["Cliff","Ash","Igneous","Cliff","Calx","Cliff"][index],
                     loop=True,caps=True,smooth=False)
        packed_export(obj,(k*3.-3.,-8.,0))

def yacht():
    obj=begin("Sirocco")
    rows=[]
    body=[(-3.74,.62,.99),(-3.4,1.12,.91),(-2.49,1.377,.84),(-1.,1.43,.818),
          (.6,1.364,.872),(2.23,1.01,.994),(3.67,.388,1.179),(4.11,.046,1.33)]
    for y,w,h in body:
        rows.append([(x*w,y,z) for x,z in [(-1.,h),(-.994,h-.159),(-.924,h-.54),
            (-.63,-.254),(0,-.561),(.63,-.254),(.924,h-.54),(.994,h-.159),(1.,h)]])
    obj.grid(rows,lambda i,j: "Ivory" if j not in (1,6) else "Navy",loop=True,reverse=True)
    panel(obj,rows[0],"Ivory")
    panel(obj,rows[-1],"Ivory",True)
    for side in [-1.,1.]:
        tube(obj,[(side*w,y,h) for y,w,h in body],.057,"Walnut")
        tube(obj,[(side*w*.94,y,h+.479) for y,w,h in body],.022,"Alloy",count=4)
        for y,w,h in body:
            tube(obj,[(side*w*.94,y,h),(side*w*.94,y,h+.48)],.027,"Steel",count=5)
    deck(obj,"Walnut",[(-.89,-3.29),(.89,-3.29),(.89,-1.6),(-.89,-1.6)],.87,.158)
    ringrows=[]
    for z,width,length in [(.85,.991,2.13),(1.19,.909,1.73),(1.538,.794,1.58),(1.646,.79,1.55)]:
        ringrows.append([(width*x,length*y,z) for x,y in [(-1,-1),(1,-1),(1,.61),(.521,1),(-.521,1),(-1,.61)]])
    obj.grid(ringrows,lambda i,j:"Window" if i==1 else "Ivory",loop=True)
    panel(obj,ringrows[-1],"Ivory")
    tube(obj,[(0,.26,1.46),(0,.26,12.757)],[.101,.049],"Alloy",count=9)
    tube(obj,[(0,.26,2.326),(0,-3.692,2.326)],.063,"Navy")
    for s in [-1,1]:
        tube(obj,[(0,.26,11.7),(s*1.08,-1.,1.11)],.017,"Steel",count=4)
    tube(obj,[(0,.26,12.62),(0,4.03,1.23)],.017,"Steel",count=4)
    # Cambered triangular sails, three intersecting colour panels.
    for front in [True,False]:
        net=[]
        for i in range(13):
            u=i/12
            width=(1.-u)*3.43+.046
            z=(2.16+8.43*u) if front else 2.45+9.89*u
            row=[]
            for j in range(7):
                t=j/6
                curve=sin(t*pi)*width*.193
                row.append((curve+.056*t if front else curve-.376*t,
                          (.434 if front else .111)+(1 if front else -1)*width*t,z-.177*sin(t*pi)))
            net.append(row)
        def color(i,j):
            if front:
                return "Turquoise" if i in (2,3) else ("Aqua" if i in (0,1) else "Sail")
            return "Coral" if (i in (6,7) or j==5) else ("Navy" if i==4 else "Sail")
        obj.grid(net,color,reverse=not front)
        tube(obj,[row[-1] for row in net],.024,"Navy",count=4)
    panel(obj,[(0,.27,12.73),(0,-1.085,12.51),(0,.26,12.26)],"Coral")
    packed_export(obj,(-10,0,0))

def beacon():
    obj=begin("Belvedere")
    revolve(obj,[(-9,7.7),(-.3,6.945),(.0,6.98),(.42,6.99)],"Stone",32)
    revolve(obj,[(.41,4.5),(1.,4.5),(1.3,4.17),(2.,4.12)],"Ivory",32)
    for j in range(5):
        z=2+j*4.34
        r=4.079-j*.326
        revolve(obj,[(z,r),(z+4.35,r-.326)],"Red" if j%2 else "Sail",32)
        ring(obj,r+.018,z,.061,"Ivory",32)
        for k in range(3):
            a=(k*2./3.+.16*j)*pi
            frame=Vector((cos(a),sin(a),0))*(r-.131)
            pos=frame+Vector((0,0,z+2.09))
            tangent=Vector((-sin(a),cos(a),0))
            points=[pos+tangent*x+Vector((0,0,h)) for x,h in [(-.398,-.792),(.398,-.792),
                    (.398,.652),(.168,.859),(-.168,.859),(-.398,.652)]]
            panel(obj,points,"Window")
            tube(obj,points,.078,"Steel",count=5,loop=True)
            tube(obj,[pos+Vector((0,0,-.737)),pos+Vector((0,0,.79))],.027,"Alloy",count=4)
    deck_z=23.7
    revolve(obj,[(deck_z,2.53),(24.1,2.69),(24.6,3.719),(24.94,3.73)],"Navy",32)
    for i in range(20):
        a=tau*i/20
        x=3.53*cos(a)
        y=3.53*sin(a)
        tube(obj,[(x,y,24.88),(x,y,26.18)],.057,"Steel",count=5)
        if i%2==0:
            tube(obj,[(x*.7,y*.7,24.91),(x*.7,y*.7,28.43)],.1,"Navy",count=5)
    for z in [25.49,26.177]:
        ring(obj,3.53,z,.077,"Steel")
    revolve(obj,[(24.891,2.511),(25.67,2.511)],"Ivory",24)
    revolve(obj,[(25.63,2.42),(28.54,2.39)],"Lamp",24)
    for z in [25.67,27.228,28.46]:
        ring(obj,2.47,z,.086,"Navy")
    revolve(obj,[(28.445,2.84),(28.76,2.986),(30.079,1.69),(30.55,.57)],"Coral",24)
    revolve(obj,[(30.55,.64),(30.856,.611),(31.123,.161),(33.87,.07)],"Navy",14)
    ellipsoid(obj,(0,0,33.83),(.225,.225,.318),"Gold",12,6)
    tube(obj,[(3.19,-.13,.442),(3.24,-.13,4.107)],.15,"Steel")
    packed_export(obj,(0,11,0))

def medal():
    obj=begin("Voltage")
    # Face in -Y. The cutout remains readable from both sides.
    loop=[]
    for i in range(44):
        a=tau*i/44
        loop.append([(r*cos(a),z,r*sin(a)) for r,z in [(.916,-.058),(.949,-.092),
             (1.036,-.092),(1.087,-.053),(1.087,.053),(1.036,.092),(.949,.092),(.916,.058)]])
    obj.grid(loop,lambda i,j: ["Bronze","Gold","Edge","Gold","Edge","Gold","Bronze","Bronze"][j],loop=True,close=True)
    for i in range(14):
        a=i*tau/14
        tube(obj,[(1.011*cos(a),-.097,1.011*sin(a)),(1.038*cos(a),-.099,1.038*sin(a))],.016,"Edge",count=4)
    points=[(.238,.78),(-.586,-.107),(.011,-.107),(-.196,-.774),(.592,.115),(-.043,.115)]
    prism(obj,[(x,-.076,z) for x,z in points],(0,.157,0),"Gold")
    prism(obj,[(x*.823,-.086,z*.82) for x,z in points],(0,.008,0),"Edge")
    packed_export(obj,(0,-12,1.2))

from terrace import fixtures, massif
reef()
massif(begin,packed_export)
fixtures(begin,packed_export,box,revolve)
yacht()
beacon()
medal()
bpy.ops.object.select_all(action="DESELECT")
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=="VIEW_3D":
            space=area.spaces.active
            space.region_3d.view_distance=47
            space.region_3d.view_location=(-3,3,12)
            space.shading.color_type="MATERIAL"
            space.overlay.show_overlays=False
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/"Harbor.blend"),compress=True)
