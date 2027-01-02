shader_type canvas_item;
render_mode unshaded, blend_add;

uniform float progress;
varying float light;
varying float streak;
varying float defocus;

void vertex(){
	// Sample the four sides uniformly. Coherent banks follow the curvature
	// of the visor, with depth controlling speed, softness and parallax.
	vec4 s=INSTANCE_CUSTOM;
	float a=s.x*4.;
	vec2 edge=vec2(fract(a)*2.-1.,1.);
	if(a>1. && a<=2.)edge=vec2(1.,-edge.x);
	else if(a>2. && a<=3.)edge=-edge;
	else if(a>3.)edge=vec2(-1.,edge.x);
	float bank=sin(a*9.425+s.z*.28);
	float start=.16*s.y+.042*(bank+1.);
	float t=clamp((progress-start)/(.471-start-.046*s.w),0.,1.);
	float q=1.-t*t*(1.68-.68*t);
	float bend=.45*t+.12*sin(t*PI)*(bank+s.z*.41);
	vec2 axis=vec2(cos(bend),sin(bend));
	vec2 arm=mat2(axis,vec2(-axis.y,axis.x))*(edge*vec2(983.,553.));
	vec2 tangent=normalize(arm);
	vec2 v=normalize(tangent-vec2(-tangent.y,tangent.x)*(.27+.25*bank)*(1.-t));
	defocus=pow(s.z,5.)*q;
	float radius=(.61+1.25*s.w+defocus*3.3)*(.52+.61*q);
	streak=1.7+defocus*6.+(1.1+13.*pow(s.y,3.))*sin(t*PI);
	VERTEX=vec2(960.,540.)+arm*q+v*VERTEX.x*streak+vec2(-v.y,v.x)*VERTEX.y*radius*2.1;
	light=smoothstep(.0,.14,t)*(1.-smoothstep(.84,1.,t))*(.26+.69*s.w)*(1.-.61*defocus);
}
void fragment(){
	vec2 p=UV*2.-1.;
	float falloff=exp(-p.y*p.y*7.-p.x*p.x*3.);
	float head=exp(-p.y*p.y*16.-pow(abs(p.x+.23)*streak*.47,2.));
	vec3 c=mix(vec3(.024,.32,1.),vec3(.59,.92,1.),head*(1.-defocus));
	COLOR=vec4(c,light*(falloff+.48*head));
}
