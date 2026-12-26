shader_type canvas_item;
render_mode unshaded;
uniform float time_s;
uniform vec2 centre;
uniform float angle;
uniform float focus;
uniform float zoom;
uniform float packet;
const float F=5600.0;
const float R=1720.0;
const float C=715.0/R;
const float S=sqrt(1.0-C*C);
const float PLANET=1048.;
const vec3 ice=vec3(.29,.86,1.);
const vec3 gold=vec3(1.,.57,.22);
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
float fb(vec2 p){
 mat2 m=mat2(vec2(1.73,1.16),vec2(-1.16,1.73));
 float f=0.,g=.505;
 for(int i=0;i<7;i++){ f+=g*n(p); p=m*p+11.31; g*=.515; }
 return f;
}
float sq(float a){return a*a;}
float glow(float a,float b){return 1./(1.+sq(a/b));}
float line(float x,float w){return 1.-smoothstep(w-.55,w+.55,abs(x));}
float star(vec2 p,float size,float blur){
 vec2 id=floor(p/size);
 vec2 d=(fract(p/size)-.09-.82*vec2(hash(id+1.8),hash(id-9.12)))*size;
 float lum=hash(id+32.);
 float r= (.46+.018*size)*(.63+.49*lum)+blur;
 float v=dot(d,d)/(r*r);
 return pow(lum,4.)*(.82+.18*sin(2.1*time_s+lum*150.))*(exp(-v)+.095*exp(-v*.055))/(1.+blur*.38);
}
vec3 space(vec2 p,float blur){
 vec2 uv=vec2(p.x,.38*p.x+p.y);
 float a=fb(uv*vec2(.0019,.0025));
 float b=fb(uv*vec2(.003,.006)+a*2.8);
 float h=uv.y-1010.+a*291.-125.;
 float haze=glow(h,162.)+.46*glow(h+250.,100.);
 vec3 sky=vec3(.009,.021,.056)+vec3(.024,.046,.103)*a;
 sky+=mix(vec3(.115,.235,.49),vec3(.37,.28,.56),a)*haze*b*b*1.5;
 sky+=vec3(.2,.44,.74)*glow(h-42.,36.)*pow(b,4.);
 sky+=vec3(.6,.79,1.)*(star(p,21.,blur)*.78+star(p+11.,51.,blur)*.95);
 sky+=vec3(1.,.86,.65)*star(p-34.,105.,blur);
 return sky;
}
vec3 planet(vec2 p,float edge,float sun){
 // Actual ray/sphere intersection, with planet radius specified in image units.
 float rr=PLANET*inversesqrt(1.+sq(PLANET/F));
 float b=F*F+dot(p,p);
 float t=(F*F-sqrt(max(0.,F*F*F*F-b*(F*F-rr*rr))))/b;
 vec3 N=normalize(vec3(p*t,F*(1.-t)));
 vec2 uv=vec2(atan(N.x,-N.y),asin(N.z))*vec2(6.,10.);
 uv.x+=time_s*.002;
 float land=fb(uv*.81+7.);
 float air=fb(uv*vec2(1.,1.55)+2.5*land+vec2(time_s*.004,0));
 vec2 d=uv*vec2(3.,6.)+vec2(1.3*land,air*1.7);
 float fine=fb(d*2.4+air);
 float w=air*.54+fine*.46;
 float cloud=smoothstep(.47,.7,w);
 float day=exp(-max(0.,edge)*.014);
 float shade=pow(1.-smoothstep(.32,.68,w),2.);
 float city=pow(n(uv*12.)*.68+n(uv*34.)*.32,4.)*smoothstep(.49,.62,land);
 float light=smoothstep(.63,.91,n(uv*69.))+.10*smoothstep(.4,.75,n(uv*44.));
 vec3 ground=mix(vec3(.013,.035,.091),vec3(.042,.084,.128),land);
 ground+=vec3(1.,.56,.17)*city*(light*6.8+.48)*shade*(1.-day);
 vec3 c=mix(ground,vec3(.096,.164,.277)*(.52+fine),cloud);
 c+=vec3(.12,.27,.48)*day*(.32+cloud*1.3);
 float fire=glow(sun,229.)*exp(-edge*.010);
 c+=vec3(1.,.47,.18)*fire*(.08+smoothstep(.46,.52,w)*(.2+fine));
 c+=vec3(.21,.62,1.04)*exp(-edge*.135);
 return c;
}
// A thick annulus in its own reference frame. Hit its cap and both
// cylindrical walls with one ray. Both visible arcs use the same solution.
vec3 orbit(vec2 p,vec3 sky,bool behind,float blur){
 vec2 a=vec2(cos(angle),sin(angle));
 vec2 u=vec2(dot(p,a),dot(p,vec2(-a.y,a.x)));
 vec3 o=vec3(0.,F*S,F*C);
 vec3 v=vec3(u.x,C*u.y-F*S,-S*u.y-F*C);
 const float W=50.;
 const float H=19.;
 float t=(H-o.z)/v.z;
 vec3 pt=o+v*t;
 float r=length(pt.xy);
 bool cap=abs(r-R)<W;
 float wall=0.;
 if(!cap){
  wall=sign(r-R);
  float B=dot(o.xy,v.xy),A=dot(v.xy,v.xy);
  float disc=B*B-A*(dot(o.xy,o.xy)-sq(R+W*wall));
  if(disc<0.)return sky;
  t=(-B-wall*sqrt(disc))/A;
  pt=o+v*t;
  if(abs(pt.z)>H+.15)return sky;
 }
 if(behind && t>1.)return sky;
 float th=atan(pt.y,pt.x);
 float unit=fract(th*112./TAU);
 float id=floor(th*112./TAU);
 float rnd=hash(vec2(id,5.));
 float x=unit*96.49;
 float y=r-R;
 float m=abs(y);
 float inset=min(x,96.49-x);
 vec3 steel=vec3(.32,.48,.62);
 vec3 plate=vec3(.095,.157,.241);
 vec3 base=vec3(.017,.039,.085);
 float light=.53+.35*rnd+.22*cos(th*3.);
 float lamp=0.;
 vec3 surf;
 if(cap){
  surf=plate*(.56+light*.58);
  float rib=abs(fract(x/24.12)-.5)*24.12;
  surf=mix(surf,base,smoothstep(5.,7.,abs(m-18.)));
  surf+=steel*(line(m-48.,1.6)+line(m-31.,.75)+.48*line(m-8.,.85));
  if(m>10. && m<29.){
   surf+=plate*step(.17,fract(x/28.))*.6;
   surf*=1.-.7*line(m-17.,1.5);
   lamp=line(m-21.,1.15)*step(.44,fract(x/11.))*step(.67,rnd);
  }
  surf+=steel*line(y+41.,3.)*(.24+.69*step(.37,rnd));
  surf+=gold*line(y-40.,1.)*step(.6,unit);
  if(m<6.)surf+=ice*(.21*line(y,.85)+.05);
  surf*=.55+.45*smoothstep(2.,4.,inset);
  if(inset<5.)surf+=steel*(.17+.56*line(x-3.,.8));
  // Recessed service galleries, alternating ceramic ribs, twin traffic rails.
  if(inset>6. && m>9. && m<47.){
   float seam=abs(m-34.5);
   float tile=hash(vec2(floor(x/24.12)+id*4.,sign(y)));
   surf+=steel*line(rib-9.,.8)*.38;
   surf*=1.-.53*line(rib-10.6,1.1);
   surf+=steel*line(m-28.,1.2)*(.47+.38*tile);
   if(tile>.48 && seam<6.0 && rib<8.){
    surf=mix(surf,steel*(.41+.36*tile),.85);
    surf+=vec3(.45,.52,.55)*line(m-39.,.6);
    surf*=.42+.58*smoothstep(-8.,7.,m-34.);
   }
   if(mod(id,7.)==0. && abs(x-48.)<24.){
    surf=mix(surf,vec3(.115,.23,.36),.67);
    surf+=ice*line(rib-5.,1.)*line(m-24.,7.)*.6;
   }
  }
  surf+=ice*.32*line(m-6.,.87);
  surf+=vec3(.82,.92,1.)*.76*line(y+49.,.83);
  surf+=gold*.3*line(m-45.,1.)*line(x-49.,29.);
  if(inset<6.)surf+=vec3(.54,.77,.94)*line(x-3.,.65)*.6;
 }else{
  y=pt.z; m=abs(y);
  float spar=abs(fract(x/54.)-.5)*52.-13.;
  surf=base+plate*line(y-spar,2.5);
  surf+=steel*(line(y-spar-2.,.76)*.75+line(y-18.,1.5)+.56*line(y+16.,2.));
  surf+=plate*(line(y,2.)+line(y-13.,3.)+line(y+12.,2.));
  if(inset<6.)surf=plate+steel*.65*line(x-4.,1.);
  surf+=steel*.35*line(y+spar,1.2);
  surf+=ice*.39*line(y+14.,.76);
  if(mod(id,4.)==0. && inset>13.){
    surf=plate*(.75+smoothstep(-15.,13.,y)*.7);
    surf*=1.-line(y,6.)*.75;
    surf+=steel*.39*line(m-9.,1.3);
    surf+=gold*.9*line(y-2.,1.3)*step(.35,fract(x/7.));
  }
  lamp=line(y-8.,1.)*step(.45,fract(x/8.))*step(.4,rnd);
 }
 surf*=light;
 surf+=gold*lamp*1.24;
 surf+=gold*(.16*glow(inset,6.)+1.45*line(inset,2.))*glow(y+9.,3.7);
 surf+=vec3(.9,.61,.37)*glow(th+2.52,.12)*(.11+.30*max(0.,y/50.));
 float fog=smoothstep(.91,1.26,t);
 surf=mix(surf,vec3(.13,.23,.36)+surf*.63,fog*.67);
 float offset=(th<0.?th+TAU:th)-packet;
 float trace=exp(-abs(offset)*13.)*step(offset,.0);
 float hot=glow(offset,.004);
 surf+=ice*(trace*(.12+1.2*glow(y,6.))+hot*(.72+1.08*glow(y,12.)));
 if(t>1.)surf=mix(surf,sky,.7*glow(length(p)-PLANET,19.));
 return mix(surf,vec3(.105,.17,.27),blur*.09);
}
void fragment(){
 vec2 frag=UV*vec2(1920,1080);
 vec2 p=(frag-centre)/zoom;
 float edge=PLANET-length(p);
 float blur=1.-focus;
 vec2 s=vec2(-.425,-.90519)*PLANET;
 float sun=length(p-s);
 vec3 col=space(p+vec2(1400.,1530.)+time_s*vec2(.58,.1),blur*4.);
 if(edge>0.)col=planet(p,edge,sun);
 float limb=abs(edge);
 col+=vec3(.02,.18,.44)*glow(limb,32.);
 col+=vec3(.08,.56,1.)*glow(limb,6.7)+vec3( .62,.8,.94)*glow(limb,1.9);
 col+=vec3(1.,.48,.13)*glow(sun,84.)*.94+vec3(1.,.78,.32)*glow(sun,20.)*1.26;
 col+=vec3(1.,.62,.21)*glow(limb,3.)*glow(sun,210.)*2.;
 col+=vec3(1.,.75,.41)*glow(p.y-s.y,1.9)*glow(p.x-s.x,213.)*.42;
 vec2 aa=vec2(.19,.39)*1920.*SCREEN_PIXEL_SIZE.x/zoom;
 col=(orbit(p+aa,col,edge>0.,blur)+orbit(p-aa,col,edge>0.,blur)
     +orbit(p+vec2(aa.y,-aa.x),col,edge>0.,blur)+orbit(p+vec2(-aa.y,aa.x),col,edge>0.,blur))*.25;
 col*=1.-.37*pow(length((UV-.5)*1.42),2.);
 col+=(hash(frag)-.5)*.009;
 COLOR=vec4(col,COLOR.a);
}
