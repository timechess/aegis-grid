shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene:hint_screen_texture,repeat_disable,filter_linear_mipmap;
uniform float tilt;
uniform vec2 deck_offset;
uniform vec2 deck_scale=vec2(1.);
uniform float sunlight=1100.;
uniform float time;
uniform vec2 center = vec2(672.,593.);
uniform float radius = 393.;
uniform float heading = -.77;
uniform float motion = 0.;
uniform float rotor = 0.;
uniform float power = 1.;
uniform float lens_mix = 1.;
uniform vec2 sight = vec2(0.);
uniform float rimlight = 0.;
const vec3 ICE=vec3(.52,.84,1.);
const vec3 PALE=vec3(.92,.98,1.);
const vec3 AZ=vec3(.12,.62,1.);
const vec3 GUN=vec3(.46,.57,.68);
float rand(vec2 p){return fract(52.982*fract(dot(p,vec2(.06711056,.00583715))));}
float fil(float x,float w){return 1.-smoothstep(max(0.,w-.62),w+.62,abs(x));}
float g(float x,float w){return exp(-abs(x)/w);}
float clip(float x){return smoothstep(-.78,.78,x);}
float square(vec2 p,vec2 h){vec2 d=abs(p)-h;return length(max(d,vec2(0.)))+min(max(d.x,d.y),0.);}
float tube(float d,float w){return clamp((1.-pow(abs(clamp(d/w,-1.,1.)),2.)),0.,1.);}
float band(float x,float lo,float hi){return clip(x-lo)*clip(hi-x);}
float sector(float r,float n){return (fract(r*n/TAU+.5)-.5)*TAU/n;}
float rim(float x,float w){
 return (fil(x+w*.5,.9)*.53+fil(x-w*.5,1.1)*.96+fil(x-w*.5-1.,2.)*.26);
}
vec3 lens(vec2 p,float r,float a,float luminance,float grain,vec3 sky){
 vec2 q=p-sight*11.;
 float spot=g(length(q-vec2(78.,-141.)),125.);
 float b=smoothstep(220.,360.,r);
 vec3 c=vec3(.008,.021,.037)+vec3(.021,.053,.079)*(1.-b);
 c+=vec3(.012,.10,.166)*spot;
 float d=length(q-vec2(-64.,48.));
 c+=AZ*.042*g(r-236.,102.)*luminance;
 // An engraved glass reticle and a second plane of light below it.
 vec2 cell=abs(fract((p+vec2(.5))/26.)-.5)*26.;
 float lines=1.-smoothstep(.05,.9,min(cell.x,cell.y));
 float crisp=1.-smoothstep(.3,1.77,length(cell));
 c+=ICE*(lines*.027+crisp*.124)*(.77-.51*b)*power;
 c+=sky*vec3(.06,.108,.156)*.52;
 float l=q.x+q.y*.45;
 c+=ICE*(g(l+88.,78.)*.041+g(l+128.,9.)*.014+g(l-146.,54.)*.015);
 c+=ICE*(.042*fil(r-314.,.64)+.024*g(r-315.,12.));
 c*=1.-.55*smoothstep(229.,340.,r);
 c+=vec3(.04,.13,.2)*g(r-332.,9.)*luminance;
 return c+vec3(grain*.008);
}
vec3 astrolabe(vec2 p,float r,float a,float grain,vec3 sky){
 // Three independent concentric machined parts. Highlights follow the fixed light.
 float h=cos(a+1.03);
 float l=pow(max(0.,h),9.)+pow(max(0.,-h),8.)*.37;
 float sharp=pow(max(0.,cos(a+1.32)),110.)+.72*pow(max(0.,cos(a-.63)),46.);
 float cold=pow(max(0.,cos(a-2.61)),17.);
 float spec=.12+.65*l+.47*sharp+.4*cold;
 float anis=.17*sin(r*1.82)+.37*sin(r*3.43)+grain*.92;
 float brush=.94+.16*anis;
 float bevel=.43+.4*h;
 float locked=pow(max(0.,cos(a-heading)),180.);
 float k=a-rotor;
 vec3 c=lens(p,r,a,spec,grain,sky);
 if(r>329.){
  float dd=sector(k,12.);
  float deg=sector(k,120.);
  float segment=sector(a+.018,6.);
  vec3 metal=GUN*(.15+spec*.22)*brush;
  vec3 dark=vec3(.022,.038,.06);
  vec3 metal2=GUN*(.05+spec*.106)*brush;
  vec3 edge=GUN*(.39+.64*spec)*brush;
  vec3 illum=AZ*(.32+.88*locked)*power;
  vec3 rim_color=dark;
  // Optical seal.
  rim_color+=GUN*(.27+.35*bevel)*fil(r-333.,1.1);
  rim_color+=illum*g(r-338.,2.)*.54;
  rim_color+=ICE*fil(r-338.,.89)*power*(.52+.32*cos(a*6.));
  rim_color+=metal*band(r,341.,347.);
  rim_color+=edge*fil(r-341.,.95)*(.3+bevel);
  // Graduated drum with six removable covers.
  rim_color+=metal2*band(r,349.,379.);
  rim_color+=GUN*.13*band(r,352.,373.)*spec;
  rim_color+=vec3(.1,.16,.2)*fil(r-348.,1.);
  rim_color+=edge*(fil(r-375.,.82)*.43+fil(r-379.,1.2)*.78);
  rim_color*=1.-.7*fil(dd*363.,1.8)*band(r,350.,377.);
  rim_color+=ICE*fil((dd-.008)*363.,.7)*band(r,351.,376.)*.18;
  float bar=fil(deg*365.,1.2)*band(r,358.,367.)*smoothstep(.055,.08,abs(dd));
  rim_color*=1.-.7*bar;
  rim_color+=GUN*fil((deg-.003)*365.,.73)*band(r,358.,367.)*.14;
  float w=abs(dd)*363.;
  float catch_d=square(vec2(w,r-362.),vec2(7.8,6.6));
  rim_color=mix(rim_color,vec3(.012,.023,.042),clip(-catch_d));
  rim_color+=edge*fil(catch_d,.63)*(.39+.29*sin(a));
  rim_color+=ICE*band(r,360.,364.)*band(w,-1.,3.)*.51*power;
  // Gap for the traveling cursor and outer housing.
  rim_color+=GUN*.13*fil(r-385.,.65);
  rim_color+=AZ*g(r-386.,1.7)*(.12+.93*locked+.23*sharp)*power;
  rim_color+=metal*band(r,391.,405.);
  rim_color+=GUN*fil(r-395.,.7)*.11;
  rim_color+=edge*fil(r-391.,1.21)*(.24+bevel);
  rim_color+=edge*fil(r-405.,1.)*(1.1-bevel);
  rim_color*=1.-.78*fil(segment*392.,3.);
  rim_color+=vec3(.12,.18,.25)*fil((segment+.008)*392.,.9)*band(r,391.,405.);
  rim_color+=GUN*fil(r-410.,.57)*.2;
  c=mix(c,rim_color,clip(r-331.));
 }
 c+=AZ*(.043+.18*locked)*g(r-334.,14.)*power;
 return c;
}
vec3 housing(vec2 p,float grain,vec3 sky){
 float x=p.x;
 float y=p.y;
 float k=abs(p.x-960.)/960.;
 float local=(p.x-664.)/960.;
 float crest=157.-49.*k*k-14.*abs(local);
 float top=y-crest;
 float rimh=32.+max(0.,136.-abs(x-680.))*.13;
 float lower=1018.-y-56.*pow(k,3.);
 float spec=.23+.78*g(x-1120.,271.)+.45*g(x-139.,112.)+.46*g(x-1840.,96.);
 float brushed=.92+.18*grain+.05*sin(1.85*y+.04*x);
 float blink=pow(max(0.,cos((x+123.)*.032)),4.);
 vec3 edge=GUN*spec*brushed;
 vec3 c=vec3(.012,.023,.039);
 c+=vec3(.034,.053,.079)*spec;
 c+=vec3(.012,.036,.061)*g(y-294.,203.)*spec;
 c+=vec3(.008,.013,.015)*grain;
 // Raised spine casting an oblique shadow on the touch surface.
 float joint=max(abs(x-943.)-885.,abs(y-568.)-384.);
 float slot=max(abs(x-964.)-908.,abs(y-579.)-418.);
 float fall=(x-.071*y);
 vec3 plate=vec3(.012,.024,.043)+vec3(.018,.036,.063)*g(x-1343.,485.)*g(y-479.,394.);
 plate+=sky*vec3(.045,.076,.098)*smoothstep(355.,1060.,x);
 plate+=vec3(.014,.021,.03)*g(x+y*.56-1650.-sight.x*31.,174.);
 plate+=vec3(.009,.013,.018)*g(x+y*.56-1510.-sight.x*31.,28.);
 plate+=ICE*.047*g(top-37.,34.);
 plate+=ICE*.033*g(lower-16.,24.);
 plate+=grain*.008;
 float bound=max(max(abs(x-960.)-884.,rimh-top),-lower+32.);
 float corner=abs(x-960.)+abs(y-574.)*.67-1108.;
 bound=max(bound,corner);
 c=mix(c,plate,clip(-bound));
 c+=GUN*(.25*fil(bound-2.,1.2)+.13*fil(bound-8.,.8))*spec;
 c*=1.-.65*fil(bound+1.,1.5);
 // A shallow, milled upper lip, deep shadow line and interrupted illumination.
 if(top<rimh+1.){
  float shine=g(x-1136.,158.)+.58*g(x-278.,76.)+.37*g(x-1834.,61.);
  vec3 v=vec3(.009,.016,.03)+edge*(.26*band(top,0.,9.)+.061*band(top,15.,rimh-4.));
  v+=PALE*fil(top-1.,1.15)*(.33+shine);
  v+=edge*(fil(top-8.,1.1)*.29+fil(top-16.,1.)*.28+fil(top-rimh+3.,.96)*.32);
  v+=vec3(.79,.84,.92)*shine*g(top,12.)*.27;
  v+=AZ*(.16+.58*shine)*g(top-26.,2.)*power;
  v+=ICE*fil(top-26.,.8)*band(abs(x-968.),460.,781.)*.4*power;
  c=mix(c,v,clip(rimh-top));
 }
 if(lower<35.){
  vec3 v=vec3(.012,.025,.039)+edge*(g(lower+13.,11.)*.54+g(lower+51.,11.)*.18);
  v+=GUN*spec*(fil(lower-31.,1.25)*.73+fil(lower-18.,1.)*.44+fil(lower+13.,1.1)*.56+fil(lower+39.,1.)*.31);
  v+=AZ*.3*g(lower-1.,6.)*power;
  v+=ICE*.58*fil(lower-2.,1.)*power;
  float fin=abs(x-950.)-(740.+.87*lower);
  v*=1.-.7*fil(fin,7.);
  v+=edge*(fil(fin+8.,1.)+fil(fin-8.,2.)*.41);
  c=mix(c,v,clip(35.-lower));
 }
 return c;
}
uniform int keys = 5;
uniform float spread = .33;
uniform float keypush = 0.;
uniform float induction = 0.;
uniform float reveal = 1.;
float sector_key(vec2 q,float h,float r1,float r2){
 float rad=length(q);
 float w=abs(q.y-h);
 float notch=abs(q.y-h)*.88 + abs(rad-(r1+r2)*.5)-((r2-r1)*.5+35.);
 return max(max(r1-rad,rad-r2),max(w-54.,notch));
}
vec3 keyboard(vec3 c,vec2 p,float grain){
 if(keys<=0 || p.x<266.)return c;
 float r=length(p);
 float y=p.y;
 float ind=round(asin(clamp(y/501.,-.88,.88))/spread+.5*float(keys-1));
 float a=(clamp(ind,0.,float(keys-1))-float(keys-1)*.5)*spread;
 float h=501.*sin(a);
 float sel=pow(max(0.,cos(a-heading)),102.);
 float f=.78+.22*cos(p.x*.015+y*.002);
 float move=1.-smoothstep(.09*ind,.64+.09*ind,reveal);
 float shift=sel*10.-keypush*7.*sel-move*75.;
 vec2 q=p-vec2(shift,0.);
 float z=length(q);
 float sd=sector_key(q,h,463.,893.);
 float bed=sector_key(p,h,455.,922.);
 float edge=sector_key(q,h,465.,890.);
 float j=abs(y-h);
 float high=clamp((h-y+52.)/105.,0.,1.);
 float sheen=.32+.68*high;
 float brush=grain*.033+.007*sin((q.y+q.x*.069)*2.21);
 vec3 tint=GUN*(.081+.053*sheen+.017*cos(a+1.1)+.023*f+brush);
 tint+=AZ*(.052+.056*sheen)*sel;
 tint+=vec3(.012,.014,.016)*g(z-471.,47.);
 tint*=.74+.26*smoothstep(462.,530.,z);
 float stroke=fil(sd+1.,.93)*(.16+.32*high+.081*sel);
 float side=fil(edge+1.,1.)*.139;
 float trans=(1.-move)*smoothstep(418.,430.,length(p));
 vec3 base=c*(1.-g(sd-4.,12.)*.79);
 base=mix(base,vec3(.009,.019,.030),clip(-bed));
 base+=GUN*fil(bed-1.,.8)*.18;
 base+=GUN*fil(bed+6.,.73)*.13;
 base+=GUN*(.057+.18*g(z-890.,11.))*band(z,892.,907.)*clip(-bed);
 vec3 key=tint+GUN*(stroke+side*high);
 key+=AZ*sel*(.115*g(z-483.,62.)+.067*g(j-48.,17.));
 key+=ICE*.026*g(q.x+.52*q.y-724.,70.);
 float hinge=fil(z-539.,1.46)*band(j,1.,42.);
 key*=1.-.66*hinge;
 key+=GUN*fil(z-541.,.6)*band(j,1.,42.)*.175;
 key*=1.-.8*fil(z-838.,1.7)*band(j,.5,42.);
 key+=GUN*fil(z-840.,.6)*band(j,.5,42.)*.14;
 float lip=fil(z-470.,2.)*band(j,-1.,31.);
 key+=AZ*(.09+.32*sel)*g(z-468.,9.);
 key+=ICE*lip*(.24+.93*sel)*power;
 key+=ICE*.055*sel*sheen;
 float d=mod(y-h+2.5,5.)-2.5;
 key+=GUN*(.036+.014*sin(d))*band(z,842.,894.)*sin(d*1.2566);
 key*=1.-.29*keypush*sel;
 if(induction>0. && induction<1. && sel>.02){
  float drive=sel*sin(induction*PI);
  float head=z-mix(888.,458.,induction);
  key+=ICE*drive*(.58*fil(sd+4.,1.6)*g(head,77.)+.123*g(head,54.)+.083*g(head,139.));
  key+=AZ*drive*.27*fil(z-470.,5.)*smoothstep(.39,1.,induction);
 }
 vec3 lit=mix(base,key,clip(-sd));
 lit+=AZ*.35*fil(z-473.,.9)*sel*clip(-sd)*power;
 lit+=AZ*sel*.21*g(sd,2.)*power;
 return mix(c,lit,trans);
}
void fragment(){
 vec2 pos=UV*vec2(1920.,1080.);
 vec2 p=(pos-deck_offset)/deck_scale;
 vec3 sky=textureLod(scene,SCREEN_UV,tilt*1.68).rgb;
 float k=abs(p.x-960.)/960.;
 float crest=157.-49.*k*k-14.*abs((p.x-664.)/960.);
 float top=p.y-crest;
 float grain=rand(floor(vec2(p.x,p.y)))-.5;
 vec3 c=housing(p,grain,sky);
 float scale=radius/393.;
 vec2 diff=(p-center)/scale;
 float r=length(diff);
 float a=atan(diff.y,diff.x+.00001);
 c*=1.-.71*g(length(diff-vec2(-7.,16.))-408.,26.);
 c+=AZ*.062*g(r-419.,16.)*(.62+.38*cos(6.*a))*power;
 c=mix(c,astrolabe(diff,r,a,grain,sky),clip(413.-r));
 c=keyboard(c,p-center,grain);
 float h=pow(max(0.,cos(a-heading)),72.);
 c+=AZ*h*power*(.094+.32*motion)*(g(r-408.,58.)+g(r-323.,14.));
 c+=AZ*.094*power*g(r-333.,39.);
 if(induction>.34 && induction<1.){
  float rotor_pulse=smoothstep(.34,.76,induction)*(1.-smoothstep(.77,1.,induction));
  float ripple=r-mix(489.,325.,(induction-.34)/.66);
  c+=ICE*h*rotor_pulse*(.31*g(ripple,23.)+.53*fil(ripple,1.7));
 }
 c+=sky*vec3(.021,.032,.045)*g(top-12.,57.);
 float glint=g(pos.x-sunlight,155.)*g(top-3.,14.);
 float angle=sin(tilt*PI);
 c+=vec3(.73,.78,.93)*glint*(.37+.64*angle);
 c+=vec3(.65,.78,1.)*angle*g(pos.x-sunlight,371.)*fil(top-2.,1.42);
 c+=vec3(.61,.8,1.)*angle*angle*g(r-349.,36.)*g(diff.x-202.,95.)*g(diff.y+277.,113.)*.47;
 c+=AZ*rimlight*(.31*g(r-408.,78.)+.23*g(top-56.,41.));
 c=mix(sky,c,max(clip(top),clip(414.-r)));
 COLOR=vec4(c,1.);
}