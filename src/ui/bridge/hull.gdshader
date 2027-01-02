shader_type canvas_item;
render_mode unshaded;
uniform float opacity=1.;
uniform float line_phase=0.;
uniform float focus=1.;
uniform float schematic=0.;
uniform bool scanner=false;
uniform bool unknown=false;
uniform float mask_gap=31.;
uniform float signal_gain=1.;
uniform vec2 scan_center;
varying vec2 local;
varying vec2 aperture;
void vertex(){
 local=VERTEX;
 aperture=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy-scan_center;
}
void fragment(){
 vec3 ink=COLOR.rgb;
 float y=dot(ink,vec3(.22,.56,.22));
 float e=max(y,max(ink.b,ink.r)*.76);
 float l=smoothstep(.57,.98,e);
 vec3 frost=mix(vec3(.017,.105,.175),vec3(.20,.69,.94),e);
 frost+=vec3(.72,.31,.13)*l;
 if (schematic>0.) {
  // Tonal separation keeps the original bevels legible on the sight.
  // Avoid changing the materials of the shared archive and relay models.
  float face=smoothstep(.09,.8,y);
  vec3 film=mix(vec3(.022,.085,.122),vec3(.29,.59,.64),face);
  float marking=smoothstep(.64,.94,y)+.52*smoothstep(.24,.7,ink.b-ink.r);
  film=mix(film,vec3(.81,1.,.985),min(1.,marking));
  float ruling=1.-smoothstep(.09,.28,abs(fract((local.x-local.y)*.69)-.5));
  film+=vec3(.035,.07,.073)*ruling*(1.-face);
  frost=mix(frost,film,schematic);
 }
 float bands=cos(1.62*FRAGCOORD.y+line_phase*.43);
 frost*=.967+.033*bands;
 // The reading head climbs from the two engines to the nose of the same 2D hull.
 float k=local.y-46.+99.*focus;
 float front=exp(-abs(k)*.79)*step(focus,.99);
 frost+=vec3(.44,.71,.78)*front;
 float alpha=mix(.08,1.,smoothstep(-2.,2.,k));
 alpha=mix(alpha,1.,step(.997,focus));
 if(scanner) {
  // Unknowns use the outer footprint alone. No original color or surface
  // luminance is fed into the optical interference pattern.
  float row=floor(aperture.y*.4);
  float raster=.5+.5*cos(aperture.y*1.73);
  float y_scan=sin(line_phase*.78)*173.;
  float cut=exp(-abs(aperture.y-y_scan)*.055);
  vec3 ray=vec3(.35,.8,1.);
  if(unknown){
   vec2 key=vec2(floor(aperture.x*.375),row);
   vec3 h=fract(key.xyx*vec3(.1213,.1531,.1097)+floor(line_phase*4.)*.1537);
   h+=dot(h,h.yzx+19.19);
   float dot_noise=fract((h.x+h.y)*h.z);
   float band=.5+.5*cos(row*.187+line_phase);
   float film=.085+dot_noise*.19+.097*band+.19*cut;
   frost=ray*film*signal_gain;
   alpha*=.28+.47*raster+.12*dot_noise;
   if(abs(aperture.y)<mask_gap)alpha=0.;
  }else{
   float boundaries=clamp(fwidth(y)*1.55+fwidth(COLOR.a),.0,1.);
   frost=mix(vec3(.024,.109,.184),vec3(.53,.88,.99),smoothstep(.025,.82,e));
   frost+=ray*(.14*boundaries+.186*cut);
   frost=mix(frost,vec3(.87,.98,1.),.83*l);
   alpha*=.71+.19*raster+.074*cut;
  }
 }
 COLOR=vec4(frost,COLOR.a*opacity*alpha);
}
