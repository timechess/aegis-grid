// All distances are projected on the 1920 × 1080 focal plane.
// Work in a different camera frame for each object. No star catalog is sampled.
// Two correlated scales of shear and a separately advected, finer dust layer.
// Inputs are pixel offsets; the oscillation amounts to a few pixels per minute.
vec3 c_cloud(vec2 p, vec2 tide) {
	vec2 u = p * .008;
	vec2 broad = vec2(fb(u+tide*.027), fb(u.yx+13.7-tide*.041))-.518;
	vec2 mid = at_angle(u,vec2(.60,.80))*3.24 + 1.65*broad;
	float dust = fb(mid + tide*.052)-.52;
	return vec3(broad + dust*vec2(.36,-.22), dust);
}

float c_mottle(vec2 p, vec3 gas) {
	vec2 u = p*.056 + 3.7*gas.xy + 1.7*gas.z;
	float v = n(u)*.54 + n(at_angle(u,vec2(.28,.96))*2.11)*.32 + n(u*4.57)*.14;
	return v-.50;
}

float c_merge(float a,float b,float width) {
	float s = max(0.,width-abs(a-b))/width;
	return min(a,b)-.25*width*s*s;
}

// Distance to a weathered column lying along the local x axis. A
// trailing plume flares downwind, behind a heavier rounded head.
float c_spire(vec2 p, float w) {
	float height = max(0.,-p.x);
	float width = w*(.54+.53*glow(height,w))+.093*height;
	return length(vec2(max(0.,p.x)*.83,p.y))-width;
}

void sky_plate(int id, vec2 p, float t, float blur, float pixel, inout vec3 light, inout float density,
		inout float extinction, inout vec3 cores) {
	float age=local_time(t,.24);
	vec2 tide = vec2(sin(.031*age+float(id)),cos(.046*age-float(id)));
	vec3 gas = c_cloud(p + float(id)*vec2(193.,-226.),tide);
	float grit = c_mottle(p,gas);
	float scattered = clamp(.63+1.62*gas.z+.66*grit,.08,1.45);
	vec3 icy = vec3(.53,.76,1.);
	vec3 amber = vec3(1.,.63,.38);
	vec3 pearl = vec3(.91,.92,1.);
#if PLATE == 0
	// Edge-on shock fronts. A rippled sheet splits into distinct cool
	// and warm traces. Smaller strands follow the local shear of each.
	vec2 q = at_angle(p-vec2(755.,443.),vec2(.891,-.454));
	float x = q.x;
	float y = q.y + .00015*x*x + 88.*(n(vec2(x*.005,12.8))-.5);
	vec2 wind = vec2(x*.009,y*.031);
	float fold = fb(wind*.48 + 2.*gas.xy + tide*.05)-.515;
	float thread = fb(wind*1.9 + 1.4*gas.yx + fold)-.52;
	float a = y + 91.*fold + 23.*gas.x + 14.*thread;
	float b = y - 42. + .146*x + 62.*gas.y - 113.*fold;
	float c = y + 106. - .00046*sq(x-12.) + 64.*(gas.x-gas.y) + 20.*thread;
	float mantle = halo2(q,vec2(607.,330.));
	float shine = (.48+scattered)*mantle;
	float cool = .66*glow(a,3.7)+.28*glow(a+13.+42.*thread,2.6)
			+ .22*glow(a+29.-52.*fold,11.)+.36*glow(c,3.1);
	float warm = .38*glow(b,3.4)+.27*glow(b-19.+48.*thread,6.)
			+ .18*glow(a-9.-45.*thread,3.)+.30*glow(c-18.-34.*thread,2.);
	float hair = glow(thread-.023,.036)*(.86+2.4*gas.x);
	float air = glow(a,45.)+.5*glow(c,29.);
	float ash = glow(b,58.)+.35*glow(a-60.,82.);
	light += shine*(vec3(.22,.71,1.)*(cool + air*(.068+.14*hair))
				+ vec3(.96,.27,.24)*(warm + ash*(.066+.13*hair)));
	light += vec3(.11,.24,.33)*shine*glow(y,124.)*(.16+.49*abs(fold));
	density += .52*mantle+.08;
	cores += spark(p-vec2(465.,495.),pearl,1.46,blur);
	cores += spark(p-vec2(1056.,224.),amber,.91,blur);
#elif PLATE == 1
	// The Trapezium shines out of an open, steep-walled cavity.
	vec2 q = at_angle(p-vec2(626.,411.),vec2(.953,.303));
	vec2 v = q + 133.*gas.xy + 26.*gas.z;
	float r = length(v*vec2(.78,1.));
	float edge = v.y - 81. + .0016*sq(v.x-8.) - .14*v.x;
	float stream = fb(vec2(v.x,v.y-.28*v.x)*vec2(.014,.029)+tide*.034)-.515;
	float cut = abs(v.y+.51*v.x+18.*stream)-.37*(v.x-32.)+38.*gas.z;
	float bite = 1.-smoothstep(-10.,27.,cut);
	float front = glow(edge,12.)+.44*glow(edge-20.+54.*stream,18.);
	float wings = glow(edge+115.*gas.z,63.)+.63*glow(edge+194.+180.*gas.y,75.);
	float blanket = halo2(v,vec2(465.,289.));
	float diffuse = blanket*(.76+1.6*gas.x+.55*grit);
	float inner = glow(r,92.);
	float shadow = smoothstep(.07,.32,stream+.41*gas.z+.13*grit)*smoothstep(60.,200.,r);
	vec3 cloud = vec3(.45,.106,.093)*diffuse*(.45+wings*.82);
	cloud += vec3(.87,.49,.32)*front*glow(v.x,196.)*(.47+.78*scattered);
	cloud += mix(vec3(.24,.49,.57),vec3(1.,.89,.79),inner)*inner*(.86+1.27*gas.y+.33*grit);
	cloud += vec3(.35,.57,.86)*glow(cut,16.)*glow(r,213.)*.42;
	light += cloud*(1.-.89*bite)*(1.-.74*shadow);
	light += icy*.073*halo2(q,vec2(77.,69.));
	extinction *= 1.-blanket*max(bite*.79,shadow*.68);
	density += .9*glow(r,98.)+.18*blanket;
	cores += spark(p-vec2(613.,407.),icy,1.49,blur);
	cores += spark(p-vec2(624.,425.),pearl,.89,blur);
	cores += spark(p-vec2(642.,410.),icy,1.13,blur);
	cores += spark(p-vec2(636.,393.),pearl,.80,blur);
	cores += spark(p-vec2(518.,534.),amber,1.04,blur);
#elif PLATE == 2
	// Broken H II shell with dark branching lanes on the near side.
	vec2 q = at_angle(p-vec2(852.,352.),vec2(.923,-.385));
	vec2 v = q*vec2(.90,1.11) + 136.*gas.xy;
	float r = length(v) + 30.*gas.z;
	float r0 = length(q*vec2(.92,1.10));
	float barrier = fb(v*.009+vec2(6.,14.)+.9*gas.xy + tide*.027)-.516;
	float shell = glow(r-181.-126.*barrier,76.)*smoothstep(48.,106.,r);
	float low = glow(r-143.+93.*gas.x,33.);
	float rim = glow(r-102.-107.*barrier,10.) + .45*glow(r-216.+169.*gas.z,15.);
	float fade = (1.-smoothstep(246.,460.,r0))*(1.-.74*smoothstep(48.,233.,q.x));
	float voids = smoothstep(.03,.195,barrier-.33*gas.z+.11*grit);
	float dust = glow(.048+gas.x*.37-barrier,.017)*smoothstep(80.,124.,r);
	vec3 cloud = vec3(.55,.104,.144)*shell*(.16+1.08*scattered);
	cloud += vec3(.43,.20,.135)*low*(.54+1.72*gas.x);
	cloud += vec3(.88,.41,.25)*rim*.41*scattered;
	cloud += vec3(.17,.29,.44)*glow(r,155.)*(.36+.68*gas.y);
	light += cloud*fade*(1.-.47*dust)*(1.-.66*voids);
	extinction *= 1.-.69*fade*shell*max(voids,dust);
	density += 1.29*halo2(q+vec2(17.,2.),vec2(101.,68.))+.23*glow(r,331.);
	cores += spark(p-vec2(795.,369.),icy,1.19,blur);
	cores += spark(p-vec2(806.,351.),pearl,.97,blur);
	cores += spark(p-vec2(871.,358.),icy,1.42,blur);
	cores += spark(p-vec2(843.,322.),icy,.82,blur);
	cores += spark(p-vec2(824.,391.),amber,.76,blur);
#elif PLATE == 3
	// Pillars. Cool photoevaporated gas glows behind the translucent
	// tips; the long dense tails occlude most of the background field.
	vec2 q = at_angle(p-vec2(544.,493.),vec2(.744,-.668));
	vec2 v = q + gas.xy*117.+37.*gas.z;
	float stream = fb(v*vec2(.007,.038)+tide*.06)-.515;
	v.y += 32.*stream;
	float main_tip = c_spire(v-vec2(246.,-82.),46.);
	float thumb = c_spire(v-vec2(138.,-166.),26.);
	float spine = c_spire(vec2(v.x-92.,v.y-49.+v.x*.157),39.);
	float stump = c_spire(vec2(v.x+59.,v.y-155.+v.x*.06),22.);
	float d = c_merge(c_merge(main_tip,thumb,33.),c_merge(spine,stump,19.),57.);
	d = c_merge(d, c_spire(v-vec2(211.,-36.),15.),14.);
	d = c_merge(d, c_spire(v-vec2(75.,93.),16.),19.);
	d = min(d, length(v-vec2(98.,116.))-12.);
	d = min(d, length(v-vec2(196.,-171.))-8.);
	d = c_merge(d, v.x+196.+.0019*sq(v.y)-118.*gas.x,93.);
	float soot = 1.-smoothstep(-6.,7.,d);
	float scarf = halo2(q,vec2(461.,309.));
	float cool = halo2(v-vec2(175.,8.),vec2(418.,246.))*(.41+.85*scattered);
	float lit = smoothstep(-399.,104.,q.x)*(.57+scattered);
	float rim = glow(d+2.,3.6)+.32*glow(d-10.-36.*stream,12.);
	float filigree = glow(stream-.023,.049);
	float shell = glow(d+12.,34.)*lit*(.56+.31*filigree+1.62*gas.x+.35*grit);
	light += vec3(.121,.379,.404)*cool*(1.-.96*soot);
	light += vec3(.32,.61,.68)*glow(d-18.,29.)*scarf*lit*.23*(1.-soot);
	light += vec3(.67,.195,.118)*shell*scarf;
	light += vec3(1.,.70,.51)*rim*scarf*lit*.42;
	light += vec3(.21,.078,.046)*soot*scarf*max(.0,scattered+stream);
	extinction *= 1.-.95*soot*scarf;
	density += .46*cool;
	cores += spark(p-vec2(694.,264.),amber,1.39,blur);
	cores += spark(p-vec2(657.,463.),amber,.85,blur);
	cores += spark(p-vec2(1027.,245.),icy,1.63,blur);
	cores += spark(p-vec2(922.,493.),pearl,1.08,blur);
#elif PLATE == 4
	// The illuminated filaments occupy two different depths. Cool,
	// turbulent synchrotron haze shows through gaps in the nearer web.
	vec2 q = at_angle(p-vec2(591.,409.),vec2(.914,.406));
	float shear = fb(q*vec2(.005,.012)+gas.yx*1.9+tide*.032)-.519;
	vec2 v = q + 143.*gas.xy + 34.*gas.z + shear*vec2(75.,-31.);
	float r = length(v*vec2(.76,1.13)) + 71.*gas.x + 69.*gas.y;
	r -= 48.*glow(v.y-49.,39.) + 37.*glow(v.x+43.,36.);
	r += 34.*glow(v.x-118.,72.)*smoothstep(-9.,122.,v.y);
	r += 47.*smoothstep(96.,219.,q.y)*smoothstep(95.,249.,q.x);
	float r0 = length(q*vec2(.76,1.06));
	float shell = 1.-smoothstep(145.,294.,r+54.*gas.y);
	float powder = fb(q.yx*vec2(.018,.010)+gas.xy*2.3+tide*.053+shear)-.52;
	float knot = fb(q*vec2(.021,.036)-gas.yx*2.22+tide*.044)-.52;
	float lace = powder-.51*gas.z+.23*shear;
	float a = glow(lace,.017)+.43*glow(lace-.057+.21*knot,.011);
	float b = glow(knot+.53*gas.x-.22*powder,.021);
	float edge = smoothstep(28.,209.,r);
	float exposed = clamp(.85+2.11*shear+.60*grit,.13,1.38);
	float knots = (a*(.72+1.49*knot)+.61*b+1.79*a*b)*exposed;
	float web = knots*shell*(.52+.71*edge);
	float dust = glow(lace+.033,.045)*shell*smoothstep(-.13,.095,gas.y);
	float haze = glow(r0+56.*gas.z,133.)*(.69+.69*scattered);
	float hot = glow(r-201.+130.*knot+77.*powder,5.4);
	float rim = glow(r-227.+112.*powder,11.);
	float tangle = glow(r-174.+88.*gas.x,82.)*(.47+.49*scattered);
	vec3 color = mix(vec3(.73,.139,.059),vec3(1.,.67,.29),smoothstep(-.08,.18,gas.z+.29*powder));
	vec3 body = vec3(.49,.65,.79)*haze*(.13+.65*shell);
	body += vec3(.102,.29,.49)*shell*(.26+.44*glow(powder,.074)+.67*gas.x);
	body += vec3(.25,.062,.054)*tangle;
	light += body*(1.-.45*dust);
	light += color*(web*.82+hot*.31*exposed+rim*.21*scattered);
	// Torn strands disappear gradually along the two long axes.
	float escape = v.y-.00089*sq(v.x+72.)+63.+91.*shear;
	float leak = v.y+.13*v.x+114.+83.*gas.y-49.*powder;
	float a_tail = glow(escape,4.3)+.41*glow(escape+31.+76.*gas.z,7.);
	float b_tail = glow(leak,3.1)+.74*glow(leak-21.-47.*knot,6.);
	float fade = smoothstep(127.,232.,r)*halo2(q,vec2(497.,297.))*(1.-smoothstep(229.,310.,p.y-409.));
	light += fade*scattered*(vec3(.71,.29,.13)*a_tail+vec3(.31,.56,.72)*b_tail);
	light += vec3(.45,.159,.11)*fade*glow(lace,.034)*glow(leak,121.);
	density += .04+.18*halo2(q-vec2(231.,0.),vec2(479.,236.));
	extinction *= 1.-shell*.58;
	cores += spark(p-vec2(593.,408.),pearl,.92,blur);
	cores += spark(p-vec2(1002.,266.),amber,1.33,blur);
#elif PLATE == 5
	// A tilted ridge cuts across the foreground. Secondary shocks
	// emerge from its surface, then dissolve in the cooler sky.
	vec2 q = at_angle(p-vec2(375.,503.),vec2(.57,.8216));
	float x = q.x+75.*gas.x;
	float top = 139.*glow(x+119.,99.)+49.*glow(x+182.,15.)+100.*glow(x-308.,51.)
				- 84.*glow(x-52.,71.)+107.*glow(x+55.,24.);
	float plume = fb(q*vec2(.021,.008)+gas.yx*1.73+tide*.057)-.514;
	float d = q.y+top+208.*gas.y+53.*gas.z+67.*plume;
	float cover = smoothstep(-7.,13.,d);
	float front = glow(d,4.3)+.56*glow(d+12.+44.*plume,12.);
	float shore = glow(d-48.,81.)*(.51+2.04*plume+.72*gas.x+.31*grit);
	float stratum = glow(d-62.+184.*gas.x,36.)+.50*glow(d-153.-216.*plume,59.);
	float fade = halo2(q,vec2(506.,388.));
	float dust = smoothstep(.025,.23,gas.x+gas.z*.53+grit*.17);
	float air = glow(d+67.,167.)*(.23+.59*scattered+.55*glow(plume,.047));
	light += vec3(.12,.26,.41)*air*fade*(1.-cover);
	light += vec3(1.,.74,.46)*front*(.38+.81*scattered)*fade;
	vec3 cloud = vec3(.78,.47,.229)*shore + vec3(.48,.237,.104)*stratum;
	cloud += vec3(.61,.37,.16)*glow(d-92.+185.*gas.x,9.)*scattered;
	cloud += vec3(.39,.116,.069)*scattered*glow(d,250.);
	light += cloud*fade*cover*(1.-.74*dust);
	extinction *= 1.-.83*cover*fade;
	density += .12+.23*air;
	cores += spark(p-vec2(693.,276.),icy,1.62,blur);
	cores += spark(p-vec2(324.,493.),amber,1.19,blur);
	cores += spark(p-vec2(455.,770.),pearl,.91,blur);
#elif PLATE == 6
	// A transparent, tilted shell. Winds tear the east side open.
	// Closely spaced cometary knots occur along the surviving edges.
	vec2 q = at_angle(p-vec2(513.,461.),vec2(.799,-.602));
	vec2 v = q*vec2(.73,1.09) + gas.xy*53.;
	float r = length(v);
	vec2 st = q+5.*gas.xy+3.*gas.z;
	vec2 rad = st / sqrt(dot(st,st)+183.);
	float filaments = n(rad*96.+gas.xy*2.33+tide*.028+q*.038)-.5;
	float spokes = n(rad*37.+1.86*gas.yx+q*.026)-.5;
	float fibre = .68*filaments+.39*spokes;
	float shade = fb(q*.012+gas.xy*1.87+tide*.031)-.514;
	float inner = r + 12.*fibre+28.*gas.z;
	float outer = length(v*vec2(1.04,.941)-vec2(19.,-37.))+51.*gas.x;
	float broken = smoothstep(-.16,.091,shade+.43*gas.z+.11*spokes);
	float gate = 1.-smoothstep(14.,173.,v.x-.45*v.y+58.*gas.x);
	float neck = 1.-smoothstep(40.,157.,-v.x+v.y*.31+56.*gas.y);
	float cap = length(v*vec2(.91,1.07)+vec2(34.,-15.))+38.*gas.y;
	float flank = length(v*vec2(.97,.97)-vec2(15.,-26.))+32.*gas.z;
	float top = glow(cap-149.+12.*fibre,16.)*smoothstep(-31.,122.,-v.y)*gate;
	float base = glow(flank-171.+12.*fibre,17.)*smoothstep(-11.,137.,v.y)*neck;
	float silky = glow(outer-173.+18.*fibre,21.)*(.16+.57*scattered)*broken;
	float lips = (top+base)*(.53+.36*broken+.28*fibre+.34*grit);
	float drift = glow(inner-137.,34.)*(.09+.91*gate)*(.23+.42*broken+.29*fibre);
	float veil = glow(inner-113.,39.)*(.41+.43*shade+.23*spokes+.12*filaments);
	float blue = glow(inner-88.+25.*gas.y,47.)*smoothstep(7.,87.,inner);
	float gaps = smoothstep(.16,.48,fibre)*glow(inner-124.,38.);
	float bow = glow(outer-246.+87.*gas.z,7.)*smoothstep(-60.,120.,v.x);
	vec3 oxygen = mix(vec3(.088,.38,.682),vec3(.094,.52,.552),smoothstep(56.,145.,r));
	light += oxygen*(blue*(.33+.33*scattered+.33*shade)+.72*veil)*(1.-.55*gaps);
	light += vec3(.64,.163,.106)*drift*(1.-.61*gaps);
	light += vec3(.82,.411,.219)*lips*(.46+.58*scattered+.16*fibre);
	light += vec3(.617,.137,.091)*(silky+bow*.31*broken);
	float blush = glow(inner-171.-52.*gas.x,16.)*smoothstep(-171.,85.,v.y);
	light += vec3(.52,.102,.084)*blush*(.055+.43*scattered)*broken;
	light += vec3(.27,.58,.75)*glow(r,76.)*.23;
	density += .09+.17*glow(r,163.);
	extinction *= 1.-.27*glow(inner-139.,49.);
	cores += spark(p-vec2(511.,462.),icy,1.59,blur);
	cores += spark(p-vec2(874.,320.),amber,1.54,blur);
	cores += spark(p-vec2(268.,291.),pearl,1.27,blur);
#elif PLATE == 7
	// Wide field in Sagittarius. Two different dust lanes carve a
	// stellar river that dips behind the near bank and its bright stars.
	vec2 v = at_angle(p-vec2(463.,528.),vec2(.972,.236));
	vec2 q = v+gas.xy*129.+gas.z*35.;
	float lane = q.y+.0023*sq(q.x-41.)+.17*q.x-16.+46.*gas.z;
	float river = glow(lane,17.)*glow(q.x,163.);
	float wisps = fb(q*.007+tide*.042+11.)-.52;
	float rim = glow(lane+39.-97.*wisps,12.)*glow(q.x,155.)*glow(q.y,144.);
	float lagoon = halo2(q,vec2(194.,104.))*(.28+1.15*scattered);
	float flame = halo2(q+vec2(47.,36.),vec2(72.,38.));
	float wing = halo2(q-vec2(111.,-36.),vec2(122.,79.));
	vec3 red = vec3(.67,.105,.148)*lagoon + vec3(.71,.16,.179)*wing*(.64+2.14*wisps);
	red += vec3(1.,.504,.39)*(rim*.62+flame*.98)*(.92+.63*gas.x);
	float fine = glow(lane+25.+81.*gas.z,3.7)*glow(q.x,136.)*glow(q.y,79.);
	red += vec3(.79,.51,.36)*fine*scattered*.77;
	light += red*(1.-.94*river)*(1.-.63*smoothstep(.051,.187,wisps+.43*gas.z));

	// The Trifid's three illuminated faces are at different depths.
	// Blue light escapes between the narrow dark sutures.
	vec2 b = at_angle(p-vec2(1077.,267.),vec2(.84,-.543))+73.*gas.yx+28.*gas.z;
	float r = length(b*vec2(.91,1.08))+12.*gas.z;
	float ridge = fb(b*vec2(.016,.022)+gas.xy*.92+tide*.052)-.517;
	float slice = b.y-.37*abs(b.x)+47.*gas.x+23.*ridge;
	float stem = b.x-.41*b.y+42.*gas.z-32.*ridge;
	float split = min(abs(slice),abs(stem)+max(0.,b.y-3.));
	float twig = glow(stem+28.+.21*b.y-15.*gas.x,3.2)*glow(b.y+55.,39.);
	float dark = max(glow(split,6.4)*glow(r,94.),.89*twig);
	float west = halo2(b+vec2(49.,27.),vec2(53.,47.));
	float east = halo2(b-vec2(38.,-17.),vec2(65.,57.));
	float south = halo2(b-vec2(-12.,43.),vec2(74.,48.));
	float petals = (west*.91+east+south*.76)*(.33+.71*scattered);
	float seam = glow(slice+16.,5.7)*glow(r,77.)*glow(b.y,68.);
	float knot = halo2(b-vec2(12.,-14.),vec2(39.,27.));
	float reflex = halo2(b-vec2(85.,-69.),vec2(64.,77.));
	vec3 bloom = vec3(.78,.147,.201)*petals*(.79+1.36*ridge+.21*grit);
	bloom += vec3(.83,.347,.323)*(seam*.64+knot*.83)*scattered;
	bloom += vec3(.127,.314,.794)*reflex*(.56+.92*scattered);
	light += bloom*(1.-.96*dark);

	// A foreground dust rift occludes the denser plane of the Milky Way.
	float path = p.y+.39*p.x-684.+155.*gas.x+94.*wisps;
	float dust = fb(p*.0036+tide*.025+94.)-.518;
	float rift = glow(path+105.+429.*dust-61.*gas.z,57.);
	float bank = glow(path-49.+167.*gas.y,114.)*(.47+.67*scattered);
	float haze = glow(path+89.,244.)*max(.07,.78+2.37*dust+.44*gas.x);
	light += (vec3(.129,.089,.077)*haze+vec3(.057,.069,.121)*bank)*(1.-.93*rift);
	density += min(2.45,1.43*haze+.87*bank+.32*lagoon+.18*reflex);
	extinction *= (1.-.89*max(dark,river))*(1.-.81*rift);
	cores += spark(p-vec2(424.,482.),pearl,1.31,blur);
	cores += spark(p-vec2(530.,521.),icy,.97,blur);
	cores += spark(p-vec2(1084.,252.),pearl,.91,blur);
	cores += spark(p-vec2(1119.,177.),icy,1.11,blur);
	vec2 alignment=vec2(sin(.62+float(id)),cos(.92-float(id)));
	cores += spark(p-vec2(832.,425.)-alignment*6.,amber,1.61,blur);
	cores += spark(p-vec2(327.,754.)-alignment*11.,icy,1.47,blur);
#elif PLATE == 8
	// Intersecting wind bubbles around a compact group of young stars.
	// The exposed faces are brightest opposite the hot central cluster.
	vec2 q = at_angle(p-vec2(719.,342.),vec2(.973,-.23));
	vec2 v = q+196.*gas.xy+59.*gas.z;
	float r = length(v);
	float cavity = length(v*vec2(.91,1.12))-107.;
	float left = length((v+vec2(241.,43.))*vec2(.71,1.76))-48.;
	float base = length((v-vec2(57.,184.))*vec2(.56,1.68))-34.;
	float right = length((v-vec2(174.,-74.))*vec2(.81,1.52))-66.;
	float ring = length(v-vec2(256.,113.))-27.;
	float d = c_merge(c_merge(cavity,left,23.),c_merge(base,right,26.),37.);
	d = c_merge(d,ring,17.);
	float haze = halo2(q,vec2(446.,276.));
	float plume = fb(v*.015+gas.xy*1.26+tide*.045)-.518;
	d += 62.*plume;
	vec2 ray_pos = q + 66.*gas.yx + 13.*gas.z;
	vec2 radial = ray_pos / sqrt(dot(ray_pos,ray_pos)+2500.);
	float wind = fb(radial*5.3+q*.0048+1.17*gas.xy+tide*.021)-.515;
	d -= 49.*wind;
	float edge = glow(d,4.7)+.68*glow(d-21.+91.*plume,7.);
	float veils = glow(left-51.+129.*gas.y,6.)+glow(right-95.-87.*gas.x,13.);
	veils += glow(base-34.+83.*plume,8.)+glow(ring-74.+103.*gas.z,7.);
	float outside = smoothstep(-16.,18.,d);
	float webs = glow(plume+.43*gas.x,.037)*(.35+.65*outside);
	float dust = smoothstep(.033,.223,gas.y+.65*gas.z+.11*grit);
	float wall = glow(d-27.,41.)*(.14+1.02*scattered);
	float glowdust = wall*(.33+.52*outside)*(1.-.81*dust);
	vec3 warm = mix(vec3(.62,.19,.083),vec3(.71,.566,.38),smoothstep(-.19,.14,gas.x));
	light += haze*(warm*(glowdust+.23*webs+.29*veils*scattered)+vec3(.81,.71,.552)*edge*scattered*.47);
	light += vec3(.21,.167,.115)*outside*haze*(1.-dust)*scattered;
	float rays = max(0.,wind+.076)*smoothstep(48.,173.,r);
	light += vec3(.62,.43,.23)*rays*haze*(.46+.67*scattered);
	float cluster = halo2(q-vec2(22.,-8.),vec2(66.,55.));
	light += vec3(.173,.34,.61)*(cluster*.88+.094*haze);
	density += min(2.22,2.4*cluster+.73*glow(r,174.));
	extinction *= 1.-.82*haze*outside*dust;
	cores += spark(p-vec2(749.,329.),icy,1.55,blur);
	cores += spark(p-vec2(738.,308.),pearl,.87,blur);
	cores += spark(p-vec2(729.,337.),icy,1.15,blur);
	cores += spark(p-vec2(764.,308.),icy,.91,blur);
	cores += spark(p-vec2(692.,363.),icy,1.13,blur);
	cores += spark(p-vec2(634.,245.),amber,1.49,blur);
#elif PLATE == 9
	// Thin bipolar lobes. Each transparent surface is seen almost
	// edge-on at a different place on the two sides of the dust belt.
	vec2 q = at_angle(p-vec2(718.,442.),vec2(.86,-.51));
	float toward = smoothstep(-34.,24.,q.x);
	float x = sqrt(q.x*q.x+64.)*mix(.65,.91,toward);
	float y = q.y*.832+.00023*sq(q.x)-.057*q.x;
	vec2 v = vec2(x,y)+(43.+.288*x)*gas.xy;
	float r = length(v);
	float fan = fb(vec2(.008*q.x,.041*y)+1.24*gas.xy+tide*.046)-.52;
	float wake = fb(vec2(q.x*.011,y*.017)+1.47*gas.xy+1.38*fan-tide*.031)-.519;
	float bow = abs(v.y)-19.-.56*v.x+.00065*sq(v.x-53.)+51.*fan;
	float shell = length((v-vec2(144.,6.))*vec2(.743,1.03))-112.+45.*fan;
	float tips = length((v-vec2(181.,-23.))*vec2(.94,1.06))-81.;
	float jets = glow(bow+29.*gas.z,4.1)+.62*glow(bow-29.+25.*fan,3.4);
	float lace = glow(shell,4.6)+.66*glow(shell+28.-46.*gas.z,8.)+.37*glow(shell+57.+63.*fan,5.);
	float spur = glow(v.y+.265*v.x-71.-52.*gas.y,5.)*glow(q.x+238.,123.);
	float knot = glow(tips+68.*fan,5.)*glow(q.x-211.,114.);
	float span = (1.-smoothstep(175.,367.,x))*(.73+.26*toward);
	float mist = 1.-smoothstep(-16.,37.,bow);
	float core = glow(r,84.);
	float waist = glow(q.x-.287*q.y+64.*gas.z,14.)*glow(q.y,46.);
	float fine = max(.13,.75+.72*fan+1.51*gas.z+.54*grit);
	float pearl_rim = .79*jets+.71*lace+.65*spur+.68*knot;
	float line = glow(wake-.27*gas.z,.028)*glow(bow,53.);
	float violet = glow(shell-16.-33.*wake,36.)+glow(bow-13.,31.);
	vec3 wings = vec3(.73,.857,1.)*(pearl_rim*.82+line*.55)*fine;
	vec3 uv = mix(vec3(.413,.21,.663),vec3(.269,.357,.631),smoothstep(-.03,.27,gas.x+.42*fan));
	wings += uv*violet*(.31+.38*scattered)*smoothstep(42.,198.,x);
	wings += vec3(.923,.46,.181)*mist*core*(.89+1.84*gas.y+.47*grit);
	wings += vec3(1.,.751,.458)*glow(r,41.);
	wings += vec3(.93,.61,.35)*glow(fan,.047)*mist*glow(x-137.,81.)*.35;
	wings += vec3(.54,.22,.39)*mist*(.16+.49*wake);
	light += wings*span*(1.-.94*waist);
	light += vec3(.44,.26,.18)*glow(r,119.)*.12;
	density += .08+.36*halo2(q,vec2(493.,228.));
	extinction *= 1.-.78*waist;
	cores += spark(p-vec2(698.,455.),amber,.96,blur);
	cores += spark(p-vec2(1198.,274.),icy,1.43,blur);
#endif
}
