shader_type canvas_item;
render_mode unshaded;

uniform sampler2D window_view : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 field_size=vec2(1920.,1080.);
uniform float link;
uniform float cover_amount;
uniform float scan_y=1126.;
uniform bool sweeping=false;
uniform float solar_angle=-2.462;
uniform vec4 rim;
uniform float bank;
uniform float contact;
uniform vec4 spectrum : source_color;
uniform float time;
uniform vec2 gaze;
uniform vec3 world;
uniform float azimuth;
uniform float pitch;
uniform float transfer;
uniform float detail;
// A near-horizon map places the inventory on the night side.
uniform float eclipse=0.;
uniform float optical_depth=0.;
uniform vec2 focus_track;
uniform vec3 track_origins;
uniform vec3 track_bends;
uniform vec3 track_spans;
uniform float intensity;
uniform bool economy;

float hash(vec2 p) {
	vec3 a=fract(p.xyx*vec3(.1031,.11369,.13787));
	a+=dot(a,a.yzx+19.19);
	return fract((a.x+a.y)*a.z);
}
float hair(float d,float w) { return 1.-smoothstep(max(.0,w-.61),w+.75,abs(d)); }
vec2 turn(vec2 p,float a) {
	vec2 d=vec2(cos(a),sin(a));
	return mat2(d,vec2(-d.y,d.x))*p;
}

// Sample a continuous 3-D volume on the sphere. The contours cross the
// poles and the back meridian without a seam, mirroring or a tiled map.
float height3(vec3 p) {
	vec3 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	vec2 v=i.xy+i.z*vec2(31.,127.);
	vec2 s=vec2(31.,127.);
	float a=mix(mix(hash(v),hash(v+vec2(1.,0.)),f.x),mix(hash(v+vec2(0.,1.)),hash(v+1.),f.x),f.y);
	v+=s;
	float b=mix(mix(hash(v),hash(v+vec2(1.,0.)),f.x),mix(hash(v+vec2(0.,1.)),hash(v+1.),f.x),f.y);
	return mix(a,b,f.z);
}
float iso(float value,float width) {
	float rates=max(.0001,length(vec2(dFdx(value),dFdy(value))));
	float band=abs(fract(value+.5)-.5)/rates;
	return hair(band,width)*(1.-smoothstep(.24,.59,rates));
}

vec3 chart(vec2 q,vec3 base) {
	float radius=world.z;
	float r=length(q);
	float limb=r-radius;
	vec3 blue=max(vec3(.09),spectrum.rgb*1.42-.53);
	vec3 ice=mix(spectrum.rgb,vec3(1.),.14);
	vec3 paper=mix(spectrum.rgb,vec3(1.),.66);
	vec2 radial=q/max(r,1.);
	vec2 source=vec2(cos(solar_angle),sin(solar_angle));
	float dawn=clamp(dot(radial,source),0.,1.);
	float edge=exp(-abs(limb)*.048);
	vec3 c=base+blue*(.057+.21*dawn)*edge;
	vec2 flare=q-source*radius;
	float scale=clamp(radius/420.,.3,1.);
	if(limb<2.) {
		vec2 xy=q/radius;
		float z=sqrt(max(0.,1.-dot(xy,xy)));
		vec3 n=vec3(turn(xy,.334+pitch),z);
		n.yz=turn(n.yz,.29+pitch);
		n.xz=turn(n.xz,-time*.024-azimuth);
		vec3 s=n*2.32+vec3(2.81,9.13,8.7);
		float h=height3(s);
		s=s.yzx*2.11+vec3(.35,h*.96,.52);
		h+=.39*height3(s);
		h+=.117*height3(s.zxy*2.34+3.);
		float coast=h+.042*height3(s*5.6);
		float land=smoothstep(.676,.714,coast);
		vec3 flow=n.yzx*4.+vec3(15.,time*.004,9.);
		float vapor=height3(flow);
		flow=flow*2.46+.72*height3(flow.zxy+31.);
		vapor+=.53*height3(flow);
		flow=flow.zxy*2.7+vapor*2.21;
		vapor+=.29*height3(flow);
		float detail_noise=height3(flow.zxy*3.6);
		vapor+=.18*detail_noise;
		if(!economy) vapor+=.085*height3(flow.yzx*7.9+detail_noise);
		float cloud=smoothstep(.94,1.5,vapor);
		float lit=dot(vec3(xy,z),vec3(source,-.71))-eclipse*1.079;
		float day=smoothstep(-.35,.89,lit);
		float night=1.-smoothstep(-.58,.23,lit);
		float limb_blue=pow(1.-z,2.85);
		float longitude=atan(n.x,n.z+.0001);
		float latitude=asin(clamp(n.y,-1.,1.));
		float grid=iso(latitude*8./PI,.37)*.14+iso(longitude*8./PI,.37)*.092;
		float equator=hair(latitude*radius,.77);
		float map=iso(h*6.,.41)+iso(h*25.,.3)*.3;
		float glint=pow(dawn,9.);
		// The projection resolves the sunlit limb into relief. Its shaded
		// hemisphere retains a narrow surveyed band on a moving meridian.
		float beam=pow(.5+.5*cos(longitude+.87+.089*time),20.);
		float scan=beam*night*smoothstep(.28,.73,z);
		float relief=map*(.039+.22*scan);
		vec3 ocean=mix(vec3(.008,.052,.118),vec3(.092,.36,.61),day);
		vec3 rock=mix(vec3(.02,.075,.109),vec3(.14,.31,.43),day);
		vec3 surface=mix(ocean,rock,land)*(.61+.56*h);
		surface+=vec3(.018,.08,.157)*(glint+.4)*day;
		vec3 cirrus=mix(vec3(.04,.095,.165),vec3(.52,.74,.85),day);
		vec3 body=mix(surface,cirrus,cloud*.83);
		body*=mix(vec3(1.),.24+1.02*spectrum.rgb,.56);
		body=body*(.55+.53*day)+base*.18;
		// Local light clusters rotate in the same 3-D coordinate system as
		// the terrain. Low-frequency coastlines, high-frequency city lights.
		float towns=smoothstep(.55,.85,height3(s*7.3));
		float lights=smoothstep(.59,.95,height3(n*216.));
		float port=land*towns*night*(1.-cloud)*(.066+lights*1.27);
		body+=vec3(1.,.72,.365)*port;
		float grazing=(.17+.83*smoothstep(.08,.51,z));
		body+=ice*(grid*(.4+.42*night)+.26*equator+relief)*grazing;
		body+=blue*(.10+.49*dawn)*limb_blue*(1.-eclipse*.86);
		body*=1.-eclipse*.42*smoothstep(14.,108.,-limb);
		body+=ice*(.075+.51*dawn)*edge;
		body+=paper*hair(limb,1.14)*(.39+.41*dawn);
		body*=.983+.017*sin(q.y*2.13);
		c=mix(c,body,1.-smoothstep(-.87,1.14,limb));
	}
	c+=ice*hair(limb,.68)*(.19+.28*dawn);
	// Only one illumination source, at the plotted horizon.
	flare/=scale;
	float distance_to_sun=length(flare);
	float sun=exp(-distance_to_sun*.015);
	float corona=exp(-distance_to_sun*.071);
	float spike=exp(-abs(flare.y)*.38-abs(flare.x)*.009);
	c+=ice*sun*.43+paper*corona*1.56;
	c+=ice*spike*.52;
	return c;
}

// Light changes phase at the orbital glass. The geometry comes from the
// navigation ring, down to its inclination and active bearing.
vec3 combiner(vec2 p,vec3 c,float polar) {
	vec2 q=turn(p-rim.xy,-bank)/max(vec2(1.),rim.zw);
	float dist=(length(q)-1.)*rim.w;
	vec2 spoke=vec2(-cos(contact),sin(contact));
	float selected=pow(max(.0,dot(spoke,q/max(length(q),.0001))),15.);
	float side=smoothstep(-1.5,1.5,dist);
	float left=1.-smoothstep(-.81,.15,q.x);
	float backing=smoothstep(-.1,.27,-q.x);
	vec2 source=world.xy+world.z*vec2(cos(solar_angle),sin(solar_angle));
	float gleam=exp(-length(source-p)*.0023);
	vec3 glint=mix(vec3(.52,.87,.97),spectrum.rgb,.49);
	float inward=exp(-max(.0,dist)*.041);
	vec2 lattice=mod(p-gaze*vec2(5.,3.),7.5)-3.75;
	float grain=(1.-smoothstep(.25,1.24,length(lattice)))*smoothstep(42.,620.,p.x);
	vec3 tint=vec3(.005,.016,.029)+vec3(.014,.045,.056)*inward;
	tint+=glint*(.016*grain+.072*gleam*inward+.029*selected*inward);
	float edge=exp(-abs(dist)*.072);
	float coat=(.21+.79*left)*side*polar*backing;
	c=mix(c,c*vec3(.59,.62,.69)+tint,coat);
	float light=.017*edge+.087*edge*selected+.043*edge*gleam;
	light+=.093*hair(dist+17.,.42)*selected+.026*exp(-abs(dist+21.)*.05)*selected;
	c+=glint*polar*left*light;
	return c;
}

// Polarization follows each of the three meridians. The centre of the
// reflected band tracks the actual contact that the pilot is inspecting.
vec3 selectors(vec2 p,vec3 col) {
	float y=p.y-track_origins.y;
	if(abs(y)>track_spans.x+86. || p.x>1160.) return col;
	vec3 result=col;
	for(int i=0;i<3;i++) {
		float step_x=track_origins.x+track_origins.z*float(i);
		float bend=track_bends[i];
		float dx=p.x-step_x-bend*y*y;
		float limit=track_spans[i];
		float span=1.-smoothstep(limit,limit+86.,abs(y));
		float hit=max(0.,1.-abs(focus_track.x-float(i)));
		float selected=hit*exp(-abs(p.y-focus_track.y)*.0082);
		vec3 tint=mix(vec3(.21,.55,.82),vec3(.46,.82,1.),selected);
		float mask=smoothstep(-42.,14.,dx)*(1.-smoothstep(8.,246.,dx));
		float lattice=1.-smoothstep(.67,1.15,length(mod(p-gaze*vec2(5.,3.),6.)-3.));
		float reflective=exp(-abs(dx+10.)*.065)+.37*exp(-abs(dx+33.)*.029);
		float exposure=.036+.031*hit+.069*selected;
		result=mix(result,result*vec3(.61,.74,.81)+tint*(exposure+.036*lattice),span*mask);
		result+=tint*span*(reflective*(.049+.11*selected)+.055*hair(dx+14.,.45));
	}
	return mix(col,result,optical_depth);
}

void fragment() {
	vec2 p=(UV-.5)*field_size+vec2(960.,540.);
	vec2 q=p-vec2(960.,540.);
	vec2 v=q/vec2(960.,540.);
	float depth=scan_y-p.y;
	float seat=scan_y<1126. ? smoothstep(-7.,31.,depth) : cover_amount;
	vec2 px=1./field_size;
	float ready=smoothstep(.027,.396,link);
	float r2=dot(v,v);
	vec2 offset=(v*(1.7+r2*2.66)-gaze*4.-q*(.007+.006*transfer))*seat;
	vec2 sample_at=SCREEN_UV+offset*px;
	float blur=3.2+2.6*min(1.,r2)+4.1*detail+2.4*(1.-ready);
	float lod=clamp(log2(1.+blur/max(.78,SCREEN_PIXEL_SIZE.x*field_size.x)),.0,4.);
	vec3 field=textureLod(window_view,sample_at,lod).rgb;
	vec3 sharp=textureLod(window_view,sample_at,0.).rgb;
	float vignette=1.-.56*smoothstep(.42,1.82,r2);
	vec3 sky=mix(field,sharp,ready*.097);
	sky=mix(sky,vec3(dot(sky,vec3(.22,.63,.15))),.14);
	sky=sky/(1.+1.06*sky)*vec3(.67,.75,.87);
	sky*=vignette*(1.-.5*detail);
	sky+=vec3(.004,.017,.039)+vec3(.003,.018,.04)*vignette;
	// The camera has three focal planes. The upper field and the reading
	// area absorb off-axis light, while the lower horizon stays clear.
	float pane=1.-.51*smoothstep(.64,.96,abs(v.y));
	float field_mask=smoothstep(.0,.88,1.-intensity);
	float lectern=smoothstep(611.,872.,p.x)*(1.-smoothstep(1450.,1870.,p.x));
	lectern*=smoothstep(95.,321.,p.y)*(1.-smoothstep(542.,804.,p.y));
	sky=mix(sky,sky*vec3(.37,.52,.61)+vec3(.004,.009,.02),lectern*(.85-.75*field_mask));
	float slope=q.x+.354*q.y+gaze.x*63.;
	float reflection=exp(-abs(slope-839.)*.012)+.45*exp(-abs(slope+747.)*.015);
	sky+=vec3(.014,.027,.044)*reflection;
	vec3 col=mix(sharp,sky,seat);
	vec2 from_center=p-world.xy;
	float paint=ready*intensity*seat;
	float ends=1.-smoothstep(66.,150.,p.y)+smoothstep(850.,960.,p.y);
	paint*=1.-.85*ends*smoothstep(.12,.83,eclipse);
	if(paint>.001 && world.z>2. && length(from_center)<world.z+208.) {
		col=mix(col,chart(from_center,col),paint);
	}
	col=combiner(p,col,(1.-detail)*seat);
	if(optical_depth>.001) col=selectors(p,col);
	col*=mix(1.,pane*(.66+.34*smoothstep(56.,185.,p.y)),seat);
	if(sweeping) {
		float line=hair(depth,.83);
		float trail=exp(-max(.0,depth)*.024)*smoothstep(-1.,6.,depth);
		float flux=.71+.29*pow(max(.0,1.-abs(v.x)),2.);
		col+=vec3(.64,.91,1.)*line*flux;
		col+=vec3(.23,.71,1.)*(.128*trail+.239*exp(-abs(depth)*.224))*flux;
	}
	col+=(hash(floor(FRAGCOORD.xy))-.5)*.007*seat;
	COLOR=vec4(col,1.);
}
