shader_type spatial;
render_mode cull_disabled, fog_disabled, ambient_light_disabled, specular_disabled;
uniform bool realtime=false;

uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D city_shadows : filter_linear_mipmap, repeat_disable;
uniform int finish = 0;
uniform vec3 tint : source_color = vec3(1., .61, .05);
uniform bool braking = false;
uniform bool sunset = false;
uniform bool traffic = false;
varying vec3 w;
varying vec3 loc;
varying vec3 dir;
varying float shadow;

void vertex() {
    loc = VERTEX;
    w = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
    dir = normalize(MODEL_NORMAL_MATRIX * NORMAL);
    shadow = 0.;
    if (abs(w.x)<381. && abs(w.z)<381.) {
        shadow = textureLod(city_shadows, (w.xz+384.)/768., 1.1).r*(realtime?.365:1.);
    }
}

float lattice(vec2 point) {
    vec2 cell=vec2(1.,1.73205);
    vec2 a = mod(point,cell)-cell*.5;
    vec2 b = mod(point+cell*.5,cell)-cell*.5;
    vec2 p = abs(dot(a,a)<dot(b,b) ? a : b);
    return smoothstep(.31,.46,max(dot(p,vec2(.5,.866)),p.x));
}
void fragment() {
    vec3 eye = normalize(CAMERA_POSITION_WORLD-w);
    vec3 n = normalize(dir);
    if (dot(n, eye)<0.) n = -n;
    vec3 r = reflect(-eye,n);
    float facing = max(.0,dot(n,eye));
    float fresnel = pow(1.-facing,3.);
    vec3 light = normalize(vec3(-.77,sunset?.24:.86,.38));
    float sunny = max(0.,dot(n,light));
    float glint = max(0.,dot(r,light));
    float up = .5+.5*n.y;
    vec3 ambient = mix(vec3(.13,.135,.17),vec3(.65,.76,.96),up);
    vec3 key = sunset?vec3(1.,.58,.23):vec3(1.,.929,.787);
    vec3 lum = ambient*.72+key*sunny*(1.-shadow)*.54;
    float angle = atan(r.x,-r.z)/3.141593;
    vec2 uv = vec2(1.-abs(fract(angle+.48)*2.-1.),clamp(.94-r.y*.86,.02,.94));
    vec3 environment = textureLod(panorama,uv,finish==3?1.5:2.9).rgb;
    vec3 ground = mix(vec3(.105,.118,.14), vec3(.42,.48,.42), smoothstep(-.47,-.02,r.y));
    environment = mix(ground,environment,smoothstep(-.055,.095,r.y));
    environment *= (sunset?vec3(1.,.69,.51):vec3(1.))*(1.-shadow*.68);
    vec3 spec = key*(pow(glint,95.)*.52 + pow(glint,270.)*.95)*(1.-shadow);
    float band = smoothstep(.025,.087,r.y)-smoothstep(.125,.285,r.y);
    vec3 c;
    if (finish==0) {
        float shine = .38+.63*up+.18*sunny;
        vec3 enamel = tint*vec3(1.,.92,.83)*
            (.44+lum*.74)*shine;
        enamel *= mix(vec3(.53,.62,.68),vec3(1.),smoothstep(.07,.54,loc.y));
        c = enamel*(1.-fresnel*.34)+environment*(.14+.63*fresnel)+spec;
        c += environment*band*.23;
        c += max(n.y-.88,.0)*vec3(.84,.91,1.);
        c += key*pow(max(.0,dot(r,normalize(vec3(.7,.43,-.96)))),92.)*.6;
    } else if (finish==1) {
        c = vec3(.059,.077,.095)*(.52+lum) + environment*(.09+.26*fresnel)+spec*.39;
    } else if (finish==2) {
        c = (environment*.87+lum*.31)+spec;
    } else if (finish==3) {
        c = vec3(.024,.048,.074)+environment*(.18+.28*up+.43*fresnel)+spec*.56;
        c *= vec3(.85,.947,1.04);
        c += vec3(.084,.11,.13)*band;
    } else if (finish==4) {
        c = vec3(.088,.095,.106)*(.5+lum)+spec*.09;
    } else if (finish==5) {
        float f=traffic?.3:lattice((loc.xy+vec2(loc.z,0.))*37.);
        c = vec3(.02,.023,.029) + f*vec3(.078,.083,.092)*(.62+lum);
    } else if (finish==6) {
        c = vec3(.51,.008,.059)*(.51+lum)+environment*.12+spec;
    } else if (finish==7) {
        c = braking ? vec3(1.,.52,.38) : vec3(1.,.03,.105);
        if (!braking && abs(loc.x)<.4 && loc.y>.91) c=vec3(.27,.02,.04);
    } else if (finish==8) {
        c=vec3(.78,.972,1.);
    } else if (finish==9) {
        c=vec3(.998,.22,.05)*(.43+lum)+spec;
    } else {
        c=vec3(.0,.692,1.);
    }
    if (finish < 7) {
        c *= mix(vec3(1.),vec3(.66,.725,.822),shadow);
        if (sunset) c = c*vec3(1.06,.85,.77)+vec3(.014,.006,.037);
    }
    float haze=smoothstep(14.,650.,distance(w,CAMERA_POSITION_WORLD));
    ALBEDO=mix(clamp(c,.0,1.),sunset?vec3(.99,.68,.56):vec3(.72,.843,.919),haze);
}


void light() {
    vec3 shade = vec3(.55,.662,.778);
    if (finish>=7) shade=vec3(1.);
    DIFFUSE_LIGHT += mix(shade,vec3(1.),ATTENUATION);
}
