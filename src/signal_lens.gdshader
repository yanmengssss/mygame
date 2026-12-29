shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform vec2 phase = vec2(-1.);
varying vec3 optical_axis;

// 从灯面的朝向计算遮光罩的光轴，避免把侧路信号错看成本车道信号。
void vertex() {
    vec3 axis = vec3(COLOR.g, 0., 1. - COLOR.g) * (2. * COLOR.b - 1.);
    optical_axis = mat3(MODELVIEW_MATRIX) * axis;
}

// 顶点红通道区分灯位，绿通道区分道路方向，发光面在落日和建筑阴影内保持原色。
void fragment() {
    float lamp = round(COLOR.r * 2.);
    float lit = 1. - step(.5, abs(lamp - mix(phase.y, phase.x, COLOR.g)));
    lit *= smoothstep(.42, .81, dot(VIEW, optical_axis));
    vec3 tint = lamp < .5 ? vec3(1., .084, .065) :
        (lamp < 1.5 ? vec3(1., .727, .055) : vec3(.016, 1., .493));
    float r = length(UV);
    float aa = clamp(fwidth(r) * .68, .016, .32);
    float bulb = 1. - smoothstep(.85 - aa, .85 + aa, r);
    float edge = 1. - smoothstep(.96 - aa, .96 + aa, r);
    vec3 housing = mix(vec3(.056, .104, .146), vec3(.17, .218, .26), edge);
    vec3 off = vec3(.043, .079, .095) + .11 * tint;
    vec3 glow = tint + vec3(.26) * max(0., .92 - r);
    ALBEDO = mix(housing, mix(off, glow, lit), bulb);
}
