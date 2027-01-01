shader_type spatial;
render_mode unshaded;
uniform float phase;
varying vec2 ground;
void vertex(){ground=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
void fragment(){
 vec2 p=ground;
 float speck=fract(453.21*fract(dot(floor(p*215.),vec2(.13371,.005837))));
 float line=p.y+1.42+.23*sin(p.x*3.4)+sin(phase*2.2)*.37+.03*cos(32.*p.x+phase*4.);
 vec3 dry=vec3(.72,.384,.149)+.038*speck;
 vec3 wet=vec3(.37,.175,.095)+.012*speck;
 vec3 sand=mix(wet,dry,smoothstep(-.36,.48,p.y+.62+.21*sin(p.x*4.)));
 sand=mix(sand,vec3(.125,.37,.38),.68*(1.-smoothstep(-.5,.0,line)));
 sand=mix(sand,vec3(.91,.80,.64),(1.-smoothstep(.0,.032,abs(line)))*.73);
 float shade = smoothstep(.056,.079,length(p-vec2(.004,.004)));
 float halo = smoothstep(.06,.13,length(p-vec2(.008,.006)));
 sand*=.4+.43*shade+.17*halo;
 float dunes = sin(p.y*81.+sin(p.x*20.)*1.7)*sin(p.y*11.+p.x*16.);
 ALBEDO=sand*(.94+.035*dunes);
}