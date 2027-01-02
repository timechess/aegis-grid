shader_type canvas_item;
render_mode unshaded;

// Release the optics in the same direction as the ship. Let the flight
// camera take over at the centre before the two silhouettes can diverge.
uniform vec2 extent=vec2(1920.,1080.);
uniform vec2 origin;
uniform vec2 axis;
uniform float radius;
uniform float travel=0.;

void fragment() {
	vec2 p=UV*extent-origin;
	float track=dot(p,axis)/length(extent);
	float rim=smoothstep(.11,.46,length(p)/length(extent));
	float edge=.39+track*.43+.24*rim;
	float front=travel*1.32-edge;
	float alpha=1.-smoothstep(-.19,.11,front);
	// Retire the old exposure under the hull before its first displacement.
	float film=1.-smoothstep(radius,1.27*radius,length(p));
	alpha*=1.-film*smoothstep(.0,.218,travel);
	float light=exp(-front*front*181.)*smoothstep(.0,.1,travel);
	vec3 ink=COLOR.rgb*(1.-.23*smoothstep(.01,edge,travel));
	ink+=vec3(.11,.45,.92)*light*(.24+.84*ink.b);
	COLOR=vec4(ink,alpha*COLOR.a);
}
