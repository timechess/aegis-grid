shader_type canvas_item;
render_mode unshaded, blend_add;

uniform float progress;

// One focus at the end of the particle fall. No outgoing wave.
void fragment() {
	vec2 p=(UV-.5)*vec2(1920.,1080.);
	float lock=smoothstep(.365,.47,progress);
	float energy=lock*(1.-smoothstep(.477,.64,progress));
	float d=length(p);
	float core=exp(-d*.22)+.29*exp(-d*.035);
	float ray=exp(-abs(p.y)*.7-abs(p.x)*.018);
	vec3 light=vec3(.33,.72,1.)*(core+ray*.54*lock);
	light+=vec3(.96,1.,1.)*(1.-smoothstep(1.,4.,d));
	COLOR=vec4(light,energy);
}
