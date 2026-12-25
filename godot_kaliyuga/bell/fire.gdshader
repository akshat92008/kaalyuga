shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform float heat=0.;
uniform float fade=1.;
uniform float blood=0.;
void fragment(){
 float u=UV.x;
 float y=UV.y;
 float dry=sin(u*56.+y*6.)*.044+sin(u*117.+y*13.)*.018+sin(u*20.-TIME*15.)*.133;
 float flow=y+dry*(1.-y)*1.65+.052*sin(18.*u+TIME*11.);
 float d=flow-pow(1.-u,.74)*.82;
 float brush=smoothstep(.0,.026,d);
 float core=smoothstep(.71,.76,y+.034*sin(26.*u));
 float split=1.-smoothstep(.0,.026,abs(d-.16-.09*sin(u*12.)));
 float lash=1.-smoothstep(.008,.023,abs(y-.95-.025*sin(u*14.)));
 vec3 c=mix(vec3(.15,.004,.008),vec3(.98,.049,.003),smoothstep(.04,.063,d));
 c=mix(c,vec3(1.,.38,.009),smoothstep(.27,.3,d));
 c=mix(c,vec3(1.,.92,.51),core);
 c=mix(c,vec3(.012,.002,.019),split*.85);
 c=mix(c,vec3(.6,.001,.033)+core*vec3(.4,.12,.04),blood);
 float streak=1.-smoothstep(.008,.032,abs(y-.56-.082*sin(14.*u+TIME*7.)));
 float wick=1.-smoothstep(.009,.026,abs(y-.36-.073*sin(21.*u-TIME*4.)));
 c+=vec3(1.,.64,.16)*(streak+.71*wick)*(1.-blood);
 ALBEDO=c*(1.68+heat*.73);
 ALPHA=fade*smoothstep(0.,.18,u)*max(lash,brush*(1.-smoothstep(.845,.88,y)))*(1.-split*.68);
}
