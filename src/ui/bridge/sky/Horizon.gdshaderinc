// 在轨望向远方的天象。长度以设计视口像素为单位。
// 只合成天光，地球、相机响应和近星由外层处理。
// 横穿银盘的冷尘沿大尺度气体分布成团，细脉在内部再次分叉。
void d_milky(vec2 q,float t,float heat,float rift,inout vec3 light,inout float density,inout float extinction) {
	vec2 uv=q*vec2(.0052,.008);
	float f=fb(uv+.3);
	float g=fb(uv*2.4+vec2(f,1.-f)*2.7);
	float h=fb(uv*6.6+g*2.+vec2(f*1.9,2.));
	float ink=fb(uv*13.9+vec2(g,h)*2.1);
	float cloud=clamp(.41+1.24*(f-.48)+.94*(g-.48)+.67*(h-.5)+.51*(ink-.48),.0,1.32);
	float y=q.y+111.*(f-.5)+43.*(g-.5)+19.*(h-.5);
	y+=2.1*sin(.18*t+.006*q.x+3.*g);
	float seam=abs(y+17.-24.*sin(.0092*q.x+f*3.))+10.*(ink-.5);
	float slit=glow(seam,5.+19.*g)+.67*glow(y+55.*cos(.0065*q.x+g*2.),13.+17.*h);
	float tufts=fb(uv*30.1+vec2(ink,f));
	float spread=.34*glow(y-27.*cos(.011*q.x+g*3.),66.);
	float dust=smoothstep(.43,1.70,rift*slit+spread+.39*cloud+1.13*(ink-.5)+1.17*(h-.49)+.91*(tufts-.5));
	dust*=.86+.14*fb(vec2(q.x*.0061,y*.003));
	float layer=glow(y,70.+28.*g);
	float bridge=glow(y,36.+33.*f)*(.50+.96*g)*(.41+.95*h)*(.24+1.3*ink);
	float veil=glow(q.y+33.,141.)*(.28+.81*f);
	float flicker=1.+.069*sin(t*.34+q.x*.009+9.*h);
	float body=(.18*veil+.27*layer+bridge*(.39+1.22*cloud))*(1.-.941*dust)*flicker;
	vec3 temperature=mix(vec3(.136,.179,.272),vec3(.53,.36,.25),heat);
	light+=temperature*body+vec3(.114,.056,.029)*veil*heat;
	light+=vec3(.32,.021,.07)*smoothstep(.625,.849,h*.49+ink*.35+tufts*.16)*layer*(1.-.77*dust);
	density+=min(2.25,(.64*veil+.42*layer+1.69*bridge)*(.52+.85*cloud));
	extinction*=1.-.82*dust;
}

void d_arc(vec2 p,float t,float blur,inout vec3 light,inout float density,inout float extinction,inout vec3 cores) {
	// 拱桥由几团疏密不等的星云与暗尘拼接。银心两侧的截面各自变化，
	// 使同一条视线上既能见到亮星，也能看见被分子云遮掉的远星。
	float x=p.x-866.;
	float baseline=194.+x*x*(.000715-.000000135*x);
	float altitude=(p.y-baseline)*inversesqrt(1.+sq(x*(.00143-.000000405*x)));
	float left=glow(x+467.,218.);
	float right=glow(x-416.,179.);
	float wide=fb(vec2(.005*x,3.45));
	float width=53.+53.*left+44.*right+62.*(wide-.5);
	vec2 uv=vec2(x*(1.+sq(x*.00059)),altitude);
	vec2 tide=vec2(2.*sin(.22*t),1.4*cos(.23*t));
	float clusters=fb(uv*vec2(.0053,.0092)+4.74);
	float ash=fb((uv+tide)*vec2(.011,.017)+vec2(clusters,-wide)*2.24);
	float pebbles=fb((uv+tide)*.038+vec2(ash,clusters)*2.16);
	float grains_cloud=fb(uv*.105+vec2(pebbles,ash)*1.96);
	float y=altitude+105.*(clusters-.50)+54.*(ash-.5)+24.*(pebbles-.5);
	float side=59.*sin(.0052*x+clusters*3.2)+89.*(wide-.5);
	float thick=glow(y,width);
	float bright=glow(y+side,width*.47);
	float side_arm=glow(y-side-31.,width*.39);
	float knots=clamp(.46+1.4*(clusters-.48)+1.27*(ash-.5)+1.18*(pebbles-.5)+1.38*(grains_cloud-.49),.0,1.68);
	float dark_mass=fb((uv+tide)*vec2(.0073,.014)+vec2(pebbles,clusters)*1.65);
	float fracture=fb((uv+tide)*vec2(.042,.053)+vec2(ash,dark_mass)*2.21);
	float clouds=.59*dark_mass+.27*fracture+.22*(1.-ash)+.11*grains_cloud;
	float absorption=smoothstep(.52,.78,clouds)*glow(y-side*.74,58.+48.*wide);
	float warm=glow(x+471.,309.);
	vec3 tint=mix(vec3(.205,.267,.385),vec3(.51,.347,.225),warm);
	float spine=(.37*thick+.59*bright+.35*side_arm)*(.31+knots)*(.79+.71*wide);
	float drift=1.+.078*sin(.32*t+.009*x+6.9*pebbles);
	float dusk=glow(y-25.,width*1.84);
	light+=tint*(spine*drift*(1.-.92*absorption)+.097*dusk);
	light+=vec3(.238,.126,.072)*left*thick*(.26+.91*pebbles)*(1.-.86*absorption);
	light+=vec3(.046,.105,.203)*right*side_arm*(.38+ash);
	light+=vec3(.33,.059,.086)*bright*smoothstep(.618,.844,.64*ash+.36*grains_cloud);
	density+=min(2.4,.41*dusk+1.62*spine+.42*thick);
	extinction*=1.-.77*absorption;
	cores+=spark(p-vec2(436.,382.),vec3(1.,.54,.30),1.24+.13*cos(t*.60),blur);
	cores+=spark(p-vec2(254.,493.),vec3(.61,.83,1.),.97,blur);
	cores+=spark(p-vec2(852.,213.),vec3(.48,.70,1.),.96+.1*sin(t),blur);
	cores+=spark(p-vec2(1239.,237.),vec3(.54,.72,1.),1.28+.12*cos(.6*t),blur);
	cores+=spark(p-vec2(1404.,348.),vec3(1.,.73,.43),.95,blur);
}

// 两道浅淡的长曝光余迹，方向都从同一辐射点向外。
vec3 d_afterglow(vec2 p,vec2 axis,float start,float span,float strength,float blur) {
	vec2 d=at_angle(p,axis);
	float f=(d.x-start)/span;
	float fade=smoothstep(.0,.56,f)*(1.-smoothstep(.67,1.,f));
	vec3 tint=mix(vec3(.25,.67,.61),vec3(.82,.78,.69),fade);
	return tint*strength*fade*exp(-sq(d.y/(1.17+blur)));
}

// 一道主流星偶尔带出一颗暗伴星。每轮都在下一轮前完全淡出，
// 让视线有时间回到星野，也避免换随机种子时出现跳变。
vec3 d_perseids(vec2 p,float t,float blur) {
	vec2 origin=vec2(693.,321.);
	vec3 emission=d_afterglow(p-origin,vec2(.971,.239),419.,416.,.19+.052*cos(.071*t),blur);
	emission+=d_afterglow(p-origin,vec2(-.823,.568),247.,253.,.23+.073*sin(.081*t),blur);
	float cycle=floor((t+2.)/16.);
	vec2 key=vec2(mod(cycle,379.),15.6);
	float elapsed=mod(t+2.,16.)-1.25-2.25*hash(key);
	if(elapsed<=0. || elapsed>11.) return emission;
	for(int i=0;i<2;i++) {
		if(i==1 && hash(key+3.9)>.38) break;
		vec2 trail=key+float(i)*13.36;
		float age=elapsed-float(i)*1.36;
		if(age<=0. || age>=9.5) continue;
		float side=step(.64,hash(trail+.73));
		float angle=mix(1.93+1.02*hash(trail*3.),-.39+.43*hash(trail*3.),side);
		float offset=150.+197.*hash(trail-.61)+side*194.;
		float span=(279.+126.*hash(trail+1.8)+side*63.)*(1.-.34*float(i));
		vec2 q=at_angle(p-origin,vec2(cos(angle),sin(angle)));
		float along=(q.x-offset)/span;
		if(along<0. || along>1. || abs(q.y)>22.) continue;
		float flight=age/(2.36+.61*hash(trail-2.21));
		float lag=flight-along;
		float ink=smoothstep(.0,.41,along)*(1.-smoothstep(.61,1.,along));
		float drift=sq(max(0.,lag))*(.22*sin(.027*q.x+float(i))+.18);
		float width=1.14+blur+.22*sq(lag);
		float envelope=smoothstep(-.09,.12,lag)*ink*(1.-smoothstep(3.4,9.5,age));
		float power=(1.09+.28*hash(trail+3.4))*(1.-.59*float(i));
		float core=exp(-sq((q.y-drift)/width));
		float tail=(core+.10*glow(q.y-drift,3.*width))*exp(-1.38*max(0.,lag));
		vec3 hue=mix(vec3(.30,.89,.77),vec3(1.,.87,.72),smoothstep(.05,.71,along));
		hue=mix(hue,vec3(1.,.43,.23),smoothstep(.61,1.16,along+lag*.17));
		emission+=power*envelope*(hue*tail+vec3(.69,.81,.94)*glow(q.y,1.68)*glow(lag,.12)*.31);
	}
	return emission;
}

void d_neowise(vec2 p,float t,float blur,inout vec3 light,inout vec3 cores) {
	vec2 head=vec2(461.+26.*sin(.109*t),702.+15.*cos(.127*t));
	vec2 q=at_angle(p-head,vec2(.90035,-.43517));
	float x=max(0.,q.x);
	float r=length(q);
	float flow=sin(.178*t);
	float ion=q.y+.275*x;
	float mass=glow(r,24.);
	float coma=glow(r,7.);
	light+=vec3(.21,.79,.59)*(mass*.88+glow(r,67.)*.21);
	light+=vec3(.71,1.,.95)*(coma*1.32+glow(r,3.)*2.);
	cores+=spark(p-head,vec3(.67,.98,1.),1.64,blur);
	if(q.x< -32.) return;

	// 颗粒较重的尘尾弯曲，弧状条纹从内侧向外界消散。
	float width=11.+x*.108;
	float edge=q.y+.093*x-.000176*x*x;
	float v=edge/width;
	float longitudinal=x*.011+.29*sin(t*.36);
	float arc=longitudinal+1.86*v-.19*v*v;
	arc+=.31*n(vec2(longitudinal,v+.113))-.23*n(vec2(.64*longitudinal,v*2.));
	float streak=fb(vec2(longitudinal*.38,v*4.7)+2.13);
	float waves=n(vec2(6.3*arc,.32*v+8.11));
	float barbs=n(vec2(10.7*arc+.8*streak,v*.92+3.1));
	float comb=.312+.46*streak+(.107*waves+.127*barbs)*smoothstep(9.,311.,x);
	float dust=exp(-sq(v/(1.+.4*smoothstep(-1.,.42,v))));
	dust*=glow(x,404.)*(1.-smoothstep(829.,1350.,x))*smoothstep(-31.,14.,q.x);
	float ochre=smoothstep(.0,1.,v*.56+.36+streak*.27);
	light+=mix(vec3(.90,.91,.95),vec3(.94,.71,.471),ochre)*(dust*comb*1.38);
	light+=vec3(.83,.76,.60)*dust*(.28*glow(v+.67,.19)+.19*glow(v-.49,.34));

	// 离子尾朝背日方向延伸，蓝色细流随太阳风折弯、分束。
	float bend=1.38*n(vec2(.006*x-.24*t,4.68))+.46*n(vec2(.018*x-.22*t,9.81))-.92;
	float crosswind=ion/(7.+.024*x)+bend*.45;
	float filaments=fb(vec2(.005*x-.47*t,3.56*crosswind+.13*flow));
	float ions=glow(crosswind-.84*bend,.33)+.61*glow(crosswind+.84-.91*bend,.16)
		+.48*glow(crosswind-1.35+.41*bend,.32)+.67*glow(crosswind+.2,1.57);
	ions*=(.12+1.91*filaments)*glow(x,453.)*smoothstep(-16.,31.,q.x)*(1.-smoothstep(741.,1129.,x));
	light+=vec3(.113,.305,.72)*ions;
}

void d_crossing(vec2 p,float t,float blur,inout vec3 light,inout float density,inout float extinction,inout vec3 cores) {
	vec2 hub=vec2(758.,394.);
	vec2 q=at_angle(p-hub,vec2(.887,.462));
	d_milky(vec2(q.x*1.07,(q.y+28.*sin(.004*q.x))*1.42),t,.10+.24*glow(q.x+562.,160.),.51,light,density,extinction);
	// 光锥的开角和轴线缓慢变化，保持小尺度上均匀柔和。
	vec2 cone=at_angle(p-hub,vec2(.737,-.676));
	float width=max(23.,82.-.093*cone.x+6.*sin(t*.19));
	float axis=cone.y+14.*sin(t*.086+.001*cone.x);
	float column=glow(axis,width)*(.09+.32*glow(cone.x+580.,530.));
	column*=1.-smoothstep(363.,897.,cone.x);
	light+=vec3(.93,.761,.486)*(column+.045*halo2(cone+vec2(572.,0.),vec2(762.,306.)));
	light+=vec3(.96,.90,.77)*glow(axis,width*.42)*column*.32;
	cores+=spark(p-vec2(526.,575.),vec3(.55,.72,1.),1.40+.14*sin(.53*t),blur);
	cores+=spark(p-vec2(839.,432.),vec3(.96,.86,.58),1.21,blur);
	cores+=spark(p-vec2(954.,238.),vec3(.93,.93,.98),.89,blur);
}

// 极光幕沿视线不断折返，投影时同时积累幕前与幕后各层的辉光。
// 旋入的薄幕与外侧长褶保持连续，避免在折返点突然截断。
vec3 d_aurora(vec2 p,float t) {
	float column=(p.x-1261.)*1840./(p.y+1320.)+1261.;
	float x=column-649.+37.*sin(.141*t);
	float lateral=n(vec2(column*.0054,.12*t+14.61));
	float ribbon=n(vec2(.019*column+.38*sin(.15*t),8.73));
	float grain=n(vec2(column*.115-.22*t,6.81));
	float slow=.63*sin(.23*t)+.27*sin(.19*t+2.32);
	float breeze=28.*sin(x*.0067+slow)+36.*(lateral-.5)+14.*(ribbon-.5);
	float twist=4.46+.43*sin(.22*t);
	float lightness=.35+.48*lateral+.47*ribbon+.35*grain;
	float activity=glow(x+59.,646.)*(1.+.21*sin(.005*x+.33*t));
	vec3 result=vec3(0.);
	for(int i=0;i<38;i++) {
		float depth=float(i)*31.-573.5;
		vec2 layer=vec2(x+breeze,depth-32.*sin(.006*x-.23*t));
		float curve=twist*exp(-dot(layer,layer)/112300.);
		vec2 folded=at_angle(layer,vec2(cos(curve),sin(curve)));
		float phase=folded.x*.008+slow;
		float ruffle=38.*sin(phase)+.26*folded.x+21.*sin(2.48*phase+.33*t);
		float dist=folded.y+ruffle+34.*(lateral-.56);
		if(abs(dist)>122.) continue;
		float width=24.+8.*sin(phase+.42*t)+9.*ribbon;
		float thickness=exp(-sq(dist/width))+.13*glow(dist,45.);
		float base=551.+.57*depth-.117*x+22.*sin(phase*1.65)+breeze*.49;
		float h=base-p.y;
		if(h< -51.) continue;
		float streaks=.58+.35*sin(phase*2.1+.36*t)+.29*sin(phase*5.28-.32*t);
		float fine=.47+.77*n(vec2(column*.178+.021*depth-.71*t,5.428));
		float trace=streaks*.41+fine*lightness*.66;
		float height=103.+79.*streaks+37.*lateral;
		float fade=smoothstep(-30.,17.,h)*exp(-max(0.,h)/height);
		float veil=thickness*(.19+.67*trace)*smoothstep(-51.,-17.,h);
		float yellow=.5+.5*sin(phase+.39*t);
		vec3 green=mix(vec3(.052,.76,.553),vec3(.294,.91,.421),yellow);
		vec3 violet=vec3(.48,.107,.585)*glow(h-228.,105.)*smoothstep(69.,213.,h);
		vec3 edge=vec3(.84,.93,.245)*glow(h-13.,23.)*yellow*yellow;
		result+=veil*(green*fade*.46+violet*.258*trace+edge*.127);
	}
	return result*activity;
}

// 红色精灵的上方是弥散的红色顶冠，下方流光才会出现蓝紫色。
// 每组独立生长，细支流的位置留在原地，以免变成飘动的彩带。
vec3 d_sprite_group(vec2 q,float t,float key,float scale) {
	q/=scale;
	if(abs(q.x)>257. || abs(q.y)>365.) return vec3(0.);
	float beat=.5+.5*cos(.97*t+key);
	float pulse=.32+.52*pow(beat,2.);
	float crown=halo2(q+vec2(2.,61.),vec2(106.,88.));
	vec3 result=vec3(.128,.046,.081)*crown*(.42+.58*pulse);
	for(int j=0;j<13;j++) {
		vec2 seed=vec2(float(j)+.37,key);
		float dx=(hash(seed+.28)-.50)*141.;
		float span=142.+102.*hash(seed+.81);
		float rise=67.+89.*hash(seed+55.);
		float h=q.y+.45*abs(dx)+23.*(hash(seed*2.)-.5);
		float vent=h/span;
		if(vent>1. || h< -rise*1.18) continue;
		float cap=max(.0,-h/rise);
		float stem=dx+cap*cap*(dx*.94+47.*(hash(seed-.61)-.5))+.97*dx*vent;
		float branch=(hash(seed+1.09)-.5)*49.*max(0.,vent);
		float wiggle=3.43+5.26*cap+11.3*max(0.,vent);
		float x=q.x-stem-branch;
		if(abs(x)>72.) continue;
		float path=wiggle*(n(seed+vec2(0.,.054*h))-.5)+3.2*(n(seed+vec2(1.,.175*h))-.5);
		float reach=(1.-smoothstep(.13,1.,vent))*(1.-smoothstep(.21,1.09,cap));
		float timing=.32+.54*pow(.5+.5*cos(t*.97+key+dx*.012+.48*vent),2.);
		float amp=(.26+.78*hash(seed*8.))*reach*timing;
		float core=glow(x-path,.81+cap*2.38);
		float plume=glow(x-.71*path,6.+12.*cap)*(.061+.13*cap);
		float split=57.*pow(abs(vent),1.57)*(hash(seed+18.)-.35);
		float fork=glow(x+branch*.97+1.2*path-split,1.27)*smoothstep(.0,.22,abs(vent));
		fork+=glow(x+1.08*path+21.*abs(vent),.93)*smoothstep(.0,.27,abs(vent));
		float jet=glow(h+5.,39.)*.33;
		vec3 tint=mix(vec3(.813,.346,.48),vec3(.279,.408,.816),smoothstep(.13,.79,vent));
		result+=tint*(plume+core*(.51+.77*jet)+.43*fork)*amp;
	}
	return result;
}

// 地平线附近的天象按行星坐标绘制。
vec2 d_horizon(vec2 p) {
	return p-vec2(24.,14.)*field_offset()-ANCHOR;
}

vec3 d_sprites(vec2 p,float t) {
	vec2 v=d_horizon(p);
	float rim=length(v)-PLANET;
	float x=(atan(v.x,-v.y)+.672)*1187.;
	float cloud=fb(vec2(x*.006,rim*.023)+7.32);
	float haze=glow(rim-32.,80.)*glow(x,697.)*(.65+.43*cloud);
	vec3 air=vec3(.048,.164,.302)*haze;
	// 明暗交界处微弱的暖色暮光向外扩散，流光与上层大气交叠。
	air+=vec3(.169,.064,.092)*glow(rim-103.,62.)*glow(x-71.,634.)*(.7+.38*cloud);
	air+=vec3(.127,.088,.076)*glow(rim-65.,27.)*glow(x-122.,322.);
	air+=vec3(.05,.033,.073)*glow(rim-203.,184.)*glow(x+17.,609.);
	if(abs(x)>757. || rim>375.) return air;
	vec2 q=vec2(x,(117.-rim)*1.81);
	vec3 flash=d_sprite_group(q,t,2.62,1.04);
	flash+=d_sprite_group(q+vec2(197.,-42.),t,4.49,.64);
	flash+=d_sprite_group(q-vec2(161.,16.),t,1.08,.8);
	flash+=d_sprite_group(q-vec2(294.,63.),t,5.72,.44);
	float glow_back=glow(x,89.)*(.67+.33*cos(t*.97+2.61))
		+.7*glow(x+191.,77.)*(.66+.34*cos(t*.97+4.49))
		+.8*glow(x-165.,66.)*(.6+.4*cos(t*.97+1.08));
	air+=vec3(.43,.27,.37)*glow_back*glow(rim-22.,21.)*(.14+.91*cloud);
	return flash*smoothstep(19.,52.,rim)+air;
}

// 高空不同高度的氧、钠与羟基发光层受重力波扰动。
// 两组斜穿视场的波包有独立源点和传播方向，暖色近场与远处青光局部重叠。
vec3 d_airglow(vec2 p,float t,inout float density) {
	vec2 q=at_angle(p-vec2(615.,507.),vec2(.832,-.5548));
	vec2 wind=vec2(13.*sin(.13*t),19.*cos(.13*t));
	float a=fb((q+wind)*vec2(.0046,.0112));
	float b=fb((q-wind)*vec2(.0086,.0226)+a*.9);
	float uneven=n(q*vec2(.0027,.0054)+vec2(4.7,9.1));
	float h=q.y-.000352*q.x*q.x+138.*(a-.50)+42.*(b-.5)+61.*(uneven-.5);
	float phase=h*.037+.000017*h*h-.26*t;
	float ridge=glow(q.x+166.,517.)*glow(h+35.,227.);
	float air=n(vec2(.003*q.x,h*.008-.041*t)+.52*a);
	float density_air=(.15+1.44*a)*(.40+1.28*b)*ridge;
	float warm=.52+.48*sin(phase+2.47*air);
	float red=pow(.5+.5*sin(.73*phase+.006*q.x+.111*t),1.59);
	float lobe=h+.164*q.x-41.*sin(.0031*q.x+.088*t);
	float cool=sq(.5+.5*sin(lobe*.046+2.37*air-.138*t));
	vec3 amber=mix(vec3(.231,.096,.058),vec3(.244,.17,.092),air);
	vec3 bands=amber*pow(warm,1.44)*(.34+1.07*air)+vec3(.178,.059,.044)*red*(1.32-air);
	bands*=density_air*(.72+.56*b);
	float mist=glow(q.x-67.,668.)*glow(lobe-96.,159.)*(.41+.87*b);
	bands+=vec3(.049,.171,.169)*mist*(.32+.94*cool)*(.65+.56*uneven);
	// 稀薄的远星平面从暖色波峰后方斜切出来，只在几处聚亮。
	vec2 stars=at_angle(p-vec2(631.,420.),vec2(.597,.802));
	float grain=fb(stars*vec2(.017,.027)+a);
	float ribbon=glow(stars.y+83.*(grain-.5)+67.*(a-.5),65.+53.*a);
	float richness=ribbon*(.19+1.76*grain)*glow(stars.x,467.);
	density+=min(2.36,richness*1.53+.30*mist);
	return bands+vec3(.065,.081,.132)*richness*(.40+grain*grain);
}

// 星轨只取亮星的长曝光部分。用整圈分格让过零度的短弧连续，
// 留下星等不同的圆形核心，让稠密的远星仍保持点状。
vec3 d_shutter(float radius,float angle,float row_width,float cells,float key,float blur) {
	float row=floor(radius/row_width);
	float az=angle*cells/TAU+hash(vec2(row,key))*cells;
	vec2 cell=vec2(row+key,mod(floor(az),cells));
	float offset=hash(cell-2.3);
	float y=(fract(radius/row_width)-.22-.56*offset)*row_width;
	float luminosity=hash(cell+3.23);
	float brightness=pow(luminosity,cells<10.?5.9:2.4);
	float span=.235+.309*hash(cell+2.6);
	float age=(fract(az)-.26-.48*hash(cell-11.31))/span+.46;
	float width=.51+.52*brightness+blur;
	float exposure=smoothstep(.0,.47,age)*(1.-smoothstep(.73,.935,age));
	float extinction=.76+.21*n(vec2(age*6.2+row,cell.y));
	float amp=brightness*(.31+.69*age)*exposure*extinction;
	float sharp=exp(-sq(y/width))+.105*glow(y,width*3.7);
	vec2 head=vec2((age-.832)*radius*span*TAU/cells,y);
	float core=halo2(head,vec2(1.37+blur))+.086*halo2(head,vec2(5.44+blur));
	float gate=1.-smoothstep(row_width*.123,row_width*.216,abs(y));
	float c=hash(cell-8.74);
	vec3 tint=mix(vec3(.36,.63,1.),vec3(.94,.91,.89),smoothstep(.15,.73,c));
	tint=mix(tint,vec3(1.,.508,.18),smoothstep(.58,.89,c));
	return (tint*amp*sharp+mix(tint,vec3(1.),.28)*brightness*core*1.72)*gate/(1.+blur);
}

vec3 d_pole(vec2 p,float t,float blur) {
	vec2 q=p-vec2(599.,401.);
	float radius=length(q);
	float angle=atan(q.y,q.x)+.106-.000092*(t-20.);
	vec3 traces=d_shutter(radius,angle,34.77,6.,2.96,blur)*1.94;
	traces+=d_shutter(radius,angle,22.83,9.,22.1,blur)*.83;
	traces*=.26+.74*glow(radius,678.);
	vec3 fine=d_shutter(radius,angle,11.78,13.,41.82,blur)*.68;
	fine+=d_shutter(radius,angle,7.49,21.,53.77,blur)*.51;
	fine+=d_shutter(radius,angle,6.12,31.,9.39,blur)*.19;
	traces+=fine*(.57+.58*glow(radius,550.));
	float sector=glow(q.y-.87*q.x+168.,268.);
	return traces*smoothstep(33.,126.,radius)*(.81+.43*sector)*(.52+.48*glow(radius,882.));
}

// 三簇不同曲率的冕流从被地球遮挡的光球后弯出。离开近地弧面后，
// 宽度、分岔与衰减各不相同，最边缘的冠羽在星野里自然消失。
float d_streamers(float r,float theta,float wind,float opening,float extent,float angle,float sweep) {
	float along=r/extent;
	float bend=angle+sweep*(1.-exp(-1.78*along))+.034*wind;
	float split=sin(along*2.28+.82*wind)*.17;
	float v=(theta-bend)/(opening/(1.+along*.38));
	float band=glow(v,1.06)+.61*glow(v-.83-split,.43)+.47*glow(v+.68+split,.24);
	float feather=n(vec2(5.6*v+.11*wind,along*1.8+4.22));
	float hairs=n(vec2(17.1*v+split,along*1.94+3.18));
	float stream=.46+.57*feather+.41*hairs;
	float reach=extent*(.47+.33*stream+.19*sin(4.17*v+.45*wind));
	return band*stream*stream*exp(-sq(r/reach));
}

vec3 d_corona(vec2 p,float t) {
	vec2 bearing=light_bearing();
	vec2 q=d_horizon(p)-PLANET*bearing;
	vec2 v=at_angle(q,bearing);
	float r=length(v);
	float theta=atan(v.y,v.x+68.);
	float wind=sin(t*.21-.0062*r);
	float long_plume=d_streamers(r,theta,wind,.293,591.,-.41,.959);
	float west=d_streamers(r,theta,wind,.264,435.,-.42,-.73);
	float edge=d_streamers(r,theta,wind,.286,311.,.61,.69);
	float breath=.85+.12*sin(theta*3.73+.23*t);
	float crown=glow(r,126.)*breath;
	float halo=glow(r,237.);
	float plasma=long_plume*.79+west*.61+edge*.81;
	vec3 inner=vec3(1.,.56,.25)*crown*(.49+.19*plasma);
	vec3 outer=mix(vec3(1.,.77,.55),vec3(.68,.77,1.),smoothstep(65.,548.,r));
	return inner+outer*(.374*plasma+.112*halo+.18*crown);
}

// 中间层冰晶的薄云在斜射日光下发亮。宽的云片被风切开，
// 片上叠加的窄波纹以另一相速度穿行。
vec3 d_night_ice(vec2 p,float t) {
	vec2 q=at_angle(p-vec2(481.,601.),vec2(.97367,-.22798));
	float u=q.x+29.*sin(.122*t);
	float v=q.y-.000134*q.x*q.x+.031*q.x;
	float air=fb(vec2(.0033*u,.0062*v)+1.28);
	float shear=n(vec2(.0041*u,.003*v+3.5));
	float detour=45.*(air-.5)+68.*(shear-.5)+12.*sin(.0031*u-.167*t);
	v+=detour;
	float cloud=fb(vec2(.0031*u,.0141*v)+air);
	float haze=fb(vec2(.0063*u,.028*v)-shear);
	float gate=smoothstep(.404,.713,cloud*.59+haze*.21+air*.20);
	float phase=.21*v+.046*u+6.7*air+4.6*shear+t*.39;
	float wave=sin(phase)+.53*sin(phase*1.71-2.*air-.19*t);
	float granular=fb(vec2(.026*u+.113*t,.048*v+.91*air));
	float ice=fb(vec2(.023*u+.076*t,.128*v+.64*wave+.77*granular));
	float glow_band=pow(smoothstep(.22,.79,ice+.089*wave),2.);
	float field=glow(v+31.,118.)*glow(u+51.,661.);
	float high=glow(v+231.-.19*q.x,57.)*glow(u+224.,391.);
	float detail=gate*(.19+.65*glow_band+.44*sq(haze))*(.16+1.73*granular);
	vec3 frost=mix(vec3(.197,.442,.757),vec3(.79,.91,1.),glow_band*.76);
	vec3 silver=frost*detail*(field+.58*high);
	vec3 blue=vec3(.030,.094,.187)*glow(v-92.,210.)*glow(q.x,877.)*(.38+.81*air);
	return silver+blue;
}

void sky_plate(int id,vec2 p,float t,float blur,float pixel,inout vec3 light,inout float density,inout float extinction,inout vec3 cores) {
#if PLATE == 0
	d_arc(p,local_time(t,.12),blur,light,density,extinction,cores);
#elif PLATE == 1
	float veil=glow(p.x-497.+.41*p.y,133.)*fb(p*.0066);
	density+=.15+veil*1.16;
	light+=vec3(.042,.075,.115)*veil;
	light+=d_perseids(p,t,blur);
	cores+=spark(p-vec2(1010.,353.),vec3(.60,.78,1.),1.26,blur);
#elif PLATE == 2
	d_neowise(p,local_time(t,.095),blur,light,cores);
#elif PLATE == 3
	d_crossing(p,local_time(t,.14),blur,light,density,extinction,cores);
#elif PLATE == 4
	light+=d_aurora(p,local_time(t,.079));
	extinction*=.76;
	cores+=spark(p-vec2(1133.,181.),vec3(.77,.88,1.),1.3,blur);
#elif PLATE == 5
	light+=d_sprites(p,local_time(t,.14));
	density+=.34*glow(p.x-515.+.36*p.y,231.);
	cores+=spark(p-vec2(733.,239.),vec3(.58,.72,1.),1.40+.019*sin(t*.14),blur);
	cores+=spark(p-vec2(552.,306.),vec3(.98,.77,.53),1.04,blur);
	cores+=spark(p-vec2(483.,455.),vec3(.78,.86,1.),1.27,blur);
	cores+=spark(p-vec2(1088.,317.),vec3(.64,.82,1.),1.04+.017*cos(t*.12),blur);
#elif PLATE == 6
	light+=d_airglow(p,local_time(t,.098),density);
	cores+=spark(p-vec2(1032.,194.),vec3(.72,.83,1.),1.39,blur);
#elif PLATE == 7
	float rime=fb(p*.006);
	float flecks=fb(p*.014+1.72*rime);
	float faint=glow(p.y-.72*p.x+68.+151.*(rime-.5),126.)*(.15+1.13*flecks);
	float dawn=halo2(p-vec2(449.,297.),vec2(364.,218.))*(.18+.68*flecks+.63*rime);
	extinction*=.77;
	density+=.86*faint+.49*dawn;
	light+=mix(vec3(.026,.064,.119),vec3(.097,.053,.046),rime)*dawn;
	light+=d_pole(p,t,blur);
	light+=mix(vec3(.047,.073,.128),vec3(.126,.079,.067),rime)*faint*(.21+flecks);
	cores+=spark(p-vec2(464.,356.),vec3(.57,.73,1.),1.23,blur);
	cores+=spark(p-vec2(1052.,257.),vec3(.94,.83,.67),1.16,blur);
#elif PLATE == 8
	light+=d_corona(p,local_time(t,.095));
	density+=.31*glow(p.y-269.+.304*p.x,128.);
	cores+=spark(p-vec2(582.,247.),vec3(.71,.83,1.),1.22,blur);
#elif PLATE == 9
	vec3 ice=d_night_ice(p,local_time(t,.086));
	light+=ice;
	extinction*=1.-min(.76,ice.b*1.27);
	cores+=spark(p-vec2(710.,246.),vec3(.68,.81,1.),1.28,blur);
#endif
}
