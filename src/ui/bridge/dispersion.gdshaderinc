// Each point of the glass breaks away once. The same departure time is
// used for the optically registered image and for the luminous fragments.
uniform vec2 extent=vec2(1920.,1080.);
uniform float progress=0.;
uniform bool settling=false;

float grain(vec2 p) {
	vec3 q=fract(p.xyx*vec3(.1031,.103,.0973));
	q+=dot(q,q.yxz+33.33);
	return fract((q.x+q.y)*q.z);
}
float drift(vec2 p) {
	vec2 a=floor(p),b=fract(p);
	b=b*b*(3.-2.*b);
	return mix(mix(grain(a),grain(a+vec2(1.,0.)),b.x),
		mix(grain(a+vec2(0.,1.)),grain(a+vec2(1.)),b.x),b.y)-.5;
}
float release_at(vec2 p) {
	float r=length(p)/(.5*length(extent));
	vec2 d=p/max(55.,length(p));
	float ripple=drift(p*.006+d*4.)*.153+drift(p*.028+d*14.)*.081;
	return .046+.662*r+ripple*smoothstep(.0,.38,r);
}
