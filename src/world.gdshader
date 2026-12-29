shader_type spatial;
render_mode cull_disabled, fog_disabled, ambient_light_disabled, specular_disabled;
uniform bool realtime=false;
uniform int surface_type = 0;
uniform bool sunset = false;
uniform sampler2D city_shadows : filter_linear_mipmap, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D variation : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rough_map : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 w;
varying float mist;
varying float range_m;

void vertex() {
    w = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
    range_m = distance(w, CAMERA_POSITION_WORLD);
    mist = smoothstep(6.,825.,range_m)*.614+smoothstep(600.,1490.,range_m)*.266;
}
vec3 water(vec3 pos,vec3 eye,float tm,float dist,bool warm) {
    vec2 p=pos.xz;
    vec2 uv=p*vec2(.0046,.0116)+vec2(.007,.029)*tm;
    float surf=texture(grain,uv).r;
    float spray=texture(grain,vec2(p.y*.0041,p.x*.012)+vec2(.013,-.009)*tm).r;
    float wave=texture(grain,p*.0026+vec2(-.006,.008)*tm).r;
    vec3 normal=normalize(vec3((wave+spray-1.)*.13,1.,(surf+spray-1.)*.19));
    vec3 d=reflect(eye,normal);
    vec2 skyuv=vec2(fract(atan(d.x,-d.z)/PI+.47),clamp(.924-d.y*1.872,.0,.94));
    vec3 env=textureLod(panorama,skyuv,2.18+wave*2.8).rgb;
    float incidence=pow(1.-clamp(abs(dot(eye,normal)),0.,1.),3.);
    bool inland=(p.x>468. && p.x<1573. && p.y<895. && p.y>-865.);
    vec3 deep=inland ? vec3(.05,.327,.356):vec3(.035,.326,.53);
    vec3 shallow=inland?vec3(.077,.656,.587):vec3(.08,.739,.742);
    vec3 base=mix(shallow,deep,smoothstep(.0,173.,dist));
    vec3 c=mix(base,env*vec3(.95,1.,1.11),incidence*(inland?.79:.645));
    c+=(surf+spray+wave-1.55)*.053;
    vec3 light=normalize(vec3(-.703,warm?.156:.346,-.75));
    float sun=clamp(dot(d,light),.0,1.);
    c+=pow(sun,88.)*vec3(1.,.68,.37)*(.31+smoothstep(.7,1.78,surf+spray));
    c+=vec3(.73,.853,.94)*smoothstep(1.68,1.942,surf+spray)*.55;
    return c;
}

void fragment() {
    vec3 c=COLOR.rgb;
    vec3 eye=normalize(w-CAMERA_POSITION_WORLD);
    if(surface_type==1) {
        c=water(w,eye,TIME,range_m,sunset);
    } else if(surface_type==2) {
        // Real aggregate at tyre height. The larger, rotated pass breaks up repetition.
        vec2 px=vec2(w.x-w.z,w.x+w.z);
        float bed=texture(ground_map,w.xz*.273).g;
        float v=texture(variation,px*.0401).g;
        float detail=texture(variation,w.xz*.219).g;
        float street=texture(grain,w.xz*.0021).r;
        float ramp=smoothstep(.05,.93,-eye.y);
        if(COLOR.r>COLOR.b) {
            vec3 dirt=texture(rough_map,w.xz*.134).rgb;
            c=dirt*1.31+vec3(.053,.063,.043)+(v-.57)*.247+(detail-.56)*.29;
        } else {
            c = mix(vec3(.268,.281,.305),vec3(.415,.422,.43),step(.4,COLOR.r));
            c += (bed-.28)*1.23+(v-.56)*.416+(detail-.559)*.447+(street-.51)*.032;
            c += vec3(.079,.092,.108)*(1.-ramp)*.81;
        }
    } else if (surface_type==3) {
        // Vertex channels hold biome weights rather than hard boundaries between tiles.
        vec3 fine=texture(ground_map,w.xz*.192).rgb;
        vec3 aerial=texture(variation,w.xz*.0173).rgb;
        float scattered=texture(grain,w.xz*.0028).r;
        float micro=dot(fine,vec3(.3,.59,.11));
        float larger=dot(aerial,vec3(.3,.59,.11));
        float mottling=clamp(larger*2.88-1.16+scattered*.38,.0,1.);
        vec3 grass=mix(vec3(.316,.472,.235),vec3(.615,.709,.339),mottling);
        grass+=vec3(.164,.059,.0)*COLOR.b;
        grass+=(micro-.511)*.716+(larger-.382)*.378;
        vec3 gravel=texture(rough_map,w.xz*.137).rgb;
        float h=COLOR.a;
        vec3 zone=mix(grass,gravel*vec3(1.455,1.475,1.446),smoothstep(.05,.92,COLOR.r+(micro-.5)*.34));
        vec3 highland=aerial*vec3(.914,1.146,1.25)+vec3(.137,.106,.115)+(micro-.51)*.52;
        vec3 snow=vec3(.824,.88,.909)+(gravel.g-.49)*.302+(larger-.414)*.239;
        zone=mix(zone,highland,smoothstep(.0,.4,COLOR.g));
        zone=mix(zone,snow,smoothstep(.44,.59,COLOR.g+(larger-.412)*.235));
        c=zone*h;
    } else if(surface_type==7) {
        vec3 n=normalize(cross(dFdx(w),dFdy(w)));
        float light=max(dot(n,normalize(vec3(-.71,.82,.36))),.0);
        float sunny=.73+light*.31;
        c*=sunny;
        if(COLOR.g>.59 && COLOR.b<.245 && COLOR.r>.96) c+=vec3(.166,.096,0.);
    } else {
        float shade=texture(grain,vec2(w.x+w.z,w.y*.94)*.075).r;
        c=c*vec3(.978,.962,.949)+vec3(.018,.014,.011)+(shade-.5)*.048;
    }
    if(abs(w.x)<379. && abs(w.z)<379. && w.y<11. && surface_type!=1) {
        float umbra=texture(city_shadows,(w.xz+384.)/768.).r;
        float amount=realtime ? .28+.72*smoothstep(69.,104.,range_m) : 1.;
        c*=mix(vec3(1.),vec3(.528,.651,.768),amount*umbra*(1.-smoothstep(4.,11.,w.y)));
    }
    vec3 fog=vec3(.558,.701,.798);
    if(sunset){
        fog=vec3(.972,.658,.535);
        c=c*vec3(1.04,.751,.67)+vec3(.024,.016,.063);
        if(surface_type==1) c=mix(c,vec3(.88,.511,.387),.24);
    }
    ALBEDO=mix(c,fog,mist);
}


void light() {
    vec3 shade = vec3(.55,.662,.778);

    DIFFUSE_LIGHT += mix(shade,vec3(1.),ATTENUATION);
}
