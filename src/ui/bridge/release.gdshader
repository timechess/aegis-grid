shader_type canvas_item;
render_mode unshaded;

// The incoming arena is already live. A single capture of the berth peels
// outwards from the fighter, breaking up along the same notches as its collar.
uniform vec2 extent = vec2(1920.,1080.);
uniform vec2 origin = vec2(909.,280.);
uniform float travel = 0.;

void fragment() {
	vec2 p = UV * extent - origin;
	float r = length(p);
	float a = atan(p.y, p.x + .0001);
	float segment = mod(a + .23 * travel + PI / 8., PI / 4.) - PI / 8.;
	float contour = r * mix(1.,cos(segment),.73);
	float reach = length(max(extent - origin,origin));
	float radius = mix(-18.,reach + 80.,pow(travel,1.65));
	float d = contour - radius;
	float band = 1. - smoothstep(.6,2.5,abs(d));
	float lip = 1. - smoothstep(1.,14.,abs(d - 9.));
	float piece = smoothstep(.015,.044,abs(segment));
	float power = smoothstep(.0,.13,travel) * (1. - smoothstep(.50,1.,travel));
	float open = smoothstep(-2.,1.,d);
	vec3 blue = vec3(.23,.65,1.);
	vec3 glass = COLOR.rgb * mix(vec3(1.),vec3(.50,.72,.91),smoothstep(.11,.85,travel));
	glass += power * (blue * lip * .56 + vec3(.82,.97,1.) * band * piece);
	COLOR = vec4(glass,open * (1. - smoothstep(.32,.95,travel) * .76));
}
