shader_type canvas_item;
render_mode unshaded;
// The text strip and controls move inside the housing. Do not move the bearing,
// hub, rotating pointer or optical projection underneath the shutter.
uniform float phase=1.;
uniform float side=1.;
uniform vec2 center=vec2(730.,589.);
uniform float radius=393.;
uniform vec2 offset=vec2(0.);
uniform vec2 screen_scale=vec2(1.);
uniform float nav=0.;
uniform float inside=1.;
uniform float keep_left=0.;
varying float strength;
void vertex(){
 vec2 p=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;
 p=(p-offset)/screen_scale;
 float outside=smoothstep(radius+53.,radius+79.,length(p-center));
 float spine=1.-smoothstep(272.,328.,p.x);
 float badge=spine*(1.-smoothstep(291.,329.,p.y));
 float fascia=1.-step(1102.,p.x)*nav;
 float zone=outside*(1.-badge)*fascia*(1.-spine*keep_left);
 float delay=.23*clamp((p.y-227.)/700.,0.,1.);
 float k=(1.-smoothstep(delay,.73+delay,phase))*zone;
 VERTEX.x+=sign(p.x-center.x)*15.*k*side;
 strength=(1.-k)*mix(inside,1.,smoothstep(radius*.83,radius*.88,length(p-center)));
}
void fragment(){
 COLOR.a*=strength;
}