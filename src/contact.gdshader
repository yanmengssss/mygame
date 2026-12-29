shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform bool braking = false;
uniform bool thrust = false;
void fragment() {
    vec2 u = (UV - .5)*vec2(2.,2.);
    vec2 d = abs(u)*vec2(1.82,3.22);
    float alpha = .43*(1.-smoothstep(-.28,.65,length(max(d-vec2(.86,1.9),.0))))
        +.48*(1.-smoothstep(-.22,.29,max(d.x-1.,d.y-2.13)));
    float tire=1.-smoothstep(.14,.35,length(d-vec2(.913,1.385)));
    float lamp=exp(-dot((d-vec2(.75,2.52))*2.,(d-vec2(.75,2.52))*2.));
    float back=step(0.,u.y);
    float glow=lamp*back*(braking?.42:(thrust?.64:.0));
    ALBEDO=mix(vec3(.018,.028,.043),braking?vec3(.99,.03,.02):vec3(.0,.74,1.),glow*1.55);
    ALPHA=clamp(alpha+tire*.4+glow,.0,.99);
}