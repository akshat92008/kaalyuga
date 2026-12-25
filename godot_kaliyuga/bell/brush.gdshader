shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
void fragment(){
 float u=UV.x;
 float s=abs(2.*UV.y-1.);
 float grain=.065*sin(47.*u+9.*s)+.055*cos(77.*u-3.*s);
 float k=s+grain;
 vec3 c=mix(COLOR.rgb*mix(vec3(1.),vec3(1.,.25,.2),smoothstep(.19,.69,k)),vec3(.023,.002,.018),smoothstep(.67,.76,k));
 bool cold=COLOR.b>COLOR.r;
 vec3 core=cold?vec3(1.35,2.2,2.7):vec3(2.6,1.88,.69);
 if(cold)c=mix(COLOR.rgb*1.9,vec3(.01,.053,.47),smoothstep(.39,.75,k));
 float vein=1.-smoothstep(.015,.062,abs(k-.56-.12*sin(u*17.)));
 ALBEDO=mix(c*1.58,core,1.-smoothstep(.13,.34,k))+.43*vein*core;
 ALPHA=COLOR.a*(1.-smoothstep(.75,.97,k))*smoothstep(.0,.065,u);
}
