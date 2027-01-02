shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec2 source;
uniform vec2 center;
uniform float travel;
uniform float side;

// One read head hands the selected command to the centre of the scope.
void fragment() {
	vec2 p=UV*vec2(1920.,1080.);
	float u=smoothstep(.0,.54,travel);
	vec2 axis=center-source;
	float gain=smoothstep(.0,.08,travel)*(1.-smoothstep(.51,.93,travel));
	// A return key can originate at the centre. There is then no line
	// to trace and no direction with which to constrain the read head.
	float len=length(axis);
	float trace=0.;
	if (len>8.) {
		vec2 v=axis/len;
		vec2 at=p-source;
		float along=dot(at,v);
		float across=abs(dot(at,vec2(v.y,-v.x)));
		float track=step(.0,along)*step(along,u*len)*exp(-across*.84);
		float cursor=exp(-abs(along-u*len)*.041-across*.18);
		trace=(track*.34+cursor*.66)*smoothstep(8.,85.,len);
	}
	vec2 q=p-center;
	float scan=abs(q.y+side*645.*(travel-.57));
	float aperture=1.-smoothstep(218.,320.,length(q));
	float ink=trace+exp(-scan*.86)*aperture*.62;
	COLOR=vec4(vec3(.37,.82,.88)*ink,gain);
}
