shader_type canvas_item;
render_mode unshaded;

uniform vec4 berth;
varying vec2 point;
varying vec2 extent;

void vertex() {
	point = VERTEX;
	extent = abs(UV);
}

float grain(vec2 v) {
	vec3 a = fract(v.xyx*vec3(.1031,.11369,.13787));
	a += dot(a,a.yzx+19.19);
	return fract((a.x+a.y)*a.z)-.5;
}

void fragment() {
	// UV is measured in canvas units from the centre of each plate.
	vec2 inset = extent-abs(UV);
	float cut = min(min(inset.x,inset.y),(inset.x+inset.y-13.)*.7071);
	float top = UV.y+extent.y;
	bool canopy = extent.x > 500. && point.y > 100. && point.y < 485.;
	bool header = extent.y < 40.;
	float lit = clamp(.48-.48*UV.x/extent.x,0.,1.);
	float spec = pow(.5+.5*cos(point.x*.012+top*.004),7.);
	float brush = grain(floor(point*vec2(.076,1.3)))+.6*grain(floor(point));
	vec3 face = mix(vec3(.024,.048,.094),vec3(.083,.152,.222),.21+.37*lit);
	face += vec3(.05,.095,.136)*exp(-top*.016)*(.47+spec);
	face += vec3(.03,.06,.11)*max(0.,.6-abs(UV.x)/extent.x);
	face += .014*brush;
	float alpha = .93;
	if (header) {
		face *= .51;
		alpha = .96;
	} else if (canopy) {
		float shade = smoothstep(122.,234.,abs(UV.x));
		alpha = shade*(.58+.33*exp(-top*.018));
		face *= .88;
	} else if (extent.y>350.) {
		alpha = mix(.965,.83,smoothstep(240.,475.,UV.y));
	}
	float reflection = clamp(.34+.36*spec-.24*UV.y/extent.y,.05,1.);
	vec3 metal = mix(vec3(.063,.12,.19),vec3(.68,.83,.95),reflection);
	float bevel = 1.-smoothstep(.55,2.2,cut);
	face = mix(face,metal,bevel);
	face *= .65+.35*smoothstep(1.6,7.,cut);
	alpha = max(alpha,bevel*(canopy?.45:1.));
	vec2 clear = abs(point-berth.xy)-berth.zw;
	float hole = max(clear.x,clear.y);
	COLOR = vec4(face,alpha*smoothstep(-.5,.5,min(cut,hole)));
}
