shader_type canvas_item;
render_mode unshaded,blend_add;
uniform vec2 extent=vec2(1920.,1080.);
uniform vec2 nozzle;
uniform vec2 course;
uniform float aperture;
uniform float power;
uniform float time;
uniform float length_;
float gl(float x){return exp(-x*x);}
float flare(vec2 p,float w){return gl(p.y/w*.96)*gl(p.x/(w*19.));}
float ice(vec2 p){return fract(52.982*fract(dot(p,vec2(.06711056,.00583715))));}
vec3 plume(vec2 p, float seed){
 vec2 axis=vec2(-course.y,course.x);
 float x=-dot(p,course);
 float y=dot(p,axis);
 float rate=max(1.,aperture);
 float d=clamp(x/max(1.,length_),.0,1.);
 float h=x/(27.+rate*1.2);
 float arc=sin(d*3.0)*d*length_*.009;
 float f=pow(1.-d,1.17);
 float l=time*54.+seed;
 float theta=sin(l-2.*h)+sin(l*2.34-3.4*h)*.35;
 float shine=1.+.081*theta;
 float width=(rate*.86+.43)*(.78+.22*f);
 float w=width*(.86+.13*gl(h-1.)+.046*theta);
 float s=abs(y-arc-.049*w*theta);
 float grain=ice(floor(vec2(y,x*.061-time*70.)))-.5;
 float mist=exp(-s/(w*2.6));
 float beam=gl(s/w*1.08);
 float heat=gl(s/(.36*w+.17));
 float speck=gl((s/w-.94-.08*theta)/.08)*(.5+.5*sin(3.*h-1.8*l));
 float core=(.58+.42*exp(-max(0.,x)/(15.*width+1.)))*(1.-smoothstep(.08,.87,d));
 vec3 trail=vec3(.039,.24,.6)*mist*.61+vec3(.014,.36,.89)*beam*.88+vec3(.68,.95,1.)*heat*core;
 trail+=vec3(.22,.67,.98)*speck*exp(-max(.0,h)*.06)*.33;
 trail*=1.+.176*grain+.03*theta;
 trail*=smoothstep(-2.,1.5,x)*f;
 float halo=gl(length(p)/(rate*2.3));
 float arc_light=flare(p,rate*.31)+flare(p.yx,rate*.16)*.4;
 vec3 lip=vec3(.20,.71,1.)*halo*.72+vec3(.65,.93,1.)*arc_light*.64;
 return (trail+lip)*power;
}
void fragment(){
 vec2 q=UV*extent-nozzle;
 vec2 n=vec2(-course.y,course.x)*aperture*2.125;
 vec3 c=plume(q-n,.0)+plume(q+n,13.53);
 COLOR=vec4(c,COLOR.a);
}
