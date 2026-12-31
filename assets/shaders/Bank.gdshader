shader_type canvas_item;
render_mode unshaded;
uniform float bank;
uniform float alarm;
#include "res://assets/shaders/LocalLight.gdshaderinc"

uniform vec3 armor_impact;
void vertex() {
	COLOR.rgb = mix(COLOR.rgb,vec3(1.0,0.16,0.21),alarm*smoothstep(12.0,31.0,VERTEX.y));
	float x = VERTEX.x;
	float outer = max(0.0,abs(x)-17.0);
	float tilt = sign(x)*bank;
	VERTEX.x -= sign(x)*outer*(0.18*abs(bank)+0.215*tilt);
	VERTEX.y += outer*0.18*tilt;
	vec2 point=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;
	COLOR.rgb=metal_rim(COLOR.rgb,point,COLOR.a);
	if (armor_impact.z>0.) {
		vec2 radial=(point-MODEL_MATRIX[3].xy)*arena_pose.z;
		float side=smoothstep(-3.,30.,dot(radial,armor_impact.xy));
		float edge=smoothstep(.14,.59,dot(COLOR.rgb,vec3(.23,.69,.08)));
		float hit=side*armor_impact.z*smoothstep(.52,.87,COLOR.a);
		COLOR.rgb=mix(COLOR.rgb,vec3(.95,.985,1.),hit*(.11+.89*edge));
	}
	COLOR.rgb *= 1.0-clamp(outer*0.08,0.0,1.0)*tilt*0.34;
}
