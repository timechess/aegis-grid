shader_type canvas_item;
render_mode unshaded;
uniform float progress;
void fragment(){
 vec2 p=(UV-.5)*vec2(1.777778,1.);
 float t=progress;
 float k=smoothstep(.0,.78,t);
 vec2 mm=vec2(mix(1.11,.0,smoothstep(.34,.9,t)),mix(1.1,.0,k));
 float d=length(p/max(vec2(.0004),mm));
 float edge=1.-smoothstep(.79,1.06,d);
 float aperture=edge*(1.-smoothstep(.60,.8,t));
 float glow=exp(-abs(p.y)*390.-abs(p.x)*(5.+smoothstep(.65,.97,t)*93.));
 vec3 flash=vec3(.52,.86,1.)*glow*smoothstep(.45,.75,t)*(1.-smoothstep(.76,.91,t));
 COLOR=vec4(flash,1.-aperture);
}