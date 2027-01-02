shader_type canvas_item;
render_mode unshaded;

uniform float phase=1.;
uniform bool steady=false;
uniform bool retiring=false;
uniform bool hold_brief=false;
uniform float clearance=1.;
uniform vec2 offset;
varying float ink;

void vertex(){
	ink=1.;
	if(phase<1.) {
		vec2 local=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy-offset;
		// Retire in a single pass. The next set seats from top to bottom.
		float delay=steady || retiring ? 0. : .075*smoothstep(660.,850.,local.x)+.3*smoothstep(110.,890.,local.y);
		ink=smoothstep(delay,delay+(retiring ? 1. : .62),phase);
		if(local.x>800. && local.y>170. && local.y<641.) {
			if(hold_brief) ink=1.;
			else if(!steady) {
				float line=smoothstep(260.,600.,local.y);
				ink*=smoothstep(.58+.212*line,.796+.194*line,clearance);
			}
		}
		if(!steady) VERTEX.x-=(retiring ? 52. : 29.)*(1.-ink);
	}
}

void fragment(){
	COLOR.a*=ink;
}
