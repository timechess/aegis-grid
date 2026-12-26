shader_type canvas_item;
render_mode unshaded;
uniform float opacity=1.;
uniform float line_phase=0.;
uniform float focus=1.;
varying vec2 local;
void vertex(){
 local=VERTEX;
}
void fragment(){
 vec3 ink=COLOR.rgb;
 float y=dot(ink,vec3(.22,.56,.22));
 float e=max(y,max(ink.b,ink.r)*.76);
 float l=smoothstep(.57,.98,e);
 vec3 frost=mix(vec3(.017,.105,.175),vec3(.20,.69,.94),e);
 frost+=vec3(.72,.31,.13)*l;
 float bands=cos(1.62*FRAGCOORD.y+line_phase*.43);
 frost*=.956+.048*bands;
 // The reading head climbs from the two engines to the nose of the same 2D hull.
 float k=local.y-46.+99.*focus;
 float front=exp(-abs(k)*.79)*step(focus,.99);
 frost+=vec3(.44,.71,.78)*front;
 float alpha=mix(.08,1.,smoothstep(-2.,2.,k));
 alpha=mix(alpha,1.,step(.997,focus));
 COLOR=vec4(frost,COLOR.a*opacity*alpha);
}