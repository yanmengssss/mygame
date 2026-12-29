"""Terrace and promenade furniture for Harbor.blend, metre scale."""
from math import sin,cos,tau,pi,exp
from mathutils import Vector,noise
from mistral import tube, prism, panel, ellipsoid, Part


def fixtures(begin, packed_export, box, revolve):
    def bench():
        obj=begin("BelvedereBench")
        for i in range(6):
            y=-.304+.119*i
            box(obj,(0,y,.516),(2.06,.099,.056),"Walnut")
        for i in range(4):
            box(obj,(0,.281+i*.037,.67+i*.13),(2.06,.059,.107),"Walnut")
        for sign in [-1,1]:
            x=.774*sign
            for y in [-.211,.224]:
                box(obj,(x,y,.241),(.078,.065,.489),"Navy")
            box(obj,(x,0,.44),(.092,.67,.077),"Navy")
            tube(obj,[(x,.185,.44),(x,.295,.697),(x,.398,1.103)],.041,"Navy",count=5)
            tube(obj,[(x,-.297,.47),(x,-.259,.791),(x,.27,.791)],.032,"Navy",count=5)
        packed_export(obj,(-7,-7,0))

    def cafe():
        obj=begin("Bistro")
        revolve(obj,[(.03,.289),(.098,.283),(.174,.075),(.911,.051)],"Navy",10)
        revolve(obj,[(.893,.561),(.978,.582)],"Walnut",18)
        for i in [-1,1]:
            x=i*.927
            for sign in [-1,1]:
                y=.207*sign
                start=x-.265*i
                end=x+.274*i
                tube(obj,[(start,y,.031),(end,y,.513),(x+.351*i,y,1.092)],.027,"Steel",count=5)
                tube(obj,[(end,y,.03),(start,y,.522)],.026,"Navy",count=5)
            for j in range(4):
                box(obj,(x-.192+j*.128,.0,.514),(.108,.522,.045),"Turquoise")
            for j in range(3):
                box(obj,(x+i*(.321+j*.012),.0,.811+j*.114),(.054,.546,.093),"Turquoise")
        for i in [-1,1]:
            revolve(obj,[(.981,.061),(1.117,.073)],"Ivory",8,ox=i*.371)
        revolve(obj,[(.981,.106),(1.21,.142)],"Stone",8)
        ellipsoid(obj,(0,0,1.232),(.18,.17,.147),"Reef",9,4)
        ellipsoid(obj,(.073,.045,1.339),(.106,.085,.106),"Coral",7,3)
        packed_export(obj,(-3,-12,0))

    def planter():
        obj=begin("Vaso")
        for h,length,depth,key in [(.061,2.17,.77,"Steel"),(.345,2.265,.826,"Stone"),
                                   (.636,2.359,.92,"Ivory"),(.701,2.16,.746,"Walnut")]:
            box(obj,(0,0,h),(length,depth,.553 if key=="Stone" else .111),key)
        for i in [-1,1]:
            for y in [-.394,.394]:
                box(obj,(1.05*i,y,.342),(.107,.087,.519),"Ivory")
        packed_export(obj,(4.,-11.,0))

    def umbrella():
        obj=begin("Parasol")
        revolve(obj,[(.015,.371),(.12,.351),(.215,.164),(.23,.068),(3.2,.051)],"Ivory",10)
        for i in range(12):
            a=tau*i/12
            b=tau*(i+1)/12
            rows=[]
            for h,t in [(3.33,.048),(3.13,.843),(2.813,1.466),(2.536,1.859),(2.34,1.859)]:
                rows.append([(cos(tau_)*t,sin(tau_)*t,h+(.061 if j==1 else .0)) for j,tau_ in enumerate([a,(a+b)*.5,b])])
            obj.grid(rows,"Coral" if i%2==0 else "Cream",reverse=True)
            tube(obj,[(0,0,3.291),(cos(a),sin(a),3.024),(1.85*cos(a),1.85*sin(a),2.55)],.019,"Ivory",count=4)
        ellipsoid(obj,(0,0,3.34),(.091,.091,.091),"Ivory",9,4)
        packed_export(obj,(7,-7,0))

    def torch():
        obj=begin("Promenade")
        revolve(obj,[(0,.226),(.16,.23),(.223,.165),(.47,.157),(.514,.109),(3.093,.086)],"Navy",10)
        revolve(obj,[(.514,.133),(.64,.133)],"Bronze",10)
        for i in range(2):
            side=1 if i==0 else -1
            height=3.92 if i==0 else 3.56
            tube(obj,[(0,0,2.904),(.111*side,0,height-.62),(.416*side,0,height-.483),
                (.449*side,0,height-.366)],.057,"Navy",count=6)
            x=.451*side
            revolve(obj,[(height-.4,.157),(height-.334,.201)],"Navy",8,ox=x)
            revolve(obj,[(height-.34,.155),(height+.12,.247)],"Lamp",8,ox=x)
            revolve(obj,[(height+.117,.297),(height+.193,.294),(height+.388,.054)],"Navy",8,ox=x)
            for k in range(4):
                a=k*tau/4+.375
                tube(obj,[(x+cos(a)*.167,sin(a)*.167,height-.378),
                          (x+cos(a)*.253,sin(a)*.253,height+.164)],.018,"Navy",count=4)
        packed_export(obj,(8,-12,0))

    bench()
    cafe()
    planter()
    umbrella()
    torch()


def massif(begin, export):
    obj=begin("Ridge")
    # Multiple drainage scales break up edges and the slow tilt of the two main ridges.
    resolution=73
    heights=[]
    def peak(x,y,u,v,width,length):
        return exp(-((x-u)**2/width**2+(y-v)**2/length**2))
    for i in range(resolution):
        x=i*2./(resolution-1)-1.
        row=[]
        for j in range(resolution):
            y=j*2./(resolution-1)-1.
            pt=Vector((x*2.07,y*2.07,.4728))
            mountain=noise.ridged_multi_fractal(pt,.98,2.095,6.,.974,2.)
            grain=noise.noise_vector(pt*3.8)[0]
            u=x+sin(y*4.1)*.064+.021*grain
            v=y+.021*grain
            cone=1.-(u*u*.96+v*v*1.34)**.57
            cap=peak(u,v,-.07,-.22,.46,.61)*.26+peak(u,v,.482,.24,.374,.38)*.42
            cap+=peak(u,v,-.515,.226,.31,.417)*.286
            level=min(.99,max(.0,cone+.04))
            h=cone*.68+cap-.135+level**.77*(.228*mountain+.031*grain)
            h-=max(.0,max(abs(x),abs(y))-.879)*1.45
            row.append((x,y,h))
        heights.append(row)
    obj.grid(heights,"Cliff",reverse=True,smooth=True)
    export(obj,(.0,-16.,.0))
