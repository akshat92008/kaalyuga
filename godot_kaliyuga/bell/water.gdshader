shader_type spatial;
render_mode cull_disabled;
varying vec3 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 float t=TIME*.65;
 float n=sin(12.*p.z+t+sin(4.*p.x+t))+sin(p.z*7.-t*1.3+cos(p.x*1.7+t));
 float glint=smoothstep(1.67,2.,n)*(.1+.9*pow(abs(cos(p.x*1.14)),9.));
 ALBEDO=vec3(.008,.04,.065)+vec3(.06,.29,.32)*glint;
 NORMAL=normalize(NORMAL+vec3(n*.14,.0,cos(n+t)*.19));
 ROUGHNESS=.33;
}
