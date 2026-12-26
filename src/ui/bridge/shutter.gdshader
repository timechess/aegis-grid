shader_type canvas_item;
render_mode unshaded;
uniform float closure=0.;
uniform vec2 center=vec2(730.,589.);
uniform float radius=331.;
uniform float rotation=0.;
const vec3 steel=vec3(.26,.38,.51);
float tr(float v){return fract(sin(v*12.9898)*43758.5453);}
void fragment(){
 vec2 p=UV*vec2(1920.,1080.)-center;
 float r=length(p);
 float a=atan(p.y,p.x+.0001)+rotation;
 float aperture=radius*(1.1-1.101*closure);
 float rot=.44*closure;
 float w=TAU/10.;
 float sector=mod(a+rot+w*.5,w)-w*.5;
 float cut=r*cos(sector)-aperture;
 float theta=acos(clamp(aperture/max(r,1.),-1.,1.));
 float b=floor((a+rot+theta)/w);
 float toward=(a+rot)-w*b;
 float along=r*cos(toward)-aperture;
 float side=r*sin(toward);
 float lighting=.5+.5*cos(a-toward+1.3);
 vec3 blade=vec3(.014,.029,.054)+steel*(.047+.25*lighting+.06*tr(b));
 blade*=.44+.56*smoothstep(0.,57.,abs(along));
 blade+=steel*(.54+.72*lighting)*exp(-abs(along)*.52);
 blade+=steel*.17*exp(-abs(along-5.)*.82);
 blade+=vec3(.04,.13,.18)*exp(-abs(cut)*.075);
 blade+=vec3(.36,.89,.99)*exp(-abs(cut)*.55);
 blade+=.016*tr(dot(floor(p),vec2(.3,2.9)));
 blade*=1.-.61*smoothstep(radius-65.,radius,r);
 COLOR=vec4(blade,smoothstep(-.85,.85,cut)*(1.-smoothstep(radius-1.,radius+1.,r)));
}