shader_type canvas_item;
render_mode unshaded;
uniform sampler2D back:hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float t;
void fragment(){
 vec2 d=SCREEN_UV-.5;
 vec2 h=d*vec2(1.7777778,1.);
 float a=smoothstep(2.1,3.38,t);
 float aperture=1.-smoothstep(.15+.86*a,.24+.97*a,length(h));
 float fog=1.-smoothstep(2.31,3.54,t)+.16*exp(-pow(abs(t-3.68)*11.,2.));
 vec2 uv=.5+d*(1.-fog*.05+dot(h,h)*fog*.028);
 vec3 c=textureLod(back,uv,fog*5.2).rgb;
 c+=vec3(.05,.14,.17)*fog*.6;
 float v=1.-.048*fog*sin(FRAGCOORD.y*3.14159);
 COLOR=vec4(c*v*aperture*smoothstep(1.99,2.7,t),1.);
}