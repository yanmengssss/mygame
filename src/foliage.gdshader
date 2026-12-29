shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D albedo : source_color, filter_linear_mipmap, repeat_disable;
uniform bool sunset=false;
uniform bool leaf=false;
varying vec3 w;
varying float fog;
varying float threshold;
void vertex(){
    vec3 base=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    float distance_m=length(base-CAMERA_POSITION_WORLD);
    fog=smoothstep(.0,724.,distance_m)*.82;
    threshold=mix(.41,.265,smoothstep(34.,275.,distance_m));
    if (!leaf){
        vec2 eye=normalize(CAMERA_POSITION_WORLD.xz-base.xz);
        VERTEX.xz += vec2(eye.y,-eye.x)*UV2.x;
        VERTEX.x += sin(TIME*1.048+base.x*.53+base.z*.39)*UV2.y*.082;
    } else {
        VERTEX.y+=sin(TIME*1.547+base.x*.848+base.z*.73)*fract(UV.x*2.)*.093;
    }
    w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
    vec4 tex=texture(albedo,UV);
    if(tex.a<threshold) discard;
    vec3 c=tex.rgb*COLOR.rgb;
    c*=vec3(.97,1.05,1.12);
    c+=vec3(.015,.048,.055);
    vec3 haze=vec3(.699,.822,.908);
    if(sunset){
        c=c*vec3(1.063,.801,.665)+vec3(.058,.022,.058);
        haze=vec3(.976,.669,.537);
    }
    ALBEDO=mix(c,haze,fog);
}