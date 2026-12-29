"""Original five-door and soft-roader for free-drive traffic."""
import sys
from pathlib import Path
from math import cos, sin, tau, pi, sqrt
sys.path.insert(0,str(Path(__file__).resolve().parent))
import mistral as base
from mistral import Part, tube, panel, prism, ellipsoid, Vector, bpy, lerp, export, ROOT
bpy.context.scene.name="Port traffic"

def tire(obj,x,y,r):
    s=1 if x>0 else -1
    pos=Vector((x,y,r))
    def v(u,rad,a):
        return pos+Vector((s*u,rad*sin(a),rad*cos(a)))
    rows=[]
    for depth,rad in [(-.149,.54),(-.144,.93),(-.066,1.),(.097,1.),(.13,.913),(.129,.672)]:
        rows.append([v(depth,rad*r,tau*k/16) for k in range(16)])
    obj.grid(rows,"Rubber",loop=True,close=True,reverse=s<0)
    tube(obj,[v(.05,0,0),v(.132,0,0)],r*.701,"Alloy",count=16)
    tube(obj,[v(.135,0,0),v(.137,0,0)],r*.61,"Carbon",count=16)
    for j in range(6):
        f=tau*j/6
        p=[v(.145,.029,f-.57),v(.146,.58*r,f-.165),v(.144,.627*r,f+.152),v(.145,.032,f+.616)]
        panel(obj,p,"Alloy")
    tube(obj,[v(.131,0,0),v(.154,0,0)],.05,"Carbon",count=8)

def vehicle(suv):
    name="Tide" if suv else "Volta"
    base.group=bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(base.group)
    obj=Part(name+"Body")
    w=.988 if suv else .907
    length=2.257 if suv else 1.979
    axle=1.392 if suv else 1.194
    r=.366 if suv else .318
    belt=1.147 if suv else .978
    high=1.78 if suv else 1.548
    tire_width=w-.106
    ys=[-length,-length+.161,-length+.27,-axle+.513,0.,axle-.468,length-.188,length]
    for fy in [-axle,axle]:
        for j in range(13):
            ys.append(fy+cos(pi*j/12)*(r+.047))
        for s in [-1,1]:
            ys.append(fy+s*(r+.074))
    ys=sorted(set(ys))
    for s in [-1,1]:
        rows=[]
        for y in ys:
            d=min(abs(y-axle),abs(y+axle))
            h=r+sqrt(max(.0,(r+.047)**2-d*d)) if d<=r+.04701 else (.214 if suv else .139)
            f=max(.0,(y-.673)/(length-.673))
            v=belt-.187*f+(.04 if suv else .0)*cos(pi*y/length)
            width=w-.056*max(.0,(abs(y)-length+.29)/.29)
            rows.append([(s*x,y,z) for x,z in [(0,v+.012),(.805*width,v),(.955*width,v-.024),
                (width,v-.093),(.996*width,lerp(v-.099,h,.38)),(.982*width,h+.054),(.973*width,h),
                (.645*width,h-.02)]])
        obj.grid(rows,lambda i,j:"Carbon" if j>=5 else "Lacquer",reverse=s<0)
        for end in [0,-1]:
            y=rows[end][0][1]
            panel(obj,rows[end]+[(0,y,.161)],"Lacquer")
        for y in [-axle,axle]:
            tire(obj,tire_width*s,y,r)
            lip=[(s*w*.993,y+cos(pi*k/12)*(r+.049),r+sin(pi*k/12)*(r+.049)) for k in range(13)]
            tube(obj,lip,.031 if suv else .014,"Carbon" if suv else "Lacquer",count=4)
            panel(obj,[(s*w*.62,y,z) for x,y,z in lip],"Rubber")
        tube(obj,[(s*w,-axle+r,.216),(s*w,axle-r,.216)],.041,"Carbon",count=4)
        # Tapered cabin, tinted glass and rear quarter window.
        cabin=[(-length+.021,.99,belt-.13),(-length+.112,.951,belt+.12),
               (-length+.375,.831,high-.126),(-length+.57,.755,high-.045),
               (-.211,.763,high),(.46,.756,high-.065),(.627,.792,high-.118),
               (1.158,.945,belt-.053),(1.248,.94,belt-.134)]
        arc=[]
        for y,q,z in cabin:
            arc.append([(s*x*w,y,t) for x,t in [(0,z),(q*.861,z-.005),(q*.968,z-.033),
                (q,z-.084),(.962,belt-.063),(.947,belt-.177)]])
        def paint(i,j):
            if j in (1,2,4) or i in (0,7):return "Lacquer"
            if j==0 and 2<=i<6:return "Carbon" if suv else "Lacquer"
            if i==1 and j==3:return "Lacquer"
            return "Glass"
        obj.grid(arc,paint,reverse=s<0)
        for j in [2,4,6]:
            tube(obj,[arc[j][3],arc[j][4]],.053 if j!=4 else .034,"Carbon",count=5)
        tube(obj,[arc[1][4],arc[-2][4]],.012,"Alloy",count=4)
        for y in [-.934,.006]:
            tube(obj,[(s*w,y,belt-.153),(s*w,y+.154,belt-.151)],.017,"Alloy",count=5)
        ellipsoid(obj,(s*(w+.083),.741,belt+.045),(.107,.088,.064),"Lacquer",9,4)
        if suv:
            tube(obj,[(s*(w-.367),y,z+.053) for y,q,z in cabin[2:6]],.025,"Alloy",count=6)
        # Corner light assemblies are separate geometry with reflective lenses.
        for rear in [True,False]:
            dy=-1 if rear else 1
            a=belt-(.132 if rear else .29)
            y=length*dy
            rgb="Ribbon" if rear else "Matrix"
            optic=[(s*x*w,y+dy*offset,a+height) for x,offset,height in [
                (.413,.024,.01),(.772,.031,.02),(.929,.028,.053),(.952,-.254,.069)]]
            tube(obj,optic,.084,"Carbon",count=5)
            tube(obj,[(x,u+dy*.033,z+.021) for x,u,z in optic],.049,rgb,count=6)
            if rear:
                tube(obj,[(s*.879*w,y-.05,a-.031),(s*.851*w,y-.044,a-.158)],.046,rgb)
                tube(obj,[(0,y-.008,a-.066),(s*.68*w,y-.02,a-.048)],.021,"Carbon")
        tube(obj,[(0,-length-.027,.249),(s*w*.85,-length-.029,.284),(s*w*.97,-length+.157,.287)],.097,"Carbon",count=5)
        tube(obj,[(0,length+.024,.261),(s*w*.74,length+.039,.26),(s*w*.979,length-.19,.293)],.066,"Carbon")
    for y in [-length,length]:
        z=belt*.598
        if y>0:
            prism(obj,[(-.51,y,z+.194),(.51,y,z+.194),(.412,y,.321),(-.412,y,.321)],(0,.041,0),"Mesh")
            for j in range(3):
                tube(obj,[(-.419,y+.048,.413+.092*j),(.419,y+.048,.413+.092*j)],.013,"Alloy",count=4)
        else:
            tube(obj,[(-.633,y+.273,high-.111),(.633,y+.273,high-.111)],.063,"Lacquer",count=6)
        prism(obj,[(-.228,y,z-.069),(.228,y,z-.069),(.228,y,z+.069),(-.228,y,z+.069)],(0,.079 if y>0 else -.036,0),"Alloy")
    prism(obj,[(-.69,-length+.044,.19),(.69,-length+.044,.19),(.69,length-.044,.19),(-.69,length-.044,.19)],(0,0,.196),"Carbon")
    body=obj.make()
    export(name,[body])
    body.location.x=1.78 if suv else -1.78
    return body

vehicle(False)
vehicle(True)
bpy.ops.object.select_all(action="DESELECT")
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=="VIEW_3D":
            space=area.spaces.active
            space.region_3d.view_distance=9.6
            space.region_3d.view_location=(0,0,.67)
            space.shading.color_type="MATERIAL"
            space.overlay.show_overlays=False
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/"Traffic.blend"),compress=True)
