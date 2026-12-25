shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform float heat=0.;
void fragment(){
 float t=UV.x;
 float y=UV.y;
 float bristle=sin(t*32.+TIME*14.)*.085+sin(t*69.-TIME*24.)*.06+sin(t*16.)*.16;
 float cut=pow(1.-t,.68)*(.66+bristle);
 float d=y-cut;
 vec3 ember=mix(vec3(.8,.028,.006),vec3(1.,.43,.028),smoothstep(.13,.15,d));
 ember=mix(ember,vec3(1.,.93,.55),smoothstep(.86,.9,y+bristle*.24));
 ALBEDO=ember*(1.+heat*.44);
 ALPHA=smoothstep(.0,.15,t)*smoothstep(.0,.03,d)*(1.-smoothstep(.99,1.,y));
}
