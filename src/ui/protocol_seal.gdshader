shader_type canvas_item;
render_mode unshaded;

// The original protocol stencil is optically registered on the orbital
// plane. Only the printed strokes catch the narrow incidence highlight.
uniform vec3 spectrum:source_color;
uniform vec2 sight;
uniform float time_s;
uniform float accent;
uniform float displayed;

float hexagon(vec2 p) {
	p=abs(p);
	return max(p.x,dot(p,vec2(.5,.8660254)));
}
float wire(float x,float w) {
	float aa=max(.0009,fwidth(x)*.58);
	return 1.-smoothstep(w-aa,w+aa,abs(x));
}
void fragment() {
	vec2 p=(UV-.5)*1.18;
	p*=1.+.034*dot(p,sight);
	p.x+=sight.x*.066*p.y;
	p.y+=sight.y*.037*p.x;
	vec2 uv=p+.5;
	float d=hexagon(p);
	vec2 t=fwidth(uv);
	float mark=texture(TEXTURE,uv).a;
	float top=texture(TEXTURE,uv-vec2(.0,t.y*1.1)).a;
	float bottom=texture(TEXTURE,uv+vec2(.0,t.y*1.1)).a;
	float rim=abs(top-bottom);
	float fine=wire(d-.47,.0017);
	float coat=1.-smoothstep(.431,.438,d);
	float phase=.5+.5*sin(time_s*.91+.21*sight.y);
	float reflection=exp(-abs(p.y-.55*p.x-.78*sin(time_s*.91-.4))*16.);
	float band=exp(-abs(p.x+.57*p.y-.68*cos(time_s*.58)-.12*sight.x)*16.);
	float grid=1.-smoothstep(.31,.48,abs(fract((p.y+sin(p.x*9.)*.0017)*77.)-.5));
	float weave=sin(4.5*p.x+3.9*p.y+time_s*.68);
	float core=1.-smoothstep(.29,.35,d);
	vec3 pale=mix(spectrum,vec3(.9,.98,1.),.64);
	vec3 light=mix(spectrum,pale,(.2+.53*core+.24*reflection));
	float shade=.86+.098*grid+.149*band+.071*weave+.19*accent;
	float bright=.86+.045*core+.102*grid+.055*weave+.09*reflection;
	vec3 glass=vec3(.007,.026,.066)+spectrum*(.064+.17*smoothstep(.38,.424,d));
	glass+=spectrum*(.021*grid+.083*reflection+.037*weave+.021*phase);
	float fill=coat*(.62+.119*accent)+fine*(.31+.53*accent);
	float opacity=clamp(mark*(bright+.2*accent)+rim*.32,0.,1.);
	vec3 col=mix(glass,light*shade,opacity);
	col+=pale*(rim*.27+fine*.66+clamp(band+reflection,.0,1.)*mark*.39);
	COLOR=vec4(col,max(fill,opacity)*displayed);
}
