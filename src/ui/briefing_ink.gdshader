shader_type canvas_item;
render_mode unshaded;

// One imprint at a time. The coordinates stay in the ship's 1920 x 1080
// layout even on a wider display. Texture and lettering share the same edge.
uniform float reveal=1.;
uniform float retirement=0.;
uniform bool keep_hold=false;
uniform vec2 origin;
uniform vec4 night_side;
varying float gain;

void vertex() {
	gain=1.;
	if(reveal<1. || night_side.z>0.) {
		vec2 p=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy-origin;
		float weight=clamp(.76*(p.y-78.)/872.+.24*p.x/1920.,0.,1.);
		float start=weight*.45;
		gain=keep_hold && p.y>=808. ? 1. : smoothstep(start,start+.55,reveal);
		VERTEX.y+=22.*(1.-gain);
		if(night_side.z>0. && p.x>1302. && p.y>107. && p.y<899.) {
			float depth=night_side.z-length(p-night_side.xy);
			gain*=night_side.w*smoothstep(9.,74.,depth);
		}
	}
	gain*=1.-retirement;
	VERTEX.y-=16.*retirement;
}

void fragment(){
	COLOR.a*=gain;
}
