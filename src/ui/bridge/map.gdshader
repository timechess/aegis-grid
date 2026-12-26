shader_type canvas_item;
render_mode unshaded;
uniform float phase;
uniform float t;
uniform float mission;
uniform float sweep;
uniform float ink;
float rand2(vec2 i){ vec3 p=fract(vec3(i.xyx)*vec3(.1031,.1030,.0973));p+=dot(p,p.yzx+33.33);return fract((p.x+p.y)*p.z); }
float val(vec2 p){
 vec2 v=floor(p), w=fract(p); w*=w*(3.-2.*w);
 return mix(mix(rand2(v),rand2(v+vec2(1,0)),w.x),mix(rand2(v+vec2(0,1)),rand2(v+1.),w.x),w.y);
}
float hair(float d,float w){return 1.-smoothstep(0.,w,abs(d));}
float grid(float v,float scale,float h){return hair(fract(v*scale+.5)-.5,h);}
void fragment(){
 vec2 q=(UV-.5)*2.58;
 q=mat2(vec2(.944,.33),vec2(-.33,.944))*q;
 float r=length(q);
 float z=sqrt(max(.0,1.-r*r));
 vec3 n=normalize(vec3(q,z));
 float u=atan(n.x,n.z+.0001)+t*.063+mission*.78;
 float v=asin(clamp(n.y,-1.,1.));
 vec2 uv=vec2(u,v)*vec2(3.2,3.4);
 float terrain=val(uv*.91)+.55*val(uv*2.15)+.24*val(uv*7.)+.14*val(uv*14.)+.068*val(uv*32.);
 float cont=grid(terrain,7.5,.17);
 float lat=grid(v,4.455,.037)+grid(u,4.455,.039);
 float diffuse=dot(n,normalize(vec3(.54,-.84,.28)));
 float sun=clamp(diffuse*.68+.32,.035,1.);
 float edge=pow(1.-z,3.);
 float marks=grid(u,20.,.24)*grid(v,20.,.24);
 float land=smoothstep(.88,1.,terrain);
 float s=exp(-abs(r-1.)*68.);
 float h=exp(-abs(r-1.)*12.);
 vec3 ice=vec3(.44,.83,1.);
 vec3 water=vec3(.012,.043,.087)+vec3(.012,.081,.15)*sun;
 vec3 c=water+vec3(.042,.17,.26)*land*sun;
 c+=ice*((land*.31+.13)*marks+.25*cont*land+.34*lat)*(.34+.66*sun)*(.37+.63*z);
 c+=vec3(.13,.57,1.)*edge*(.38+.53*sun);
 c+=ice*(.29+.71*sun)*s;
 c+=vec3(.072,.27,.49)*h*sun;
 float opacity=1.-smoothstep(.993,1.004,r);
 vec3 outside=vec3(.07,.55,1.)*(s*1.31+.41*h)+ice*s*.41;
 c=mix(outside,c,opacity);
 float ray=pow(max(dot(normalize(q+vec2(.0001)),vec2(cos(sweep),sin(sweep))),0.),81.);
 c+=ice*ink*ray*.24;
 c*=.98+.02*cos(FRAGCOORD.y*1.32);
 COLOR=vec4(c,phase*max(opacity,min(1.,1.24*s+.64*h)));
}