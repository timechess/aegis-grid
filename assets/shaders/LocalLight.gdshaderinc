// The background samples the arena directly. Ship shaders receive
// model coordinates, which include the spectator's fit and translation.
uniform vec3 arena_pose = vec3(0.,0.,1.);
uniform int local_count=0;
uniform vec4 local_axis[8];
uniform vec4 local_tint[8];
uniform float local_power[8];

vec3 illumination(vec2 place, bool metal) {
	vec3 lit=vec3(0.);
	for (int i=0;i<local_count;i++) {
		vec2 a=local_axis[i].xy;
		vec2 span=local_axis[i].zw-a;
		float denom=dot(span,span);
		float u=dot(place-a,span)/max(denom,.01);
		float along=clamp(u,0.,1.);
		vec2 offset=place-(a+span*along);
		float radius=max(local_tint[i].w,1.);
		float distance2=dot(offset,offset)/(radius*radius);
		float mag=local_power[i];
		if (denom>1. && !metal) {
			float ramp=smoothstep(-.024,.11,u)*(1.-smoothstep(.81,1.02,u));
			mag*=.38+.62*ramp;
		}
		float shape=1.-smoothstep(0.,1.,distance2);
		float density=shape*shape/(1.+distance2*(metal ? 8. : 16.));
		lit+=local_tint[i].rgb*mag*density;
	}
	return lit/(vec3(1.)+lit*.42);
}

vec3 metal_rim(vec3 base,vec2 at_,float coverage){
	if (local_count==0) return base;
	vec3 colour=illumination((at_-arena_pose.xy)*arena_pose.z,true);
	float value=dot(base,vec3(.259,.66,.081));
	float facet=smoothstep(.12,.76,value);
	float unlit=1.-.76*smoothstep(.057,.86,value);
	float gain=.013+.87*facet*facet;
	vec3 reflection=colour*(gain+unlit*.056);
	float emission=max(colour.r,max(colour.b,colour.g));
	vec3 cool=base*(1.-emission*vec3(.072,.039,.061));
	vec3 result=cool+reflection*(vec3(1.)-cool*.83);
	return mix(base,min(vec3(.994),result),smoothstep(.41,.92,coverage));
}
