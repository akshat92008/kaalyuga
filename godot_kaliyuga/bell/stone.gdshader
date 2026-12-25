shader_type spatial;
render_mode cull_back;
varying vec3 pos;
float hash(vec2 p) {
 vec3 h=fract(p.xyx*.1031);
 h+=dot(h,h.yzx+33.33);
 return fract((h.x+h.y)*h.z);
}
float rock(vec2 p) {
 vec2 f=fract(p), i=floor(p);
 f=f*f*(3.-2.*f);
 return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
void vertex(){pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec2 p=pos.xz+pos.y*vec2(.64,.88);
 float n=rock(p*2.)*.55+rock(p*9.)*.25+rock(p*50.)*.2;
 float edge=min(min(UV.x,UV.y),min(1.-UV.x,1.-UV.y));
 float wear=smoothstep(.72,.85,n+.18*(1.-smoothstep(.0,.045,edge)));
 ALBEDO=COLOR.rgb*(.58+n*.76)+vec3(.115,.09,.055)*wear;
 float beam=1.-smoothstep(.9,4.4,abs(pos.x-pos.z*.68+.62));
 float pool=1.-smoothstep(2.,8.,length(pos.xz));
 float falloff=.055+.07*pool+.13*beam;
 ALBEDO*=mix(falloff,.46,COLOR.a);
 SPECULAR=.17;
 METALLIC=COLOR.a*.62;
 ROUGHNESS=.92-COLOR.a*.43-n*.16;
}
