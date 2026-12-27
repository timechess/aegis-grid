// Wide fields. Two depths of fine structure keep the absorbing dust
// independent of the stars and of the wisps that scatter their light.
vec3 interstellar(vec2 pos, float t) {
	vec2 flow=.018*vec2(sin(.044*t),cos(.035*t));
	vec2 v=pos*.0038;
	vec2 large=vec2(fb(v+flow),fb(v.yx-6.-flow))-.5;
	float fold=fb(v*2.65+large*2.2+flow)-.5;
	float fine=fb(v*8.3+vec2(fold,large.y)*2.1)-.5;
	return vec3(large.x+.53*fold+.28*fine,large.y+.35*fold,fold+.57*fine);
}

vec3 beacon(vec2 d, vec3 tint, float power, float blur) {
	float rr=dot(d,d);
	float bloom=exp(-sqrt(rr)/(power*13.))*.30+glow(sqrt(rr),7.*power)*.26;
	return spark(d,tint,1.71*power,blur)+tint*power*bloom;
}

// The brightest members light up ribbons of dust at slightly different depths.
vec3 reflection(vec2 d, float strength, float filaments, float dust, float blur) {
	float cloud=halo2(d+vec2(10.,-28.),vec2(95.,123.)*strength);
	vec3 velvet=vec3(.08,.226,.48)*(.62+filaments)*(1.03+.83*dust);
	vec3 flame=beacon(d,vec3(.28,.63,1.),strength,blur);
	return velvet*(cloud*strength*.48)+flame;
}

void sky_plate(int id, vec2 p, float t, float blur, float pixel,
		inout vec3 light, inout float density, inout float extinction, inout vec3 cores) {
	vec3 ice=vec3(.34,.61,1.);
	vec3 amber=vec3(1.,.55,.18);
	vec3 d=interstellar(p+vec2(670.,427.)*float(id),local_time(t,.36));
	vec2 v=p+d.xy*86.;
	float grain=clamp(.56+1.29*d.z+.83*d.x,.04,1.35);
	float fog=clamp(.50+1.36*d.y-.43*d.z,.03,1.24);

#if PLATE == 0
	// Galactic bulge, with patchy dust along its fractured midplane.
	vec2 q=p-vec2(841.,384.);
	float x=.915*q.x-.403*q.y;
	float y=.403*q.x+.915*q.y;
	float lane=y+94.*d.y+108.*d.x+64.*d.z;
	float ribbon=glow(lane,108.+49.*grain);
	float cloud=halo2(vec2(x,lane),vec2(507.,136.));
	float rip=lane+41.*sin(.006*x-1.3)+d.z*102.;
	float spurs=glow(rip-.086*x-39.,16.)+glow(rip+55.+.18*x,11.);
	float opaque=glow(rip,22.+36.*fog)+spurs*.80;
	opaque+=ribbon*max(0.,-.20-d.x-d.z)*3.3;
	extinction*=exp(-opaque*(1.41+1.41*grain));
	float swell=cloud*.84+ribbon*(.56+fog)+glow(y,321.)*.22;
	density+=swell*1.84*(.68+.73*grain);
	vec3 edge=mix(vec3(.095,.15,.235),vec3(.36,.312,.252),ribbon);
	light+=extinction*swell*(edge*(.17+.43*grain)+cloud*vec3(.146,.143,.133));
	light+=vec3(.065,.055,.052)*swell*fog*(.12+grain);
	light+=vec3(.8,.48,.23)*glow(x-44.,108.)*glow(rip+26.,14.)*grain*extinction;
	cores+=beacon(p-vec2(346.,287.),ice,1.05,blur);
	cores+=spark(p-vec2(224.,560.),amber,1.15,blur);
#elif PLATE == 1
	// A crooked river of absorbing dust branches around Antares.
	vec2 q=v-vec2(690.,386.);
	float run=q.x*.948+q.y*.318;
	float y=q.y*.948-q.x*.318;
	float b=y-68.*sin(.006*run+.1)+62.*d.z+102.*d.x;
	float aorta=glow(b,24.+fog*48.);
	float braid=glow(b-.24*run-69.*d.x-38.,17.+grain*14.);
	float thread=glow(b+.26*run-24.+87.*d.z,10.+18.*fog);
	float dark=aorta+braid*.94+thread*1.28;
	extinction*=exp(-dark*2.73*smoothstep(-103.,77.,run));
	vec2 a=p-vec2(635.,261.);
	vec2 star=p-vec2(461.,527.);
	float gold=halo2(star-vec2(33.,-66.)+115.*d.yz,vec2(170.,136.));
	float blue=halo2(a+150.*d.xz,vec2(175.,109.));
	float rose=halo2(q+vec2(318.,137.),vec2(133.,187.));
	float field=halo2(q,vec2(508.,334.));
	float stars=glow(y+7.,220.);
	float bend=glow(b+80.,102.);
	float m4=halo2(p-vec2(286.,497.),vec2(39.,38.));
	density+=stars*.68+field*.53+gold*.48+glow(b,204.)*.58+8.*m4;
	light+=vec3(.099,.085,.126)*(.61*stars+bend+glow(y-31.,133.)*.54)*(.17+fog+.46*grain)*extinction;
	light+=extinction*(.09+grain)*(.4+fog)*(
		blue*vec3(.19,.31,.62)+gold*vec3(.68,.424,.194)
		+rose*vec3(.343,.079,.112)+.095*field*vec3(.42,.31,.49));
	light+=vec3(.33,.28,.24)*m4+vec3(.107,.136,.27)*halo2(q,vec2(61.,47.))*grain;
	cores+=beacon(star,vec3(1.,.58,.22),1.75,blur)+beacon(a,ice,1.66,blur);
	cores+=spark(a+vec2(15.,-8.),ice,1.11,blur);
	cores+=beacon(p-vec2(365.,248.),vec3(1.,.56,.61),.91,blur);
	cores+=spark(p-vec2(743.,379.),ice,1.46,blur);
#elif PLATE == 2
	// Pleiades. Compact pairs and a much wider spray of blue reflection.
	vec2 q=p-vec2(756.,374.);
	float u=q.x+.24*q.y+24.*d.z+54.*d.y;
	float fibres=fb(vec2(u*.071,q.y*.0025)+34.);
	float comb=fb(vec2((q.y-.56*q.x+d.x*19.)*.055,q.x*.003));
	float sail=glow(u-73.,99.)*glow(q.y-168.,127.)*(.14+3.*fibres*fibres);
	float plume=halo2(q+vec2(-45.,-55.)+184.*d.yz,vec2(425.,325.));
	light+=plume*(vec3(.033,.068,.131)*(.18+fog+comb*comb)+.06*ice*grain);
	light+=vec3(.10,.268,.51)*sail*(.21+grain*.54);
	light+=vec3(.12,.26,.43)*plume*sq(comb)*glow(q.y+.41*q.x-37.,49.);
	float silk=1.55*sq(fibres)*comb;
	cores+=reflection(q-vec2(-314.,84.),1.17,silk,d.y,blur);
	cores+=reflection(q-vec2(-309.,38.),.76,silk,d.y,blur);
	cores+=reflection(q-vec2(-81.,18.),1.58,silk,d.y,blur);
	cores+=reflection(q-vec2(52.,103.),1.32,fibres,d.y,blur);
	cores+=reflection(q-vec2(184.,-8.),1.20,silk,d.y,blur);
	cores+=reflection(q-vec2(64.,-110.),1.36,silk,d.y,blur);
	cores+=reflection(q-vec2(152.,-174.),1.09,silk,d.y,blur);
	cores+=beacon(q-vec2(41.,-202.),ice,.82,blur);
	cores+=spark(q-vec2(222.,-105.),ice,1.1,blur)+spark(q-vec2(-52.,-3.),ice,.92,blur);
	density+=.82*plume+.21*glow(u,862.);
	extinction*=exp(-plume*max(.0,d.z+d.y));
#elif PLATE == 3
	// Coalsack. The brightest few foreground stars remain in a dark bay.
	vec2 q=v-vec2(993.,324.);
	float y=q.y-.146*q.x+111.*d.x+37.*d.z;
	float l=length((q+75.*d.zx)*vec2(.0039,.0051));
	float body=1.-smoothstep(.44,1.19,l+.48*d.x+.70*d.z);
	float tail=halo2(q-vec2(164.,156.)+74.*d.yz,vec2(121.,115.));
	float shrivel=glow(q.x-.83*q.y-85.+76.*d.x,33.)*glow(q.y-285.,133.);
	float dark=body+.90*tail+.63*shrivel;
	float river=glow(y,154.+86.*grain);
	float swell=halo2(q+vec2(405.,-82.)+d.xy*245.,vec2(269.,158.));
	float dust=clamp(.76+1.04*d.x+1.22*d.z,.05,1.);
	extinction*=exp(-3.46*dark-river*max(.0,d.y+d.z)*2.);
	density+=(2.74*river*glow(q.x,1057.)+1.37*swell)*(.6+.82*fog);
	light+=vec3(.145,.168,.203)*(river*.81+1.47*swell)*dust*extinction;
	light+=vec3(.034,.014,.006)*dark*fog;
	vec3 sun=vec3(1.,.72,.39);
	cores+=beacon(p-vec2(551.,487.),ice,1.3,blur);
	cores+=beacon(p-vec2(637.,139.),sun,.95,blur);
	cores+=beacon(p-vec2(719.,301.),ice,1.15,blur);
	cores+=beacon(p-vec2(477.,228.),ice,.96,blur);
	cores+=spark(p-vec2(529.,338.),sun,.69,blur);
	cores+=beacon(p-vec2(1474.,328.),ice,1.39,blur);
	cores+=beacon(p-vec2(1708.,286.),vec3(1.,.88,.68),1.25,blur);
#elif PLATE == 4
	// Winter sky. Disjoint bands around the Belt, a small sword and
	// a cool orange star outside the incomplete shell.
	vec2 q=p-vec2(871.,338.);
	vec2 z=vec2(.949*q.x+.315*q.y,.949*q.y-.315*q.x);
	vec2 a=(z+vec2(32.,75.)+d.xz*136.)*vec2(.00213,.00252);
	float side=length(a)-1.+.022*sin(5.*a.x+4.*a.y);
	float f=glow(side,.040)*.79+glow(side+.046,.142)*.42;
	float front=clamp(.58-.66*a.x+.34*a.y,.02,1.2);
	float arc=front*clamp(.57+2.02*d.y+1.37*d.x,.015,1.27)*f;
	float loop=glow(side+.22+.22*d.x,.26)*front;
	float k=glow(q.y-.274*q.x-27.+54.*d.z,198.);
	float lens=halo2(z-vec2(24.,166.)+72.*d.zx,vec2(79.,63.));
	float ember=halo2(z+vec2(554.,60.)+71.*d.xz,vec2(163.,158.));
	light+=vec3(.375,.098,.135)*arc*(.42+grain);
	light+=vec3(.146,.041,.053)*(loop+ember*1.28)*fog;
	light+=vec3(.071,.073,.106)*k*fog;
	light+=lens*(.24+1.04*grain)*vec3(.35,.154,.226);
	density+=.43*loop+.5*k*grain;
	extinction*=exp(-k*max(.0,d.x+d.z)*2.4);
	cores+=beacon(z-vec2(-95.,24.),ice,.92,blur);
	cores+=beacon(z-vec2(0.,0.),ice,1.15,blur);
	cores+=beacon(z-vec2(98.,-18.),ice,.94,blur);
	cores+=beacon(z-vec2(26.,163.),vec3(.85,.75,1.),1.05,blur);
	cores+=spark(z-vec2(27.,121.),ice,1.01,blur);
	cores+=spark(z-vec2(28.,209.),ice,1.02,blur);
	cores+=beacon(p-vec2(326.,144.),amber,1.58,blur);
	cores+=beacon(p-vec2(1450.,251.),ice,1.53,blur);
	cores+=beacon(p-vec2(514.,767.),ice,1.24,blur);
#elif PLATE == 5
	// IC 434. A continuous brow of dust rises into the red emission
	// front. Vary opacity inside the silhouette as well as at its edge.
	vec2 q=p-vec2(993.,281.);
	vec2 a=vec2(q.x-.346*q.y,.346*q.x+q.y);
	float hiss=fb(a*.039+42.+d.xz)-.5;
	vec2 sm=a*1.42+vec2(d.z,d.x)*51.+vec2(27.,28.)*hiss;
	float face=a.y+58.*d.x+31.*d.y+19.*sin(a.x*.008)-29.;
	float flex=12.*sin(sm.y*.031)+32.*smoothstep(-57.,34.,sm.y);
	float span=26.+33.*smoothstep(-54.,82.,sm.y);
	float z=sm.x-flex;
	float curl=glow(sm.y+42.,23.)*18.;
	float crest=glow(z+curl,span)*smoothstep(-96.,-50.,sm.y);
	float lip=halo2(vec2(sm.x+31.,sm.y+50.+.32*sm.x),vec2(33.,21.));
	float arch=halo2(sm+vec2(58.,19.),vec2(21.,20.));
	float foot=halo2(sm-vec2(14.,91.),vec2(132.,57.));
	float pillar=crest+lip*.77+arch*.39+foot*.69;
	float head=smoothstep(.28,.76,pillar);
	float ridge=glow(a.x-92.,581.)*smoothstep(-501.,-186.,a.x);
	float wind=smoothstep(-407.,-12.,face)*(1.-smoothstep(-9.,37.,face));
	float wall=max(head,smoothstep(-21.,21.,face));
	float windward=glow(face+8.,9.)*(1.-head)+.46*glow(pillar-.43,.119)*smoothstep(13.,32.,-face);
	float back=glow(face+48.,213.);
	float veins=fb(vec2(a.x*.023,a.y*.003)+d.xz+vec2(31.,8.));
	extinction*=exp(-ridge*(wall*1.61+.84*head));
	light+=vec3(.093,.077,.067)*ridge*wall*(.39+grain+1.5*hiss)*back;
	light+=ridge*vec3(.555,.133,.214)*(wind*(1.-wall)*(.166+.45*grain)*(.75+veins)+.46*windward*(.32+fog));
	light+=ridge*vec3(.13,.058,.068)*back*grain*extinction;
	vec2 f=v-vec2(433.,493.);
	f+=d.xz*86.+vec2(29.,43.)*hiss;
	float branch=glow(f.x-.25*f.y+66.*d.x+31.*sin(.023*f.y),18.);
	branch+=.96*glow(f.x-.83*abs(f.y)+90.*d.z+22.,10.);
	branch+=.72*glow(f.y+.56*abs(f.x)+53.*d.y,9.);
	float fire=halo2(f+d.xy*35.,vec2(179.,166.))*exp(-1.96*branch);
	light+=vec3(1.18,.62,.411)*fire*(.44+grain*1.14)*(.75+.71*fog);
	light+=vec3(.098,.171,.232)*halo2(f+vec2(-94.,189.),vec2(173.,128.))*fog;
	density+=.31*(fire+ridge*back);
	cores+=beacon(p-vec2(570.,298.),ice,2.11,blur);
	cores+=beacon(p-vec2(812.,525.),ice,.78,blur);
	light+=vec3(.107,.29,.46)*halo2(p-vec2(812.,525.)+58.*d.zy,vec2(91.,79.))*grain;
#elif PLATE == 6
	// Cygnus: a gulf cut into one bank, a narrow beak on the other.
	vec2 a=p-vec2(648.,407.);
	vec2 q=vec2(.748*a.x-.663*a.y,.663*a.x+.748*a.y);
	vec2 z=q+d.xy*173.+d.zz*91.;
	float x=z.x;
	float y=z.y;
	float gap=x+122.*glow(y-57.,89.)-64.*glow(y-175.,61.)+.13*y;
	float edge=gap+31.*d.z+44.*d.y;
	float cape=glow(y-148.,83.)*glow(gap,204.);
	float peninsula=smoothstep(-354.,-96.,y)*smoothstep(-543.,-218.,x)
		*(1.-smoothstep(-28.,25.,edge))*(1.-smoothstep(176.,311.,y));
	float gulf=halo2(z-vec2(-5.,117.),vec2(245.,254.));
	float opposite=gap-219.-99.*sin(.012*y-1.)-152.*glow(y+49.,87.);
	float beak=glow(y+78.,100.)*glow(x-238.+1.33*y,145.);
	float coast=halo2(z-vec2(421.,23.),vec2(203.,261.))*smoothstep(-93.,8.,opposite)+.9*beak;
	float ash=glow(x-57.+.46*y+73.*d.x,65.)+gulf*.66;
	extinction*=exp(-2.38*ash);
	float front=glow(edge+18.,19.)*glow(y-80.,195.);
	float flare=glow(opposite,19.)*glow(x-333.,91.)*glow(y,251.);
	vec3 light_blue=vec3(.235,.419,.668);
	vec3 gold=vec3(.987,.471,.167);
	light+=(peninsula+coast*.8)*(light_blue+vec3(.218,.04,.017)*(.35+grain))*(.24+1.07*fog)*(.47+.91*grain)*extinction;
	light+=gold*(.84*front+flare*.79+.56*cape*peninsula)*(.22+grain)*(.19+fog);
	light+=vec3(.055,.092,.131)*(peninsula+coast)*grain*.8;
	density+=.67*(coast+peninsula)+.42*glow(x,703.);
	cores+=beacon(p-vec2(1458.,268.),vec3(.68,.81,1.),1.24,blur);
	cores+=spark(p-vec2(460.,537.),ice,1.08,blur);
#elif PLATE == 7
	// IC 2118: reflected light skims the irregular edge of a cold cloud.
	vec2 a=p-vec2(568.,466.);
	vec2 q=vec2(.709*a.x+.705*a.y,.709*a.y-.705*a.x);
	float x=q.x+139.*d.x+41.*d.y;
	float y=q.y-51.*sin(.005*q.x)+118.*d.y+44.*d.z;
	float rim=y-67.*glow(x-55.,85.)+62.*glow(x+60.,32.)+91.*glow(x-206.,53.)+51.*d.z;
	rim-=66.*glow(x-22.,21.);
	float skull=halo2(vec2(x-5.,rim-29.),vec2(349.,92.));
	float chin=halo2(vec2(x-242.,y-28.),vec2(115.,75.));
	float veil=glow(rim-32.,97.)*glow(x-33.,289.);
	float silk=glow(rim-26.+26.*d.x,10.)*.50+glow(rim+32.,15.)*.45+glow(rim-81.-41.*d.z,8.)*.37;
	float wind=fb(q*vec2(.006,.054)+d.yx*1.4);
	float body=.35*skull+.48*chin+.23*veil+silk*veil;
	extinction*=exp(-.82*body);
	vec3 pewter=mix(vec3(.085,.15,.245),vec3(.49,.538,.607),fog*.72);
	light+=pewter*body*(.116+1.47*grain)*(.28+1.68*wind);
	vec2 rigel=p-vec2(1349.,186.);
	float lace=glow(p.y-118.+.18*p.x-126.*sin(.004*p.x)+124.*d.x,33.);
	light+=vec3(.34,.065,.103)*lace*grain*fog;
	light+=vec3(.084,.051,.075)*glow(rim+113.,42.)*fog*grain*glow(x,293.);
	light+=vec3(.142,.219,.364)*glow(length(rigel),90.);
	density+=.27*glow(y,357.)+.11;
	cores+=beacon(rigel,vec3(.47,.75,1.),2.40,blur);
	cores+=spark(p-vec2(436.,249.),amber,1.22,blur);
#elif PLATE == 8
	// Corona Australis. A cold cluster at the tip of a long dust plume.
	vec2 z=v-vec2(855.,324.);
	float x=.9*z.x-.436*z.y;
	float y=.436*z.x+.9*z.y;
	float bow=y+98.*sin(.0045*x+.71)+103.*d.z+51.*d.y;
	float spine=glow(bow,96.+47.*fog);
	float fissure=glow(bow+.22*x+44.*d.x,23.)*.74+glow(bow-95.+.22*x-61.*d.y,27.);
	float knot=halo2(vec2(x+427.,y-174.),vec2(178.,94.));
	float reach=1.-smoothstep(-51.,231.,x);
	float hook=glow(bow+94.+.218*x-45.*d.z,19.)*glow(x+381.,145.);
	float dust=reach*(spine*1.5+fissure+knot+hook);
	extinction*=exp(-dust*1.89);
	float cusp=glow(bow-109.,92.)*glow(x+294.,484.)*(.28+fog);
	float brown=reach*(cusp+glow(y,284.)*.58)*(.23+1.40*grain);
	light+=vec3(.182,.137,.121)*hook*grain*fog;
	light+=vec3(.228,.149,.096)*brown*(.45+.86*extinction);
	vec2 head=p-vec2(814.,306.);
	vec2 pin=p-vec2(989.,407.);
	float arc=length((z-vec2(54.,52.)+d.yx*22.)*vec2(.92,.73));
	float scarf=glow(arc-104.,25.)*smoothstep(-64.,75.,z.x);
	float hood=halo2(head+d.zx*74.,vec2(91.,88.));
	float ice_dust=halo2(pin+d.xy*83.,vec2(133.,87.));
	light+=ice*(hood*.68+scarf*.60+ice_dust*.55)*(.38+grain);
	density+=.36+.63*glow(y-143.,193.)+.67*ice_dust;
	cores+=beacon(head,ice,1.42,blur)+beacon(pin,ice,1.58,blur);
	cores+=beacon(head+vec2(-42.,71.),vec3(1.,.84,.48),.79,blur);
	cores+=spark(pin+vec2(32.,-91.),ice,.93,blur);
	cores+=spark(p-vec2(344.,789.),amber,1.32,blur);
#elif PLATE == 9
	// Zeta Oph. Closely spaced sheets turn back along the bow shock,
	// separating progressively into wisps farther down the wake.
	vec2 a=p-vec2(761.,354.);
	float x=.833*a.x+.553*a.y;
	float y=.833*a.y-.553*a.x;
	float drift=sin(.071*local_time(t,.18)+2.)*1.6;
	float vtx=33.*sin(.009*y)+33.*d.z+drift;
	vtx+=.051*abs(y)*sin(.019*y)+27.*d.x;
	float z=x+159.-.00130*y*y+vtx;
	float spread=.32+.00214*abs(y);
	float strands=fb(vec2((z+d.y*24.)*.083,y*.0028));
	float flow=fb(vec2(x*.004,y*.016)+d.xy*.58+vec2(0.,drift*.05));
	float red=glow(z,15.+27.*spread);
	float ridge=glow(z-21.*spread-39.*d.x,5.7+12.*spread)+glow(z+41.*spread-22.*d.z,4.+8.*spread);
	float silk=glow(z-22.-76.*d.y,23.)+glow(z-87.*spread-35.*d.x,15.);
	float wing=glow(z,149.)*glow(y,442.);
	float foil=glow(y+18.,324.)*(.14+1.38*flow)*(.34+1.93*strands*strands);
	vec3 edge=mix(vec3(.05,.238,.224),vec3(.849,.283,.147),glow(y-55.,255.));
	light+=edge*(red*.74+ridge*.94+silk*.44)*foil;
	light+=vec3(.70,.47,.32)*red*glow(y-6.,160.)*grain*strands;
	light+=vec3(.047,.169,.158)*(wing*.8+glow(z-225.,140.)*.65)*fog*grain;
	density+=.22*wing+.29*glow(y,441.);
	cores+=beacon(a,vec3(.35,.78,1.),1.64,blur);
	cores+=spark(p-vec2(462.,206.),ice,1.33,blur);
#endif
}
