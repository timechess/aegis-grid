// Long exposures. Coordinates are in sensor pixels unless deprojected.
// Unresolved bulges have extended wings and a small bright cusp.
vec3 b_spheroid(vec2 p, vec2 scale, vec3 hue) {
	float r = length(p / scale);
	return hue * (1.38 * exp(-r) + .18 * exp(-.38*r)) + mix(hue, vec3(1.), .42) * glow(r, .34);
}

// A random variable for position, brightness and spectral type in one lookup.
vec4 b_sample(vec2 ij) {
	vec4 h = fract(ij.xyxy * vec4(.1031, .1030, .0973, .1099));
	h += dot(h, h.wzxy + 33.33);
	return fract((h.xxyz + h.yzzw) * h.zywx);
}

// The projected stars of a resolved cluster. The far and near populations
// have different luminosity functions, so a cluster thins out at its edge.
vec3 b_members(vec2 p, float pitch, float width, float heat, float t, float pixel) {
	vec2 cell = p / pitch;
	vec4 h = b_sample(floor(cell));
	vec2 d = (fract(cell) - .19 - .62*h.xy)*pitch;
	float z = dot(d, d);
	float bright = sq(h.z);
	float radius = width * (.73 + .32*bright);
	float size = max(.38*pixel,radius*mix(.28,1.,core_scale(pixel)));
	float f = z / sq(size);
	float psf = (min(2.1,pow(radius/size,1.43))*exp(-f) + .086*exp(-.132*z/sq(radius))) * (1.-smoothstep(.005, .036, z/sq(pitch)));
	vec3 hue = mix(vec3(.45,.64,1.), vec3(1.,.95,.92), smoothstep(heat-.38,heat+.26,h.w));
	hue = mix(hue, vec3(1.,.57,.28), smoothstep(.69+.22*heat,1.,h.w));
	// Resolve a sprinkling of separate lights even inside a globular cluster.
	float variable = (1.-smoothstep(.11,.21,h.y))*smoothstep(.23,.63,h.z);
	float flicker = mix(1.,.55+1.46*glint(t*.93,h.xw),variable);
	return hue * (psf * bright * (.19 + 1.62 * bright) * flicker);
}

// Tapered radial profiles with irregular blue associations on the arms.
// Used for the resolved disks in the deep field and behind the cluster.
vec3 b_spindle(vec2 p, float a, float b, float phase) {
	float r = length(p / vec2(a,b));
	if (r > 2.5) return vec3(0.);
	float polar = atan(p.y*a, p.x*b+.001);
	float grain = n(p*.31+phase)-.5;
	float lean = sin(phase);
	float turns = (8.55 + 1.35*lean) * (lean > 0. ? 1. : -1.);
	float thread = 2.*polar + turns*log(.32+r) + phase + grain*.94;
	thread += .34*sin(polar+phase) + .22*sin(r*8.+polar);
	float ribbons = sq(.5+.5*cos(thread));
	float disk = exp(-r*1.54) * (1.-smoothstep(1.08,1.71,r));
	float band = exp(-sq((p.y/b-.19+grain*.11)/.21));
	float dark = (.38+.4*cos(thread+1.14))*smoothstep(.19,.52,b/a);
	dark += band * (1.-smoothstep(.23,.47,b/a)) * .84;
	vec3 blue = mix(vec3(.35,.54,.84),vec3(.72,.65,.78),lean*.5+.5);
	vec3 cool = blue*(.88+2.13*ribbons)*(1.+.88*grain);
	cool += vec3(.88,.34,.47)*smoothstep(.23,.5,grain)*ribbons;
	vec3 body = mix(vec3(1.,.71,.53), cool, smoothstep(.12,.48,r));
	return (body*disk + vec3(1.92,1.68,1.26)*glow(length(p/vec2(1.,max(.62,b/a))),a*.12)) * (1. - .79*dark) * (1.-smoothstep(1.31,2.5,r));
}

// Small galaxies are resolved as ellipses, thin streaks, knots and disks.
// Each tilted layer samples an independent sky at a different angular scale.
vec3 b_faint(vec2 p, float pitch, float salt) {
	vec2 cell = p / pitch + salt;
	vec4 h = b_sample(floor(cell));
	vec2 xy = (fract(cell) - .191 - .618*h.xy)*pitch;
	float edge = 1. - smoothstep(.020,.036,dot(xy,xy)/sq(pitch));
	if (edge <= 0.) return vec3(0.);
	float angle = h.z * 3.141593;
	vec2 q = at_angle(xy, vec2(cos(angle),sin(angle)));
	float kind = hash(floor(cell)+49.47);
	float scale = .73 + pitch*(.018 + .062*sq(h.w));
	float ratio = .11 + .77*sq(fract(h.z*13.67));
	vec2 rad = vec2(scale,max(.71,scale*ratio));
	float d = length(q/rad);
	float e = length(q)/scale;
	vec3 hue = mix(vec3(.51,.71,1.),vec3(1.,.87,.69),smoothstep(.24,.62,kind));
	hue = mix(hue,vec3(1.,.42,.18),smoothstep(.6,.98,kind));
	float light = .58*exp(-d*1.1) + .48*exp(-d*d) + .64*glow(e,.213);
	if(kind < .39 && scale > 3.5) {
		float wave = 2.*atan(q.y, q.x*ratio+.0001)+(h.x<.5 ? -8. : 9.)*log(.31+d)+angle;
		light *= 1.+.43*cos(wave)*smoothstep(.31,.78,d);
		hue = mix(vec3(1.,.87,.65),hue,smoothstep(.0,.72,e));
	}
	return hue * light * edge * (.18+1.05*sq(fract(9.173*kind)));
}

// The smallest background galaxies lose structure in the telescope aperture.
vec3 b_dwarfs(vec2 p, float pitch, float seed) {
	vec2 cell = p/pitch+seed;
	vec4 h = b_sample(floor(cell));
	vec2 xy = (fract(cell)-.183-.634*h.xy)*pitch;
	float edge = 1.-smoothstep(.016,.032,dot(xy,xy)/sq(pitch));
	if (edge <= 0.) return vec3(0.);
	vec2 q = at_angle(xy,vec2(cos(h.z*3.142),sin(h.z*3.142)));
	float radius = .86+pitch*(.009+.042*sq(h.w));
	float ratio = .29+.66*fract(13.67*h.z);
	float r = length(q/vec2(radius,.63+radius*ratio));
	float hue = hash(floor(cell)-31.4);
	vec3 c = mix(vec3(.51,.73,1.),vec3(1.,.853,.681),smoothstep(.27,.63,hue));
	c = mix(c,vec3(.96,.53,.29),smoothstep(.57,.85,hue));
	return c*(.71*exp(-r)+.74*glow(r,.47))*edge*(.17+.82*fract(3.97*hue));
}

// Bright, individually resolved suns, including a broad weak lens halo.
// Only the few foremost cores have enough contrast to diffract.
vec3 b_beacon(vec2 p, vec3 hue, float mag, float blur) {
	float r = length(p);
	float k = max(.0,mag-.9);
	float rays = (glow(p.x,.54)+glow(p.y,.54))*exp(-r/(28.*mag));
	return spark(p,hue,mag,blur) + hue*k*(.14*glow(r,23.*mag)+.27*rays)/(1.+blur);
}

void sky_plate(int id, vec2 p, float t, float blur, float pixel, inout vec3 light, inout float density, inout float extinction, inout vec3 cores) {
	float seed = 11.63*float(id);
	// Resolve cluster members at stable pixel positions.
	vec2 s = p + vec2(3.6*sin(.76+seed), 2.7*cos(.86-seed));
	float mottling = fb(s*.018 + seed)-.515;
	float grain = n(s*.72+seed)-.5;
	float fil = fb(s*.088 + 1.62*mottling - seed)-.515;
	float clots = clamp(.89+2.86*mottling+2.*fil+.5*grain,.11,2.26);
	float sparks = smoothstep(.18,.47,fil + .72*mottling + .29*grain);
	vec3 pearl = vec3(1.,.852,.691);
	vec3 ice = vec3(.52,.716,1.);
	vec3 rose = vec3(1.,.334,.47);

#if PLATE == 0
	// M31. Dust absorbs the near half of the bulge. The outer rings
	// have displaced centres, a warped disk and broken knots.
	vec2 q = at_angle(s-vec2(769.,433.),vec2(.899,-.438));
	float bend = .000078*q.x*q.x*sign(q.x);
	vec2 plane = vec2(q.x,(q.y-bend)/.284);
	float r = length(plane);
	float a = atan(plane.y,plane.x+.0001);
	float side = smoothstep(-38.,45.,q.y);
	float wave = fb(vec2(q.x*.013, q.y*.055)+23.4)-.512;
	float bank = length(plane-vec2(33.,-9.)) + 21.*sin(2.*a+.26) + 15.*cos(a+.66);
	bank += 42.*wave + 28.*mottling + 13.*fil;
	float outer = 1.-smoothstep(389.,744.,r + 69.*mottling);
	float tissue = .52 + .94*wave + .64*mottling + .34*fil;
	float shade = glow(bank-284.,17.)+.77*glow(bank-405.,24.);
	shade += .62*glow(bank-214.-36.*sin(a),12.)+.54*glow(bank-509.+39.*sin(a*3.),18.);
	shade += .43*glow(bank-339.+17.*sin(a+.49),8.);
	float thread = 2.*a - 11.*log(1.+r*.004) + .82*wave;
	float filaments = pow(.5+.5*cos(thread+1.52*mottling+fil),6.);
	shade += (.23+.30*wave)*filaments*smoothstep(59.,172.,r);
	shade *= .87+.19*cos(a*6.+bank*.022)+.42*mottling;
	float tau = shade*outer*(.22+1.48*side)*clamp(.87+1.53*wave+fil,.21,1.72);
	vec3 veil = exp(-tau*vec3(.78,1.02,1.25));
	float halo = length(q*vec2(.75,1.1));
	float warm = .53*exp(-halo/82.) + .96*exp(-halo/23.) + 1.51*glow(halo,8.);
	vec3 bulge = pearl*warm + vec3(.18,.166,.168)*exp(-halo/174.);
	float arm = glow(bank-321.,43.)+.93*glow(bank-445.,32.)+.68*glow(bank-546.,39.);
	arm *= smoothstep(118.,276.,r)*outer;
	float disk = exp(-r*.0034)*outer;
	vec3 blend = mix(pearl,vec3(.57,.69,1.),smoothstep(102.,520.,r));
	vec3 sheet = blend*(disk*(.54+.33*tissue)) + ice*arm*(.067+.157*clots);
	sheet += (ice + .63*rose)*arm*sparks*.52;
	sheet += vec3(.11,.16,.24)*filaments*arm*clots;
	sheet += .03*pearl*(grain+wave)*disk;
	light += (bulge+sheet)*veil*(1.+grain*.17+.075*fil);
	light += b_spheroid(at_angle(s-vec2(470.,294.),vec2(.69,-.724)),vec2(24.,11.),pearl)*.47;
	light += b_spheroid(s-vec2(946.,526.),vec2(9.,11.),pearl)*.87;
	density += outer*(.26+arm*.88)*clots;
	extinction *= exp(-tau*.83);
	cores += spark(p-vec2(294.,453.),vec3(.57,.74,1.),1.16,blur);
#elif PLATE == 1
	// M51. Two arms have different pitch histories. Intermittent
	// star formation outlines the outside of each narrow dust lane.
	vec2 q = at_angle(s-vec2(641.,424.),vec2(.948,-.319));
	q.y *= 1.218;
	float drift = fb(q*.009+vec2(37.,5.))-.51;
	float grit = fb(s*.038+vec2(fil,mottling)*.6)-.51;
	float r = length(q);
	float a = atan(q.y,q.x+.001);
	float lens = r+21.*drift+16.*mottling+5.7*grit;
	float reach = max(lens,1.);
	float first = a-5.08*log((reach+108.)/525.)-.161*sin(.026*r-3.61)+.031;
	float second = a-4.71*log((reach+83.)/500.)-2.76-.29*cos(r*.025+1.17);
	first += .127*sin(a*3.+r*.024)+.41*drift;
	second += .117*cos(a*2.-.012*r)-.65*drift;
	float d1 = (r+106.)*.189*sin(first)+5.*grit;
	float d2 = (r+83.)*.203*sin(second)+4.*fil;
	float start = smoothstep(37.,93.,r);
	float cap1 = start*smoothstep(-.08,.59,cos(first))*(1.-smoothstep(325.,474.,reach));
	float cap2 = start*smoothstep(.06,.65,cos(second))*(1.-smoothstep(230.,369.,reach));
	float gap1 = smoothstep(-.24,.22,drift+.217*sin(.051*r-.31)+.31*mottling);
	float gap2 = smoothstep(-.29,.16,drift+.168*cos(.061*r+.31)-.57*grit);
	float w1 = 17.+r*.019+12.8*mottling;
	float w2 = 16.+r*.02+11.1*drift;
	float ridge = cap1*glow(d1,w1)*(.32+gap1);
	ridge += cap2*glow(d2,w2)*(.25+gap2);
	float spur = cap1*glow(d1+39.+21.*sin(r*.023),12.)*(1.19-gap1);
	spur += cap2*glow(d2-48.-27.*sin(a+.8),14.)*(.3+gap2);
	spur += cap2*glow(d2+31.+24.*sin(a+.26),11.)*(1.-gap2);
	spur += cap1*glow(d1-65.+34.*cos(r*.014),11.)*(.91+.42*gap1);
	float dust = cap1*(.08+.67*gap1)*(glow(d1-15.,3.)+.64*glow(d1-27.+11.*drift,2.2));
	dust += cap2*(.14+.73*gap2)*(glow(d2-13.+3.*grit,3.3)+.51*glow(d2-22.+11.*sin(r*.051),2.7));
	dust += .21*cap1*glow(d1+27.+19.*drift,6.);
	float tau = dust*clamp(.94+2.16*grit+1.87*fil+.91*drift,.14,1.81);
	float disk = glow(r,196.)*(1.-smoothstep(219.,404.,r+49.*drift));
	float dots = max(.02,.82+2.04*grit+1.22*mottling+.65*grain);
	float formation = (.91*ridge+.53*spur)*dots*glow(r,341.);
	vec3 stars = mix(vec3(.89,.819,.741),vec3(.501,.704,1.),smoothstep(57.,178.,r));
	vec3 body = stars*(disk*(.29+.31*mottling+.19*fil)+.99*formation);
	body += b_spheroid(q,vec2(32.,26.),pearl)*.95;
	float knots = max(.0,.46+2.37*(n(s*.097+5.)-.5)+2.43*fil);
	float pink = min(1.56,knots*knots)*smoothstep(.0,.31,grit+.39*fil-.32*drift);
	body += vec3(1.,.231,.335)*pink*formation*.67;
	body += b_members(s,4.38,.57,.77,t,pixel)*formation*1.07;
	vec2 comp = at_angle(s-vec2(1047.,275.),vec2(.884,.467));
	vec3 satellite = b_spheroid(comp,vec2(34.,23.),vec3(1.,.82,.611));
	float tidal = comp.y+.0027*sq(comp.x+29.)+6.5*mottling+19.*drift;
	satellite += pearl*halo2(vec2(comp.x+8.,tidal),vec2(126.,51.))*(.12+.16*grit);
	float ribbon = q.y+29.-1.14*(q.x-429.)+.0064*sq(q.x-429.)+21.*mottling+8.*fil;
	float veil = glow(ribbon,7.)*glow(q.x-401.,53.);
	satellite *= exp(-veil*1.16);
	light += (body+satellite)*exp(-tau*vec3(.93,1.09,1.31))*(1.+grain*.21);
	light += ice*veil*dots*.083;
	density += 1.35*formation+.38*disk;
	extinction *= exp(-tau*.79);
#elif PLATE == 2
	// M104. A luminous old spheroid sits behind a near-edge-on,
	// optically thick disk. Its lower rim is seen below the dust.
	vec2 q = at_angle(s-vec2(724.,341.),vec2(.988,.154));
	float chord = sqrt(max(0.,1.-sq(q.x/457.)));
	float front = q.y-45.*chord;
	float ripple = fb(q*vec2(.024,.156)+7.)-.515;
	float edge = 1.-smoothstep(397.,472.,abs(q.x)+13.*mottling);
	float r = length(q*vec2(.76,1.14));
	float disk = length(q*vec2(1.,9.56));
	float fuzz = .97+.09*grain+.08*fil;
	vec3 body = vec3(1.,.915,.783)*(.59*exp(-r/114.)+.95*exp(-r/52.)+1.83*glow(r,10.));
	body += vec3(.76,.81,.94)*.148*exp(-r/179.);
	float mid = edge*exp(-sq(q.y/(13.+chord*34.)));
	body += pearl*.42*mid + vec3(.91,.88,.82)*.155*glow(disk-368.,54.)*edge;
	body += pearl*.23*glow(q.y,6.+3.*chord)*edge;
	float f = front + ripple*5. + 2.9*fil + 4.1*mottling;
	float tau = 2.05*glow(f,5.+6.*chord) + .83*glow(f+11.*chord,4.1);
	tau += .53*glow(f+23.*chord,1.6+2.3*chord);
	tau *= edge*clamp(1.+ripple*.98+.59*fil,.48,1.36);
	light += body*exp(-tau*vec3(.77,1.,1.22))*fuzz;
	light += vec3(.106,.102,.106)*glow(f-13.,3.)*edge*(.66+.38*clots);
	density += mid*.34;
	extinction *= exp(-tau*.95);
	light += b_faint(s,193.,2.43)*.34*(1.-mid)*exp(-tau);
	cores += spark(p-vec2(390.,625.),vec3(1.,.648,.422),1.1,blur);
	cores += spark(p-vec2(1387.,197.),ice,.97,blur);
#elif PLATE == 3
	// NGC 4038/9. The two disrupted stellar disks are elongated in
	// different directions. Stars in the tidal tails dilute outwards.
	vec2 q = s - vec2(788.,383.);
	float bend = fb(s*.007 + 77.)-.51;
	float filament = fb(s*vec2(.013,.052)+bend)-.51;
	// A short returning hook and an escaping, much longer tidal fan.
	vec2 arc = at_angle(q-vec2(173.,-22.),vec2(.994,.109));
	arc.x *= .827;
	float u = mod(atan(arc.y,arc.x+.001)+3.59,6.2831853);
	float v = (q.y-43.)/424.;
	float upper = length(arc) - 85. - 34.*u - 8.4*sin(u*2.13);
	float lower = (q.x + 53. + 42.*v + 593.*v*v)*inversesqrt(1.+sq(.099+2.79*v));
	upper += 13.*mottling + 12.*bend;
	lower += 9.*filament + 16.*bend;
	float span1 = smoothstep(.0,.48,u)*(1.-smoothstep(2.31,4.21,u));
	float span2 = smoothstep(-.18,.01,v)*(1.-smoothstep(.64,1.12,v));
	float tail1 = (glow(upper,12.+6.*abs(u-.85))+.45*glow(upper+9.+5.*u,7.))*span1;
	float tail2 = (glow(lower,12.+16.*abs(v-.16))+.62*glow(lower-21.*v,5.3))*span2;
	float knots = clamp(.86+1.39*filament+1.36*fil+1.12*grain,.11,1.86);
	float stream = (.88*tail1+.73*tail2)*knots;
	float dust = .32 + .85*clots;
	vec2 warp = vec2(mottling, bend+fil*.47) * 43.;
	vec2 a = at_angle(q-vec2(39.,-49.), vec2(.897,.442));
	vec2 b = at_angle(q-vec2(-49.,51.), vec2(.871,-.491));
	float h1 = length((a+warp)/vec2(118.,71.));
	float h2 = length((b-warp*.57)/vec2(82.,56.));
	float burst = glow(h1-.90,.236) * (1.-smoothstep(.37,1.11,a.y/85.));
	burst += glow(h2-.87,.319)*(.39+.72*smoothstep(-80.,16.,b.x));
	float bridge = halo2(q+warp*.71,vec2(83.,91.));
	float lanes = smoothstep(-.10,.28,mottling+.67*fil+.38*bend);
	float cleft = glow(q.x-.61*q.y-13.+87.*bend+36.*fil,19.)*bridge;
	float tau = (1.19*lanes+.15)*(burst+.64*bridge)+1.15*cleft;
	vec3 body = b_spheroid(a,vec2(43.,26.),pearl)*.78;
	body += b_spheroid(b,vec2(34.,18.),vec3(1.,.74,.51))*.95;
	body += ice*(.28*burst*dust+.14*bridge) + pearl*.25*bridge;
	light += body*exp(-tau*vec3(.83,1.,1.32))*(1.+.44*grain);
	float young = fb(s*.053+4.)-.51;
	float nursery = max(0.,.27+1.02*fil+1.27*young+.39*grain);
	float spray = (burst+.52*bridge)*exp(-tau*.68);
	light += (ice*.41+rose*.145)*nursery*spray;
	light += rose*.37*pow(nursery,2.36)*spray;
	light += b_members(s,4.33,.57,.83,t,pixel)*spray*nursery*1.25;
	light += ice*(.19*stream+.069*burst*knots)+pearl*.045*glow(h1,.91);
	density += stream*1.19+(burst+bridge)*1.27*clots;
	extinction *= exp(-tau*.68);
	cores += spark(p-vec2(470.,395.),ice,1.03,blur);
#elif PLATE == 4
	// Magellanic Clouds. Several offset concentrations and a lopsided
	// stellar bar make a loose island. The smaller cloud has a wing.
	vec2 q = at_angle(s-vec2(557.,495.),vec2(.912,-.41))*.86;
	vec2 h = at_angle(s-vec2(1224.,226.),vec2(.786,.618))*.91;
	float wander = fb(s*.008+26.)-.51;
	float g = fb(s*.027+vec2(wander,mottling)*1.3)-.51;
	vec2 warp = vec2(wander+g*.31,mottling+.46*fil);
	vec2 a = q+warp*94.;
	vec2 b = h+warp*74.;
	float bar = halo2(a+vec2(6.,-31.),vec2(168.,36.));
	float oval = halo2(a-vec2(19.,41.),vec2(201.,131.));
	float curl = a.y-121.+.0035*sq(a.x-24.);
	float plume = glow(curl,37.)*glow(a.x-61.,113.);
	float head = halo2(a-vec2(154.,13.),vec2(63.,71.));
	float notch = halo2(a-vec2(16.,64.),vec2(94.,47.));
	float small = halo2(b+vec2(-4.,12.),vec2(114.,45.));
	small += .57*halo2(b-vec2(-43.,33.),vec2(42.,52.));
	small += .26*halo2(b+vec2(97.,-86.),vec2(77.,41.));
	float island = bar*1.32+oval*.66+plume*.48+head*.93-.43*notch;
	float dust = smoothstep(.01,.30,g+.61*fil-.76*mottling);
	float stars = max(.05,.91+1.56*mottling+1.41*fil+1.84*g+.63*grain);
	float body = (island+small*1.29)*stars*(1.-.39*dust);
	float hot = smoothstep(.067,.34,g+.48*fil)*(.81*head+plume+.35*small);
	hot += halo2(a-vec2(151.,-12.),vec2(31.,27.))*clots;
	light += mix(vec3(.50,.67,1.),vec3(.89,.88,.86),bar*.84) * body*.208;
	light += vec3(.61,.72,.97)*.043*(oval+small+plume);
	light += rose*hot*(.115+.38*sparks);
	light += b_members(s,4.36,.55,.71,t,pixel)*body*1.69;
	light += b_members(s.yx,2.77,.47,.73,t,pixel)*body*1.31;
	light += b_members(at_angle(s,vec2(.6,.8)),8.73,.82,.77,t,pixel)*body*1.5;
	density += clamp(body*1.24+.21*oval+.20*small,.0,2.5);
	extinction *= exp(-dust*oval*.53);
	cores += spark(p-vec2(730.,462.),ice,1.07,blur);
	cores += spark(p-vec2(1071.,288.),pearl,.92,blur);
#elif PLATE == 5
	// HUDF. A resolved oblique spiral, a few loose galaxies in
	// the middle distance and much fainter red specks farther back.
	vec2 a = at_angle(s,vec2(.894,.448));
	vec2 b = at_angle(s,vec2(-.385,.923));
	float pocket = clamp(.66+.85*(fb(s*.004+79.)-.51)+mottling,.08,1.);
	light += b_dwarfs(s,73.,8.3)*.68;
	light += b_dwarfs(a,129.,17.22)*pocket*1.31;
	light += b_dwarfs(b,232.,24.71)*pocket*1.21;
	light += b_faint(a.yx,273.,8.32)*pocket*.53;
	vec3 resolved = b_spindle(at_angle(s-vec2(1122.,201.),vec2(.594,.804)),43.,15.,19.35)*.79;
	resolved += b_spindle(at_angle(s-vec2(1539.,357.),vec2(.941,.337)),22.,17.,42.73)*.58;
	resolved += b_spindle(at_angle(s-vec2(267.,798.),vec2(.867,-.498)),25.,11.,7.27)*.68;
	resolved += b_spheroid(at_angle(s-vec2(924.,510.),vec2(.834,-.552)),vec2(16.,9.),vec3(1.,.72,.42))*.81;
	resolved += b_spheroid(s-vec2(871.,501.),vec2(6.,7.),pearl)*.72;
	resolved += b_spheroid(s-vec2(274.,154.),vec2(10.,7.),pearl)*.86;
	resolved += b_spheroid(at_angle(s-vec2(282.,630.),vec2(.316,.949)),vec2(14.,10.),vec3(1.,.69,.35))*.86;
	light *= exp(-resolved.r*1.19);
	light += resolved*(1.+grain*.29+.29*fil);
	// An older bar crosses the center. Several dim arms break away
	// from its ends at different angles.
	vec2 q = at_angle(s-vec2(575.,351.),vec2(.859,.512));
	vec2 plane = q*vec2(.92,1.59);
	float r = length(plane);
	float angle = atan(plane.y,plane.x+.001);
	float f = fb(q*.063+29.)-.51;
	float turn = angle + 3.81*log((r+47.)/137.)+.54*f+.58*mottling;
	turn += .213*sin(angle*2.+.028*r)+.17*cos(r*.042);
	float outer = (1.-smoothstep(126.,224.,r+25.*mottling))*smoothstep(15.,51.,r);
	float arm1 = sq(.5+.5*cos(turn*2.));
	float arm2 = sq(.5+.5*sin(3.*turn-.023*r+1.41*mottling+.65*f));
	float bright = max(.1,.79+1.51*f+1.77*mottling+.64*grain);
	float dust = outer*smoothstep(.58,.98,cos(2.*turn+.83+fil))*(.73+f);
	float body = glow(r,83.)*outer*bright*(arm1+.55*arm2);
	vec3 spiral = vec3(.53,.716,1.)*body*1.32;
	spiral += vec3(.86,.78,.76)*glow(r,69.)*.27*(1.-smoothstep(137.,254.,r));
	spiral += vec3(.92,.36,.48)*sparks*body*.73;
	spiral += b_spheroid(at_angle(plane,vec2(.566,-.824)),vec2(34.,14.),pearl);
	light += spiral*exp(-dust*vec3(.81,1.04,1.37))*(1.+grain*.23);
	light += b_members(s,5.28,.62,.66,t,pixel)*body*.69;
	extinction *= .44;
	cores += spark(p-vec2(788.,208.),ice,.91,blur);
#elif PLATE == 6
	// M87. A warm central cusp emerges from a softly textured cool
	// envelope. The jet is visible only in discrete shocks and wisps.
	vec2 q = s-vec2(967.,389.);
	vec2 sphere = at_angle(q,vec2(.834,-.551))*vec2(.804,1.09);
	float r = length(sphere);
	float drift = fb(s*.008+31.)-.51;
	float m = max(0.,r+44.*drift+11.*mottling);
	float halo = exp(-m/154.);
	float body = .41*halo+.76*exp(-r/69.)+.91*exp(-r/21.);
	vec3 warmth = mix(vec3(1.,.812,.613),vec3(.709,.781,.894),smoothstep(31.,248.,r+65.*drift));
	float dust = .8+.22*clots+.16*grain;
	light += warmth*body*dust + vec3(.761,.86,1.)*2.71*glow(r,4.6);
	light += b_members(s,12.78,.85,.285,t,pixel)*halo*2.31;
	light += b_members(s.yx,22.6,1.13,.66,t,pixel)*halo*1.69;
	density += halo*1.27;
	vec2 jet = at_angle(q,vec2(-.922,-.387));
	float x = jet.x;
	float size = clamp(x/409.,0.,1.);
	float tide = .117*local_time(t,.25);
	float crosswind = fb(jet*vec2(.018,.093)+23.)-.51;
	float y = jet.y + size*(6.2*drift+3.1*mottling+3.6*crosswind);
	y += 18.*smoothstep(301.,445.,x);
	float knot = .83*glow(x-51.,6.5)+.49*glow(x-85.,3.4)+.82*glow(x-142.,10.);
	knot += .65*glow(x-199.,9.7)+1.43*glow(x-248.,6.1)+1.17*glow(x-265.,10.);
	knot += .73*glow(x-309.,5.61)+.52*glow(x-321.,12.)+.43*glow(x-378.,26.);
	float fine = .94+size*1.48;
	float spin = sin(.065*x-tide*.28)*size;
	float f1 = glow(y-4.3*spin,fine);
	float f2 = glow(y+8.1*size+3.1*spin-3.9*mottling,fine*.89);
	float f3 = glow(y-11.*size+5.4*crosswind,fine*1.17);
	float spray = glow(y,5.4+14.2*size);
	float fade = smoothstep(-6.,23.,x)*(1.-smoothstep(317.,429.,x));
	float grainjet = clamp(.84+.67*fil+1.31*crosswind+.54*grain+.061*sin(tide-.041*x),.11,1.81);
	vec3 beam = vec3(.423,.756,1.)*(.91*f1+.54*f2+.49*f3)*knot*1.33;
	float blue = glow(x-235.,58.)+.48*glow(x-140.,30.)+.53*glow(x-351.,39.);
	beam += vec3(.193,.47,1.)*(.44*spray*(.21+blue)+.081*(f1+f3));
	float mist = y-size*(13.+22.*sin(x*.016)+17.*drift+21.*mottling);
	beam += vec3(.33,.61,1.)*glow(mist,10.+26.*size)*blue*(.17+.19*crosswind+.19*mottling);
	light += beam*fade*grainjet;
	light += b_spheroid(at_angle(s-vec2(474.,519.),vec2(.489,-.872)),vec2(19.,11.),pearl)*.62;
	light += b_spheroid(s-vec2(439.,561.),vec2(8.,7.),pearl)*.51;
	light += b_dwarfs(s,243.,12.93)*.47*(1.-smoothstep(.11,.42,halo));
	cores += spark(q,vec3(.75,.89,1.),1.31,blur);
#elif PLATE == 7
	// Omega Centauri. An unresolved cusp is seen through layers of
	// individual stars. Blue stragglers punctuate the warmer stars.
	vec2 q = at_angle(s-vec2(645.,414.),vec2(.951,-.309));
	float r = length(q*vec2(.91,1.094));
	float f = max(0.,inversesqrt(1.+sq(r/103.))-.145);
	float power = 1.36*f*f;
	float outskirts = pow(f,1.13);
	float center = power*(1.+.23*fil+.21*grain);
	vec2 a = at_angle(s,vec2(.57,.822));
	vec2 b = at_angle(s,vec2(-.924,.383));
	vec2 c = at_angle(s,vec2(.309,.951));
	vec3 fine = b_members(s,2.51,.42,.52,t,pixel) + b_members(a,3.26,.53,.53,t,pixel);
	fine += b_members(b,4.13,.68,.57,t,pixel)*1.87;
	vec3 stars = b_members(c,5.62,.72,.54,t,pixel)*2.49;
	stars += b_members(s+16.19,8.51,.98,.31,t,pixel)*3.2;
	stars += b_members(a+42.,15.36,1.32,.42,t,pixel)*3.61;
	stars += b_members(c.yx+74.,31.18,1.76,.52,t,pixel)*3.01;
	vec3 hue = mix(vec3(.916,.946,1.),vec3(1.,.815,.642),smoothstep(17.,136.,r));
	light += (hue*.72+fine*3.24)*center;
	light += stars*1.79*outskirts + pearl*.091*outskirts;
	light += vec3(.89,.937,1.)*glow(r,45.)*(.83+.49*grain+.29*mottling);
	density += 2.16*outskirts;
	vec2 d = s-vec2(645.,414.);
	cores += b_beacon(d-vec2(83.,-64.),vec3(.56,.78,1.),1.51,blur);
	cores += b_beacon(d-vec2(-141.,23.),vec3(1.,.542,.208),1.63,blur);
	cores += b_beacon(d-vec2(-81.,-91.),vec3(.43,.72,1.),1.36,blur);
	cores += b_beacon(d-vec2(98.,135.),vec3(1.,.71,.418),1.28,blur);
	cores += b_beacon(d-vec2(167.,79.),vec3(.483,.701,1.),1.67,blur);
	cores += b_beacon(d-vec2(-45.,139.),ice,1.39,blur);
	cores += b_beacon(d-vec2(-191.,-96.),pearl,1.14,blur);
	cores += b_beacon(d-vec2(234.,-162.),vec3(1.,.664,.328),1.11,blur);
	cores += b_beacon(p-vec2(322.,595.),vec3(.43,.665,1.),1.86,blur);
#elif PLATE == 8
	// h & chi Persei. A loose, brilliant hook of foreground stars
	// overlaps the first group. The second group is smaller and bluer.
	vec2 l = at_angle(s-vec2(503.,477.),vec2(.83,.558));
	vec2 r = at_angle(s-vec2(966.,245.),vec2(.416,-.909));
	float knot1 = halo2(l,vec2(116.,107.))+.78*halo2(l+vec2(97.,-51.),vec2(64.,55.));
	float knot2 = halo2(r,vec2(98.,64.))+.57*halo2(r-vec2(47.,43.),vec2(43.,39.));
	float chain1 = glow(l.y-53.*sin(.022*l.x),22.)*glow(l.x,111.);
	float chain2 = glow(r.y-28.*sin(.031*r.x)-19.,25.)*glow(r.x,92.);
	vec2 path = at_angle(s-vec2(725.,362.),vec2(.892,-.451));
	float together = .53*halo2(path,vec2(407.,101.));
	float cloth = 1.0+1.24*mottling+.64*fil;
	float loose = (knot1*1.26+knot2*.84+together)*cloth;
	float bright = 1.31*chain1+.59*chain2+1.04*knot1+.62*knot2;
	vec2 a = at_angle(s,vec2(.57,.822));
	vec2 b = at_angle(s,vec2(-.924,.383));
	light += ice*(.071*loose+.067*bright);
	light += b_members(a,8.36,.81,.79,t,pixel)*loose*1.38;
	light += b_members(b,14.61,1.13,.91,t,pixel)*loose*2.97;
	light += b_members(s,22.74,1.58,.92,t,pixel)*bright*3.69;
	light += b_members(b.yx,44.19,1.89,.88,t,pixel)*bright*3.71;
	density += .86*loose+.59*bright;
	vec3 azure = vec3(.306,.557,1.);
	vec3 copper = vec3(1.,.454,.153);
	cores += b_beacon(s-vec2(381.,430.),azure,1.39,blur);
	cores += b_beacon(s-vec2(428.,391.),ice,1.14,blur);
	cores += b_beacon(s-vec2(478.,417.),azure,1.89,blur);
	cores += b_beacon(s-vec2(516.,493.),vec3(.55,.74,1.),1.32,blur);
	cores += b_beacon(s-vec2(532.,541.),ice,1.47,blur);
	cores += b_beacon(s-vec2(581.,570.),azure,1.21,blur);
	cores += b_beacon(s-vec2(391.,571.),copper,1.47,blur);
	cores += b_beacon(s-vec2(635.,432.),pearl,1.05,blur);
	cores += b_beacon(s-vec2(873.,271.),copper,1.22,blur);
	cores += b_beacon(s-vec2(947.,308.),ice,1.46,blur);
	cores += b_beacon(s-vec2(961.,268.),azure,1.12,blur);
	cores += b_beacon(s-vec2(977.,226.),ice,1.25,blur);
	cores += b_beacon(s-vec2(1025.,219.),azure,1.37,blur);
	cores += b_beacon(s-vec2(1094.,323.),copper,1.09,blur);
	cores += b_beacon(p-vec2(798.,489.),vec3(1.,.612,.277),1.86,blur);
#elif PLATE == 9
	// Abell 370. A chain of foreground ellipticals traces a mass
	// concentration. Only a few distant sources are close enough
	// to the caustic to produce visibly elongated images.
	vec2 q = at_angle(s-vec2(704.,388.),vec2(.94,-.341));
	vec2 a = q + vec2(71.,39.);
	vec2 b = q - vec2(113.,41.);
	vec2 c = q - vec2(232.,-88.);
	vec2 d = q - vec2(-297.,-26.);
	vec2 src = q*vec2(.886,1.107)
		- 89.*a*inversesqrt(dot(a,a)+729.)
		- 62.*b*inversesqrt(dot(b,b)+529.)
		- 9.*c*inversesqrt(dot(c,c)+119.)
		- 11.*d*inversesqrt(dot(d,d)+62.);
	vec2 g = at_angle(src-vec2(-13.,26.),vec2(.359,.933));
	vec2 h = at_angle(src-vec2(-22.,-38.),vec2(.818,-.575));
	float knots = n(src*.44+27.);
	vec3 background = b_spindle(g,11.,4.8,8.39)*.69;
	background += b_spindle(h,6.,3.1,3.81)*.63;
	background += vec3(.24,.52,.93)*halo2(h-vec2(-2.,1.4),vec2(5.6,3.1))*.43;
	background += vec3(.29,.601,1.)*halo2(g-vec2(6.,0.),vec2(11.,3.4))*.65;
	background *= .47+knots;
	background += b_dwarfs(src,117.,1.76)*.83+b_dwarfs(src.yx,181.,2.77)*.71;
	background += b_dwarfs(s,69.,11.04)*.54;
	float group = halo2(q,vec2(550.,214.));
	vec3 old = vec3(1.,.699,.399);
	vec3 warm = vec3(1.,.804,.582);
	vec3 cluster = b_spheroid(at_angle(a,vec2(.716,.698)),vec2(39.,21.),warm);
	cluster += b_spheroid(at_angle(b,vec2(.889,.458)),vec2(26.,20.),old)*1.16;
	cluster += b_spheroid(c,vec2(16.,19.),old)*.81;
	cluster += b_spheroid(d,vec2(27.,16.),warm)*.74;
	cluster += b_spheroid(q-vec2(125.,137.),vec2(7.,12.),warm)*.72;
	cluster += b_spheroid(q-vec2(-341.,83.),vec2(11.,9.),old)*.87;
	cluster += b_spheroid(q-vec2(374.,54.),vec2(18.,10.),pearl)*.68;
	cluster += b_spheroid(q-vec2(-148.,-182.),vec2(11.,13.),old)*.79;
	cluster += b_spheroid(q-vec2(-43.,92.),vec2(17.,8.),warm)*.62;
	cluster += b_spheroid(q-vec2(-427.,23.),vec2(13.,8.),pearl)*.72;
	cluster += b_spheroid(q-vec2(409.,-35.),vec2(8.,11.),old)*.86;
	cluster += b_dwarfs(q,122.,.83)*warm*1.87*group;
	cluster += b_dwarfs(q.yx,188.,57.39)*old*1.71*group;
	cluster += b_faint(s,237.,34.2)*warm*1.49*group;
	cluster += b_dwarfs(s.yx,86.,8.46)*warm*1.47*group;
	light += background*(1.+grain*.32)*exp(-cluster.r*.91)+cluster*(1.+grain*.18);
	extinction *= .54;
	cores += spark(p-vec2(339.,265.),vec3(.51,.74,1.),1.37,blur);
#endif
}
