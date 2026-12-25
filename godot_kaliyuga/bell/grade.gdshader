shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_tex:hint_screen_texture,filter_linear,repeat_disable;
uniform float drama=0.;
void fragment(){
 vec3 src=texture(screen_tex,SCREEN_UV).rgb;
 vec2 uv=SCREEN_UV-.5;
 float l=dot(src,vec3(.27,.63,.10));
 float fog=smoothstep(.027,.32,l)*(1.-smoothstep(.33,.83,l));
 float vignette=smoothstep(.08,.45,dot(uv,uv));
 vec3 red=src*vec3(1.,.56,.56)+vec3(.144,-.031,-.02)*fog;
 red*=.68+.32*smoothstep(.11,.62,l);
 red+=vec3(.24,.001,.003)*fog*smoothstep(-.14,.52,uv.x-uv.y);
 vec3 grade=mix(src,red,drama*.83*(1.-.78*smoothstep(.24,.72,l)));
 COLOR=vec4(grade*(1.-vignette*(.22+.54*drama)),1.);
}
