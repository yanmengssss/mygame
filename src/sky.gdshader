shader_type sky;
render_mode use_debanding;
uniform bool sunset=false;
uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_disable;

// The ridge line sits on the water plane. Blend over the last few degrees to wrap the panorama.
void sky() {
    vec3 dir=normalize(EYEDIR);
    float yaw=atan(dir.x,-dir.z) / PI;
    float p=fract(yaw+.47);
    float v=clamp(.922-asin(clamp(dir.y,-1.,1.))*1.872,.001,.938);
    vec3 c=textureLod(panorama,vec2(p,v),.0).rgb;
    if(p<.074 || p>.926) {
        float t=p<.074?p:p-1.;
        vec3 adjacent=textureLod(panorama,vec2(t<0.?.002:.998,v),.0).rgb;
        c=mix(c,adjacent,.5*(1.-smoothstep(.0,.074,abs(t))));
    }
    float h=max(dir.y,.0);
    vec3 sun=normalize(vec3(-.703,sunset?.156:.346,-.75));
    float d=distance(sun,dir);
    float air=1.-smoothstep(.0,.182,h);
    c=mix(c,vec3(.697,.835,.949),air*.65);
    c=mix(c,vec3(.083,.282,.556),smoothstep(.423,.60,h));
    c+=vec3(.99,.723,.358)*.096*pow(max(.0,1.-d),2.);
    if (sunset) {
        vec3 skyColor=mix(vec3(1.0,.573,.339),vec3(.231,.255,.545),smoothstep(.12,.706,h));
        float zone=smoothstep(.085,.269,h);
        float luma=dot(c,vec3(.32,.57,.11));
        vec3 cloud=mix(skyColor,vec3(1.,.702,.55),smoothstep(.499,.902,luma));
        c=mix(c*vec3(.986,.695,.742)+vec3(.045,.0,.069),cloud,.64*zone);
        c=mix(c,vec3(.995,.619,.453),air*.27);
        c+=vec3(1.,.494,.188)*.69*pow(1.-min(d,1.),4.);
        c+=vec3(.79,.602,.27)*(.019/(.025+d));
    }
    c=mix(c,vec3(1.,.99,.86),1.-smoothstep(.026,.032,d));
    COLOR = c;
}
