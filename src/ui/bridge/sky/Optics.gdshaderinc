// The editor previews the first field in each series. The game defines
// a single PLATE at startup so the driver only compiles the chosen view.
#ifndef PLATE
#define PLATE 0
#endif

uniform float time_s;
uniform vec2 centre;
uniform float focus;
uniform float zoom;
uniform vec4 world_phase;
uniform vec2 sky_id;
const float PLANET=1048.;
const vec2 ANCHOR=vec2(1530.,1570.);

// Fix the registration of unresolved stars. Even a very small repeated
// change of subpixel position makes a whole field of point sources flicker.
vec2 field_offset() {
	return vec2(sin(.54+.37*sky_id.y),cos(.70-.23*sky_id.y));
}

// Use the same composition at the first story, with separate speeds for
// changes in clouds, stellar light and atmospheric phenomena.
float local_time(float t,float rate) {
	return 20.+(t-20.)*rate;
}

vec2 light_bearing() {
	return vec2(sin(world_phase.z),-cos(world_phase.z));
}

float hash(vec2 p){
 vec3 q=fract(p.xyx*vec3(.1031,.0987,.0973));
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
float n(vec2 p){
 vec2 i=floor(p), f=fract(p);
 f=f*f*(3.-2.*f);
 return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
uniform int octaves = 7;
float fb(vec2 p){
 mat2 m=mat2(vec2(1.73,1.16),vec2(-1.16,1.73));
 float f=0.,g=.505;
 for(int i=0;i<octaves;i++){ f+=g*n(p); p=m*p+11.31; g*=.515; }
 return f;
}
float sq(float a){return a*a;}
float glow(float a,float b){return 1./(1.+sq(a/b));}

// A sparse bright population. The unresolvable cores roll off into their
// own color and only the brightest exhibit fine diffraction.
vec3 spark(vec2 p, vec3 tint, float power, float blur) {
	float rr=dot(p,p);
	float width=.74*power+blur;
	float soft=1./(1.+rr/(18.*power));
	float response=1./(1.+blur);
	float rays=(glow(p.x,.36)+glow(p.y,.36))*exp(-sqrt(rr)/(12.*power));
	vec3 glow_lens=tint*(.48*soft+.046*power*glow(sqrt(rr),15.*power));
	glow_lens+=max(.0,power-.94)*rays*tint*.68*response;
	return glow_lens*power+mix(tint,vec3(1.),.78)*4.9*exp(-rr/(width*width))*response;
}
// Pixel footprint is measured on the drawing surface, not on a 1080p
// design grid. For finer displays narrow the core, recover some flux
// and retain a faint broad halo. Keep small windows from aliasing.
float core_scale(float pixel) {
	return clamp(.83*pow(pixel,.72),.34,1.);
}

// Use the star's cell, never the screen pixel, for the whole light curve.
// The slower oscillator bends the timing and varies each crest a little.
float glint(float t, vec2 seed) {
	float drift=sin(t*(.41+.32*seed.y)+seed.x*31.);
	float wave=.5+.5*sin(t*(1.25+1.10*seed.x)+seed.y*37.+.75*drift);
	return wave*wave*(.81+.19*drift);
}

// A jittered star in a cell with a continuous point-spread function.
// Dim suns vastly outnumber bright ones. Dust attenuates the far layers.
vec3 grains(vec2 p, float spacing, float blur, float phase, float pixel) {
	vec2 ij=floor(p/spacing);
	vec2 xy=fract(p/spacing);
	vec3 r=fract(vec3(ij.xyx)*vec3(.1031,.1030,.0973));
	r+=dot(r,r.yxz+33.33);
	r=fract((r.xxy+r.yzz)*r.zyx);
	vec2 v=(xy-.215-.57*r.xy)*spacing;
	float luminosity=r.z*r.z;
	float size=(.42+.0081*spacing)*(.81+.70*luminosity);
	float ratio=core_scale(pixel);
	float width=max(.44*pixel,size*ratio)+blur;
	float gain=min(2.55,pow((size+blur)/width,1.54));
	float rr=dot(v,v);
	float lens=exp(-rr/sq(width))*gain+.044*exp(-.135*rr/sq(size+blur));
	lens/=1.+1.6*blur;
	lens*=1.-smoothstep(spacing*.155,spacing*.24,length(v));
	float k=r.x+.4*r.y;
	vec3 temp=mix(vec3(.46,.69,1.),vec3(.97,.96,1.),smoothstep(.17,.91,k));
	temp=mix(temp,vec3(1.,.60,.33),smoothstep(.88,1.36,k));
	// The unresolved background is quiet. Resolved, medium stars carry the
	// variation, with fewer, smaller glints in the dense bands of dust.
	float energy=luminosity*luminosity;
	if(spacing>6.) {
		float rank=fract(r.x+2.37*r.z);
		float share=spacing>20. ? .81 : (spacing>12. ? .36 : (spacing>8. ? .18 : .10));
		float chosen=(1.-smoothstep(.7*share,share,rank))*smoothstep(.31,.53,r.z);
		float crest=glint(phase*(spacing>20. ? 1. : 1.63),r.xy);
		float flux=.28+2.42*crest;
		float radius=min(3.7,.18*spacing);
		float wings=exp(-rr/sq(radius))*(1.-smoothstep(.15,.28,length(v)/spacing));
		float halo=chosen*crest*luminosity*wings*.092;
		return temp*(lens*energy*mix(1.,flux,chosen)+halo);
	}
	return temp*lens*energy;
}

float halo2(vec2 at, vec2 extent) {
	vec2 d=at/extent;
	return exp(-dot(d,d));
}

vec2 at_angle(vec2 p, vec2 axis) {
	return vec2(dot(p,axis),dot(p,vec2(-axis.y,axis.x)));
}
