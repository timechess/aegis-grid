shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform float clock;
uniform float coating=1.;
uniform float optics=8.4;
uniform float orientation=.75;
uniform vec2 gaze;
uniform int part=-1;
uniform vec2 focus;
uniform float magnification;

float gaussian(float x) { return exp(-x*x); }
float energy(vec4 p) { return dot(p.rgb,vec3(.36,.46,.18))+.37*p.a; }
vec2 turn(vec2 p, float angle) {
	float a=sin(angle), b=cos(angle);
	return vec2(p.x*b-p.y*a,p.y*b+p.x*a);
}
float band(float x,float w) { return 1.-smoothstep(w*.44,w*1.2,abs(x)); }

varying vec4 tint;
void vertex() { tint=COLOR; }

void fragment() {
	// The captured metal is only exposed once. Resolve a small rotated
	// footprint at display scale so diagonal foil and virtual edges remain
	// stable under subpixel camera drift at both 720p and 1080p.
	vec2 u=dFdx(UV)*.32;
	vec2 v=dFdy(UV)*.32;
	vec2 aa=u+v*.42;
	vec2 ab=v-u*.42;
	vec4 src=(texture(TEXTURE,UV+aa)+texture(TEXTURE,UV-aa)+texture(TEXTURE,UV+ab)+texture(TEXTURE,UV-ab))*.25;
	vec2 p=(UV-.5)*104.;
	vec2 xy=turn(p,orientation);
	float radius=length(p-vec2(0.,6.));
	// The energized front meets the nose first, then traces the spars
	// and the two tail nozzles. It never scans outside the actual hull.
	float pass=p.y+.006*p.x*p.x+2.*sin(.09*p.x)-mix(-58.,55.,coating);
	float plasma=gaussian(pass*.19);
	float seam=gaussian(pass*3.);
	float k=1.-smoothstep(-1.4,1.1,pass);
	vec2 dx=vec2(max(.64,17./optics),0.)*TEXTURE_PIXEL_SIZE;
	vec2 dy=dx.yx;
	vec4 l=texture(TEXTURE,UV-dx);
	vec4 r=texture(TEXTURE,UV+dx);
	vec4 t=texture(TEXTURE,UV-dy);
	vec4 b=texture(TEXTURE,UV+dy);
	float value=energy(src);
	float stroke=length(vec2(energy(l)-energy(r),energy(b)-energy(t)))*.59;
	stroke+=abs((energy(l)+energy(r)+energy(t)+energy(b))*.25-value)*.98;
	float edge=smoothstep(.06,.58,stroke);
	float contour=min(1.,length(vec2(l.a-r.a,b.a-t.a))*.82);
	float solid=smoothstep(.36,.96,src.a);
	vec3 pigment=src.rgb/max(src.a,.01);
	float metal=smoothstep(.23,1.01,dot(pigment,vec3(.53,.34,.13)));
	float lum=smoothstep(.38,.98,pigment.g)*smoothstep(.06,.49,pigment.b-pigment.r);
	float copper=smoothstep(.0,.34,pigment.r-pigment.b);
	float pulse=.5+.5*sin(clock*1.17+radius*.25);
	float veil=sin((xy.y+gaze.y)*optics*1.65+.89*clock)*smoothstep(.21,.76,1./max(1.,fwidth(xy.y)*optics));
	float cadence=.65+.35*cos(dot(p,vec2(.103,.15))+.3*clock);
	float lane=xy.y+xy.x*.42-2.*gaze.y;
	float beam=gaussian((lane-66.*sin(.37*clock))*.081);
	float scan=mod(lane-clock*12.+57.,134.)-67.;
	float sweep=gaussian(scan*.36);
	float marker=gaussian(scan*optics*.62);
	vec3 aqua=vec3(.13,.79,1.);
	vec3 silver=vec3(.71,.95,1.);
	vec3 azure=vec3(.018,.22,.55);
	float highlight=part<0 ? .0 : exp(-length(p-focus)*.094);
	float dim=mix(1.,.4+.6*smoothstep(.0,.76,highlight),magnification);
	// Keep dark negative space inside each cantilever. The glancing
	// reflections retain just enough of the original gold foil.
	vec3 glass=mix(vec3(.018,.079,.161),vec3(.047,.446,.73),metal);
	glass+=vec3(.081,.27,.29)*(beam+.38*cadence+.57*sweep)*(.48+.49*metal);
	glass+=aqua*(.19+.32*pulse)*lum;
	glass+=silver*(.32*lum+.33*pow(metal,4.));
	glass+=vec3(.30,.23,.136)*copper;
	glass*=.946+.054*veil;
	glass=mix(glass,silver,edge*(.38+.25*cadence+.22*beam));
	glass+=aqua*(.095*marker+.046*sweep);
	glass+=vec3(.17,.42,.56)*highlight;
	float a=src.a*(.7+.19*metal+.09*edge);
	vec3 ink=glass*a+silver*(min(1.,contour)*.64);
	ink+=azure*(max(.0,src.a-solid)*.31+solid*.026);
	// Glass caustic at the reactor and one rotating pair of vanes.
	vec2 core=p-vec2(.0,6.);
	float theta=atan(core.y,core.x+.00001);
	float blaze=gaussian(radius*.254);
	float vane=band(radius-5.35,.18)*smoothstep(.1,.86,cos(theta*3.-clock*1.71));
	float heart=blaze*(1.07+.18*sin(clock*2.6))+.25*vane;
	ink+=silver*(heart*.76+.20*gaussian(radius*.089));
	ink+=vec3(.23,.68,.93)*gaussian(abs(core.y*.88+core.x*.52)*1.7)*gaussian(radius*.082)*.68;
	ink*=dim;
	a*=mix(1.,.56+.44*smoothstep(.0,.6,highlight),magnification);
	vec4 composite=mix(src,vec4(ink,a),k);
	composite.rgb+=src.a*(aqua*(.15*plasma+.37*gaussian(pass*.7))+silver*seam*.91);
	// The flight lamps extend beyond the nozzles. Taper their outer falloff.
	float margin=1.-smoothstep(45.,52.,max(abs(p.x),abs(p.y)));
	COLOR=composite*vec4(tint.rgb,1.)*tint.a*margin;
}
