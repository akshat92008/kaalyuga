shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform vec3 pigment:source_color;
uniform float rise=0.;
void fragment(){
 vec2 d=UV*2.-1.;
 float a=atan(d.y,d.x);
 float r=length(d);
 float vein=.06*sin(a*7.+TIME*3.)+.08*cos(a*13.-TIME*1.5)+.07*sin(a*21.);
 float mask=1.-smoothstep(.72,.86,r+vein);
 ALBEDO=pigment*(.45+rise*.85+smoothstep(.61,.66,r+vein)*.61);
 ALPHA=mask*.93;
}
