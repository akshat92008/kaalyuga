shader_type spatial;
render_mode unshaded;
uniform sampler2D paint : source_color,filter_linear_mipmap;
uniform vec3 edge : source_color;
uniform float shade=0.;
uniform float lift=1.;
uniform float flash=0.;
uniform float warn=0.;
void fragment(){
 vec3 tex=texture(paint,UV).rgb;
 float lum=dot(tex,vec3(.25,.64,.11));
 tex=max(vec3(.015),mix(vec3(lum),tex,1.24));
 vec3 n=normalize(NORMAL);
 float facing=dot(n,normalize(vec3(-.56,.74,.41)));
 vec3 tone=mix(vec3(.47,.53,.74),vec3(1.26,1.16,1.04),smoothstep(-.12,-.055,facing));
 float rim=smoothstep(.59,.8,1.-max(dot(n,VIEW),0.))*smoothstep(-.4,.3,n.y);
 vec3 c=pow(tex,vec3(.78))*tone*lift+edge*(rim*.92+.035);
 c+=warn*vec3(1.,.12,.025)*(.32+rim);
 c=mix(c,vec3(.36,.005,.018)*(.48+lum*2.)+rim*vec3(1.,.05,.04),shade);
 ALBEDO=mix(c,vec3(1.,.96,.78),flash);
}
