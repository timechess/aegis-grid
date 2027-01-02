shader_type canvas_item;
render_mode unshaded, blend_add;
#include "res://src/ui/bridge/dispersion.gdshaderinc"

uniform sampler2D panel : filter_linear, repeat_disable;
varying vec3 emission;
varying float streak;

// A dense core scatters first. As the pulse travels, each small shard
// inherits the luminance of the exact panel location it leaves behind.
void vertex() {
	float id=float(INSTANCE_ID);
	vec2 key=vec2(id,mod(id*11.,79.));
	float h=grain(key+.03);
	float z=grain(key+83.);
	float g=grain(key+33.);
	float a=grain(key+2.53);
	float f=grain(key-25.3);
	bool seed=id<4100.;
	vec2 start=(vec2(h,z)-.5)*extent;
	float r=length(start);
	float theta=6.283185*h;
	vec2 dir=seed?vec2(cos(theta),sin(theta)):start/max(1.,r);
	if(seed) start=dir*(4.+z*z*63.);
	float birth=seed?.013+.227*g:release_at(start)+.066*(g-.5);
	float t=progress-birth;
	float life=seed?.47+.38*f:.19+.19*f;
	float k=clamp(t/life,0.,1.);
	float speed=(seed?750.+1740.*a:238.+1076.*a);
	vec2 across=vec2(dir.y,-dir.x);
	vec2 axis=normalize(dir+across*(.5-g)*.27);
	float displacement=speed*max(0.,t)*(.54+.85*k);
	vec2 site=start+axis*displacement+across*sin(5.*k+9.*z)*k*9.;
	float bright=smoothstep(.0,seed?.17:.11,k)*(1.-smoothstep(.42,1.,k));
	bright*=1.-smoothstep(.77,.985,progress);
	vec3 source=textureLod(panel,start/extent+.5,0.).rgb;
	float l=dot(source,vec3(.21,.65,.14));
	float power=seed?.35+1.26*pow(z,3.):.18+.34*f+1.8*l;
	power*=bright*(.76+.24*sin(34.*t+14.*g));
	if(settling) {
		// Only keep glints carried by the outgoing field. No second ignition.
		power*=seed?0.:min(.52,l*.91);
		site=mix(start,site,.17);
	}
	float radius=(seed?.84:.58)+1.24*a*a+.85*max(0.,l-.3);
	streak=(seed?1.42:.8)+a*a*(seed?11.:3.3)*(.19+.81*k);
	if(settling) streak*=.18;
	vec2 v=UV*2.-1.;
	float halo=radius*4.6;
	VERTEX=extent*.5+site+axis*v.x*(halo+streak)+across*v.y*halo;
	if(power<.002) VERTEX=vec2(-10.);
	emission=mix(vec3(.028,.23,1.),vec3(.32,.82,1.24),z*z)*power;
}

void fragment() {
	vec2 p=(UV*2.-1.)*vec2(4.6+streak,4.6);
	p.x=max(0.,abs(p.x)-streak*.61);
	float d2=dot(p,p);
	float energy=exp(-d2*1.08)+.127*exp(-d2*.151);
	COLOR=vec4(emission*energy,1.);
}
