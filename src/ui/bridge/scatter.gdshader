shader_type canvas_item;
render_mode unshaded;
#include "res://src/ui/bridge/dispersion.gdshaderinc"

// Nothing slides or zooms. Remove only the sites the pulse has reached,
// with broad, soft stray light from the departing blue fragments.
void fragment() {
	vec2 p=(UV-.5)*extent;
	float front=release_at(p);
	float b=grain(floor(p/1.51)+3.);
	vec3 image=COLOR.rgb;
	vec3 ice=vec3(.095,.52,1.);
	vec3 film;
	float open;
	if(settling) {
		// Broad falloff keeps hard edges off the incoming reward cards.
		open=smoothstep(.0,.70,progress-.27*front);
		float dusk=4.*open*(1.-open);
		film=mix(image,image*vec3(.40,.65,.89)+ice*(.036+.046*b),dusk);
	} else {
		float local=progress-front;
		float a=grain(floor(p/2.1));
		float t=local+(a-.5)*.069+(b-.5)*.041;
		float j=smoothstep(.0,.054,progress);
		open=smoothstep(-.056,.13,t)*j;
		float charge=exp(-120.*local*local)*j;
		float luminance=dot(image,vec3(.26,.57,.17));
		film=mix(image,luminance*ice*1.65,.93*charge);
		film+=ice*(.27*charge+.08*j)*(1.-smoothstep(.012,.152,local))*(.67+.33*b);
		film+=ice*pow(a,14.)*charge*(.22+1.34*pow(b,6.));
		float core=j*(1.-smoothstep(.047,.186,progress));
		film+=vec3(.065,.46,1.)*core*(.87*exp(-length(p)*.013)+.35*exp(-length(p*vec2(.34,1.))*.031));
	}
	COLOR=vec4(film,COLOR.a*(1.-open));
}
