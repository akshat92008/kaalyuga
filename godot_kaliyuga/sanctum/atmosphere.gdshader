shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform int kind=0;
void fragment(){
 vec2 p=UV*2.-1.;
 float r=length(p);
 if(kind==0){
  ALBEDO=vec3(.003,.003,.006);
  ALPHA=.85*(1.-smoothstep(.12,1.,r));
 }else if(kind==1){
  ALBEDO=vec3(.33,.46,.54);
  ALPHA=.115*(1.-smoothstep(.04,1.,r))*(.68+.24*sin(p.x*9.+p.y*4.+TIME*.72));
 }else{
  p.y=-p.y;
  p.x+=.16*sin(p.y*5.+TIME*8.)*(1.-UV.y);
  float f=abs(p.x)*1.35+pow(abs(p.y+.25),1.5)*.39+.32*p.y;
  ALBEDO=mix(vec3(1.,.14,.006),vec3(1.8,1.3,.36),1.-smoothstep(.04,.45,f));
  ALPHA=(1.-smoothstep(.34,.48,f))*smoothstep(.0,.29,UV.y);
 }
}
