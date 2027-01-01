shader_type spatial;
render_mode unshaded,cull_disabled;
uniform float phase = 0.;
uniform float dawn = 0.;
uniform float flash = 0.;
varying vec3 pos;
varying float rise;
void vertex(){
 vec2 p=VERTEX.xz;
 float t=phase*mix(1.,.48,dawn);
 float wave=sin(p.y*.79+p.x*.21+t*1.74)*.45+sin(p.x*.94-p.y*.52+t*1.62)*.28+sin(p.x*.48+p.y*1.27+t*2.2)*.18+sin(p.x*2.3-p.y*2.92+t*3.01)*.087;
 rise=wave;
 VERTEX.y+=mix(1.,.19,dawn)*wave;
 pos=VERTEX;
}
void fragment(){
 vec3 v=normalize(CAMERA_POSITION_WORLD-pos);
 vec3 n=normalize(cross(dFdy(pos),dFdx(pos)));
 if (n.y<0.) n=-n;
 float face=clamp(dot(v,n),.0,1.);
 float reflection=pow(1.-face,3.);
 vec3 light=normalize(vec3(.34,.19,-1.));
 float flare=pow(max(dot(reflect(-v,n),light),0.),65.);
 vec3 base=mix(vec3(.004,.037,.071),vec3(.005,.215,.274),dawn);
 vec3 sky=mix(vec3(.078,.231,.292),vec3(.58,.40,.24),dawn);
 vec3 col=mix(base,sky,reflection*.92)+mix(vec3(.02,.092,.10),vec3(.03,.26,.21),dawn)*max(rise,.0);
 col+=flare*mix(vec3(.7,1.,1.3),vec3(1.8,.96,.28),dawn);
 float foam=smoothstep(.51,.69,rise+sin(pos.x*6.+pos.z*8.)*.05);
 col=mix(col,vec3(.56,.76,.77),foam*.72);
 col+=vec3(.24,.46,.55)*flash*(.14+reflection);
 ALBEDO=col;
}