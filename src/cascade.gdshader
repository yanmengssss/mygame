shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D cascade : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform bool sunset = false;
uniform bool foam = false;
void fragment() {
    float flow = TIME*.86;
    vec2 p = UV;
    vec2 st=vec2(p.x*.72,p.y*.079-flow*.032);
    float wave=texture(grain,st).r;
    float rush=texture(grain,st*vec2(.371,.47)-vec2(.007,flow*.017)).r;
    vec4 color;
    if(foam) {
        float d=length((p-.5)*2.);
        float alpha=(1.-smoothstep(.45,1.,d+.122*wave));
        float ring=sin(27.*d+wave*1.8-flow*6.32);
        color=vec4(mix(vec3(.195,.651,.641),vec3(.897,.981,.998),
            smoothstep(.011,1.04,ring*.25+wave*.71+rush*.58)),alpha*.87);
    } else {
        p.x += .0063*(wave-.52)+.0033*sin(p.y*17.-flow*6.1);
        p.y += .009*sin(flow*3.6+p.x*59.)+.007*wave;
        color=texture(cascade,p);
        vec3 bed=texture(cascade,vec2(p.x, .063+fract(p.y*.74-flow*.37)*.576)).rgb;
        float f=smoothstep(.0,.1,p.y)*(1.-smoothstep(.665,.88,p.y));
        color.rgb=mix(color.rgb,bed,f*.365);
        color.rgb+=(wave+rush-1.)*.227;
        color.a*=.818+.183*wave;
    }
    if(sunset) color.rgb=color.rgb*vec3(.987,.806,.779)+vec3(.035,.044,.079);
    ALBEDO=color.rgb;
    ALPHA=color.a;
}