shader_type spatial;
render_mode cull_disabled, fog_disabled, ambient_light_disabled, specular_disabled;
uniform bool realtime=false;
uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D city_shadows : filter_linear_mipmap, repeat_disable;
uniform int style=0;
uniform bool sunset=false;
varying vec3 w;
varying vec3 normal_world;
varying float mist;
varying float shade;
void vertex() {
    w = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    normal_world=MODEL_NORMAL_MATRIX*NORMAL;
    float d=distance(w,CAMERA_POSITION_WORLD);
    mist = smoothstep(5.,745.,d)*.588 + smoothstep(550.,1430.,d)*.271;
    shade=0.;
    if (style!=0 && style!=1 && abs(w.x)<382. && abs(w.z)<382.) {
        shade=textureLod(city_shadows,(w.xz+384.)/768.,.75).r;
    }
}
void fragment() {
    vec3 c=COLOR.rgb;
    if(style==0 || style==1) {
        vec3 wall=texture(albedo,UV).rgb;
        c*=wall;
        // Upper windows cool in shade, some apartments come alive at dusk.
        if (sunset && wall.b>wall.r*1.045 && wall.g>wall.r*1.03 && wall.r<.52) {
            vec2 key=floor(vec2((w.x+w.z)*.34,w.y*.286));
            if (fract(sin(dot(key,vec2(37.7,18.49)))*167.93)>.663)
                c=mix(c,vec3(1.,.745,.345),.53);
        }
        if (style==1 && UV.y<.49 && wall.b>wall.r) {
            vec3 eye=normalize(w-CAMERA_POSITION_WORLD);
            c+=vec3(.044,.083,.122)*pow(1.-min(abs(eye.x),abs(eye.z)),2.);
        }
    } else if(style==2) {
        c*=texture(albedo,UV).rgb*1.49;
    } else if(style==3) {
        c*=texture(albedo,w.xz*.304).rgb*1.43;
    } else if(style==4 || style==6) {
        vec3 n=normalize(cross(dFdx(w),dFdy(w)));
        if(style==6) n=normalize(mix(n,normal_world,.57));
        vec3 axis=abs(n);
        vec2 st=axis.y>.71?w.xz:(axis.z>axis.x?vec2(w.x,-w.y):vec2(w.z,-w.y));
        vec3 stone=texture(albedo,st*(style==6?.045:.131)).rgb;
        vec3 l=vec3(.264,.627,.109);
        float tone=dot(l,stone);
        float light=.676+.434*max(dot(n,normalize(vec3(-.73,.75,-.35))),.0);
        c*=mix(stone,vec3(tone),.57)*1.71*light;
        if(style==6) {
            float frost=texture(albedo,w.xz*.012).g;
            c*=.87+smoothstep(.21,.61,frost)*.33;
            float snow=smoothstep(.16,.51,n.y*.43+stone.g*.53+frost*.61-.441)*smoothstep(142.,217.,w.y+stone.g*38.);
            c*=vec3(.812,.904,1.044);
            c=mix(c,vec3(.904,.954,1.)*light,snow);
        }
    } else if(style==5) {
        c*=texture(albedo,UV).rgb*1.68;
    } else {
        vec3 n=normalize(cross(dFdx(w),dFdy(w)));
        vec2 uv = abs(n.y)>.6 ? w.xz : vec2(w.x+w.z,-w.y);
        c*=texture(albedo,uv*.238).rgb*1.89;
    }
    if (style==3 && abs(w.x)<382. && abs(w.z)<382.) {
        c *= mix(vec3(1.),vec3(.57,.705,.83),texture(city_shadows,(w.xz+384.)/768.).r*(realtime?.31:1.));
    } else {
        c*=mix(vec3(1.),vec3(.69,.77,.843),shade*.59);
    }
    vec3 fog=vec3(.558,.701,.798);
    if(sunset) {
        c = c*vec3(1.06,.754,.661)+vec3(.018,.02,.059);
        fog=vec3(.973,.639,.517);
    }
    ALBEDO=mix(c,fog,mist);
}


void light() {
    vec3 cast_tint = vec3(.55,.662,.778);

    DIFFUSE_LIGHT += mix(cast_tint,vec3(1.),ATTENUATION);
}
