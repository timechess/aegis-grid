shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform float age;
uniform float span;
uniform float force;
uniform float half_width;
uniform float shot;
uniform float mild = 1.0;

float hash(float i) {
	return fract(sin(i*73.17+shot*27.0)*4375.83);
}
float noise(float u) {
	float t=fract(u);
	return mix(hash(floor(u)),hash(floor(u)+1.),t*t*(3.-2.*t));
}

void fragment() {
	float x=UV.x*span;
	float y=(UV.y-.5)*200.;
	float d=abs(y);
	float t=age-.085*UV.x;
	float rise=smoothstep(0.,.016,t);
	float fade=1.-smoothstep(.046,.172,t);
	float f=rise*fade;
	float front=exp(-abs(t-.023)*65.);
	float u=x-3650.*age;
	float phase=u*.009+step(0.,y)*4.78+shot*1.03;
	float wind=noise(phase);
	float fine=noise(phase*2.33+.6);
	float split=noise(phase*.77+88.36);

	// Only the original 12-unit filament is opaque. The two refracted
	// edges are the capsule's actual width, sampled at launch.
	float r=max(.045,min(6.,half_width)*f);
	float hot=1.-smoothstep(max(0.,r-.88),r+.54,d);
	float white=1.-smoothstep(.27,1.,d/r);
	float growth=smoothstep(6.,10.5,half_width);
	float shell=max(half_width-6.,.01);
	float lane=clamp((d-6.)/shell,0.,1.);
	float border=half_width-d;
	float aa=clamp(fwidth(d)*.55,.48,1.55);
	float inside=smoothstep(-aa,aa,border);
	float rail=inside*(1.-smoothstep(1.43-aa,1.43+aa,border));
	float prism=exp(-abs(lane-(.23+.51*wind+.15*fine))*12.);
	float vein=exp(-abs(lane-(.57+.36*split))*18.);
	float flow=(.12+.17*split)*prism+.13*vein*smoothstep(.26,.67,wind);
	float band=inside*(.082+.11*wind+.1*(1.-lane)+flow);
	float glint=(.19+.12*fine)*exp(-abs(d-r)*.65);
	float wash=exp(-d/(16.+11.*force+15.*front))*(1.-smoothstep(69.,98.,d));
	float fringe=(.04+.08*wind)*wash;
	float base=fringe+glint+growth*band;
	vec3 tint=mix(vec3(.075,.16,.64),vec3(.17,.51,.98),wind);
	vec3 film=mix(tint,vec3(.46,.86,1.),min(1.,1.5*flow*growth+glint));
	float edge=rail*growth;
	film=mix(film,vec3(.21+.19*split,.68+.15*fine,1.),edge);
	float glass=min(.54,base)*mild;
	glass=mix(glass,.78+.18*mild,edge);
	float gate=smoothstep(1.,32.,x);
	vec3 ice=mix(vec3(.63,.83,1.),vec3(.987,.998,1.),white);
	float vapor=smoothstep(.061,.109,t)*(1.-smoothstep(.11,.21,t))*exp(-d*.272)*fine;
	float tip=exp(-abs(t-.006)*234.)*exp(-d*.086);
	float alpha=min(1.,f*1.43)*mix(glass*gate,1.,hot);
	vec3 colour=mix(film,ice,hot*smoothstep(.03,.51,f));
	colour=mix(colour,vec3(.66,.9,1.),min(1.,vapor+tip));
	COLOR=vec4(colour,max(alpha,max(vapor,tip*rise)*mild));
}
