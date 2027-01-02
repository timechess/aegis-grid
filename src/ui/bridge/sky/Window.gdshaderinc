uniform vec2 field_size=vec2(1920.,1080.);
uniform float polarize=0.;
// Flight only. The limb runs aft ahead of the stars behind it.
uniform vec2 transit=vec2(0.);
uniform float bank=0.;
uniform float scan_y=1126.;

// Let the weather and the planet move against a steady distant field.
vec3 space(vec2 p, float blur, float pixel) {
	float seed=sky_id.y;
	float t=time_s;
	vec2 registration=field_offset();
	vec2 source=p+vec2(24.,14.)*registration;
	vec3 light=vec3(0.);
	vec3 cores=vec3(0.);
	float density=0.;
	float extinction=1.;
	sky_plate(int(sky_id.x),source,t,blur,pixel,light,density,extinction,cores);

	vec2 q=(source-vec2(940.,503.))/691.;
	vec2 key=vec2(seed,seed*.739);
	vec2 dust=source+key*47.;
	vec2 passing=dust+transit*.23;
	float k=mod(sky_id.x,4.);
	vec2 warp=vec2(fb(q*1.9+key),fb(q.yx*2.+key))-.5;
	float curl=fb(q*5.+warp+key)-.5;
	float clumps=fb(q*12.+2.*warp-key+curl);
	float veil=clamp(.56+1.14*curl+.58*(clumps-.5),.05,1.);
	vec3 dim=vec3(.003,.007,.018)+vec3(.45,.64,1.)*(.009+.028*veil*veil);
	// Starlight behind the dust. Vary the light along a separate stellar
	// plane to keep clusters and voids independent from the emission front.
	vec2 plane=(source-vec2(964.,520.))/1080.;
	float spread=plane.y+.47*cos(seed)*plane.x+.23*sin(seed*.73);
	float galactic=glow(spread+.19*warp.x+.13*curl,.094+.025*k);
	float stars=(.55+.58*veil)*(.48+clumps);
	float haze=galactic*stars*.53;
	float field=clamp(haze+1.10*density+.023,.0,2.24);
	vec2 distal=mat2(vec2(.8,.6),vec2(-.6,.8))*dust;
	vec3 near_stars=grains(passing+registration*8.,27.3,blur,t*1.17,pixel)*2.62
		+grains(distal+registration*15.,62.6,blur,t*.83,pixel)*3.32;
	vec3 fine_stars=grains(dust,6.8,blur,t*.54,pixel)*(.50+1.21*field)
		+grains(distal.yx-37.,13.93,blur,t*.67,pixel)*(1.38+1.48*field)
		+grains(dust+34.,3.93,blur,t*.45,pixel)*(.135+1.08*field)
		+grains(distal-47.,9.35,blur,t*.37,pixel)*(.35+.91*field);
	// Resolve one extra level of faint stars where the grid has room.
	float resolve=1.-smoothstep(.48,.94,pixel);
	if(resolve>0.) {
		fine_stars+=grains(distal+85.,2.86,blur,t*.32,pixel)*resolve*(.082+.34*field);
	}
	light+=vec3(.34,.43,.68)*haze*.068;
	light+=fine_stars*extinction*(.87+.24*clumps)+near_stars*(.94+.38*field);
	vec2 cell=(passing + registration*13.)/248.;
	vec2 id=floor(cell);
	vec2 local=(fract(cell)-.21-.58*vec2(hash(id+2.2),hash(id-19.2)))*248.;
	float scale=.28+1.35*pow(hash(id-8.36),4.);
	vec3 hue=mix(vec3(.30,.62,1.),vec3(1.,.65,.35),smoothstep(.54,.87,hash(id+2.24)));
	// Bright cores are already nearly white. Let their wings catch the
	// light independently, without shifting the star or pulsing the sky.
	float crest=glint(t*.52,vec2(hash(id+9.),hash(id-6.31)));
	float flux=mix(.79,1.52,crest);
	cores+=spark(local,hue,scale*(.89+.12*crest),blur)*flux*(1.-smoothstep(28.,52.,length(local)));
	vec3 rgb=dim+light*(1.-.13*blur)+cores;
	rgb=max(vec3(0.),rgb);
	vec3 plate=1.-exp(-rgb*1.03);
	float value=dot(plate,vec3(.23,.66,.11));
	return clamp(mix(vec3(value),plate,1.12),vec3(.0),vec3(1.));
}

// Longitude and illumination vary, but surface relief, coasts and cities
// are anchored to one globe. Only the high clouds move across the map.
const float F=5600.;
vec3 latitude_map(vec2 uv, float light, float specular) {
	float basin=fb(uv*.81+7.);
	float crags=fb(uv*4.7+basin*2.4);
	float land=basin+.29*(crags-.5);
	float weather=local_time(time_s,.53);
	vec2 flow=vec2(.18*sin(.022*weather),.045*cos(.013*weather));
	// Wind bends the cloud deck independently of the coastline. The curl
	// is local to one weather system and is identical in every view.
	vec2 storm=uv-vec2(7.8,5.32);
	float eye=dot(storm,storm);
	float spin=4.23*exp(-eye*.51)+.26*cos(.041*weather)*exp(-eye*.4);
	vec2 sky=mat2(vec2(cos(spin),sin(spin)),vec2(-sin(spin),cos(spin)))*storm+vec2(7.8,5.32);
	vec2 coords=sky*vec2(.87,1.45)+1.64*basin+flow;
	float air=fb(coords);
	vec2 d=sky*vec2(2.3,4.75)+vec2(1.3*basin,air*1.7);
	float fine=fb(d*2.4+air+flow*3.8);
	// Erode the cloud edges in their own moving coordinate system.
	// Fade out tiny structure near the limb to avoid a sparkling rim.
	float detail=smoothstep(.05,.32,uv.y*.1);
	float wisps=n(sky*vec2(29.,57.)+vec2(air,fine)*2.6+flow*6.)-.5;
	float tufts=n(sky*vec2(76.,103.)+wisps+fine*2.5+flow*8.)-.5;
	float w=air*.61+fine*.39-.12*glow(eye,.061)+detail*(.078*wisps+.033*tufts);
	float cloud=smoothstep(.49,.722,w);
	float shade=sq(1.-smoothstep(.32,.68,w));
	float city=pow(n(uv*12.)*.68+n(uv*34.)*.32,4.)*smoothstep(.48,.61,land);
	float streets=smoothstep(.63,.91,n(uv*69.))+.10*smoothstep(.4,.75,n(uv*44.));
	float coast=smoothstep(.47,.52,land);
	float shelf=glow(land-.49,.022);
	vec3 sea=vec3(.011,.11,.239)+vec3(.009,.12,.12)*shelf;
	sea+=vec3(.99,.84,.62)*specular*.83;
	vec3 ridge=mix(vec3(.071,.176,.164),vec3(.49,.378,.241),smoothstep(.43,.82,land))*(crags+.34);
	vec3 day=mix(sea,ridge,coast)*(.84-.28*smoothstep(.38,.53,w));
	day=mix(day,vec3(.735,.828,.941)*(.46+.75*fine),cloud);
	vec3 night=mix(vec3(.012,.029,.076),vec3(.041,.079,.128),land);
	night+=vec3(1.,.56,.17)*city*(streets*7.+.49)*shade*(1.-smoothstep(.0,.31,light));
	night=mix(night,vec3(.096,.161,.259)*(.56+.9*fine),cloud);
	vec3 rays=mix(vec3(1.,.52,.29),vec3(1.,.99,1.),smoothstep(.0,.54,light));
	return night*(1.-.55*light)+day*rays*light;
}

vec3 planet(vec2 p, float edge, float sun, vec2 bearing) {
	float rr=PLANET*inversesqrt(1.+sq(PLANET/F));
	float b=F*F+dot(p,p);
	float t=(F*F-sqrt(max(0.,F*F*F*F-b*(F*F-rr*rr))))/b;
	vec3 normal=normalize(vec3(p*t,F*(1.-t)));
	vec3 ray=normalize(vec3(bearing,world_phase.y));
	float cosine=dot(normal,ray);
	float day=smoothstep(-.17,.15,cosine)*(.143+.79*pow(max(.0,cosine),.71));
	float specular=pow(max(0.,dot(normal,normalize(ray+vec3(.0,.0,1.)))),87.);
	float shift=mod(atan(normal.x,-normal.y)+world_phase.x+bank+local_time(time_s,.55)*.00056+1.5,TAU)-1.5;
	vec2 uv=vec2(shift*6.,asin(clamp(normal.z,-1.,1.))*10.);
	vec3 c=latitude_map(uv,day,specular);
	// Blend across the wrap instead of introducing a map seam.
	if(shift>4.12) {
		vec3 west=latitude_map(uv-vec2(6.*TAU,0.),day,specular);
		c=mix(c,west,smoothstep(4.12,TAU-1.5,shift));
	}
	float haze=exp(-max(0.,edge)*.0116);
	c+=vec3(.117,.248,.475)*haze*(.54+.94*day);
	c+=vec3(.102,.213,.314)*day*pow(1.-normal.z,2.);
	float fire=glow(sun,225.)*exp(-edge*.010);
	c+=vec3(1.,.44,.17)*fire*(.11+.93*c.b)*world_phase.w;
	c+=vec3(.2,.61,1.04)*exp(-edge*.147)*(.34+.61*smoothstep(-.4,.31,cosine));
	c+=vec3(.43,.13,.045)*glow(cosine,.07)*day;
	return c;
}

void fragment(){
	vec2 frag=(UV-.5)*field_size+vec2(960.,540.);
	vec2 p=(frag-centre+transit)/zoom;
	float pixel=length(dFdx(p));
	float edge=PLANET-length(p);
	float blur=1.-focus;
	vec2 bearing=light_bearing();
	vec2 d=p-bearing*PLANET;
	float sun=length(d);
	float limb=abs(edge);
	// With the atlas active the lens transmits only the distant stellar
	// plane. Keep its exact dust and star registration across the change.
	vec3 col=vec3(0.);
	float exposed=polarize*smoothstep(.0,28.,scan_y-frag.y);
	if(edge<=0. || exposed>0.) col=space(p+ANCHOR-transit*(.80/zoom),blur*4.,pixel);
	if(edge>0. && exposed<1.) col=mix(planet(p,edge,sun,bearing),col,exposed);
	float facing=max(.0,dot(normalize(p),bearing));
	float high=.27+.49*facing+.16*world_phase.w;
	high*=mix(.52,1.,smoothstep(-4.9,-.8,world_phase.y))+.35*world_phase.w;
	vec3 air=vec3(.02,.18,.44)*glow(limb,32.)*high;
	air+=vec3(.083,.514,.92)*glow(limb,5.3)*high+vec3(.61,.77,.91)*glow(limb,1.53)*(.096+high);
	vec3 light=vec3(1.,.48,.13)*glow(sun,84.)*.87+vec3(1.,.78,.32)*glow(sun,20.)*1.22;
	light+=vec3(1.,.62,.21)*glow(limb,3.)*glow(sun,210.)*2.;
	light+=vec3(1.,.75,.41)*glow(d.y,1.9)*glow(d.x,213.)*.34;
	col+=(air+light*world_phase.w)*(1.-exposed);
	col*=1.-.32*pow(length((UV-.5)*1.42),2.);
	// Roll off glints and the bright limb without lifting the black sky.
	vec3 excess=max(col-.72,vec3(0.));
	col+=.248*(1.-exp(-excess/.248))-excess;
	col+=(hash(frag)-.5)*.009;
	COLOR=vec4(col,COLOR.a);
}
