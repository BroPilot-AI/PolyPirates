shader_type sky;
uniform float phase = 0.0;
uniform float dawn = 0.0;
uniform float flash = 0.0;
uniform float dive = 0.0;
float hash(vec2 p) {
 return fract(52.982 * fract(dot(p,vec2(.06711,.005837))));
}
float noise(vec2 p) {
 vec2 i=floor(p), f=fract(p); f=f*f*(3.-2.*f);
 return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
void sky(){
 vec3 dir=EYEDIR;
 vec3 sun=normalize(vec3(mix(.44,.18,dawn),mix(.24,.195,dawn),-1.0));
 float gap=distance(sun,dir);
 float y=max(dir.y,0.);
 vec3 rim=mix(vec3(.20,.39,.49),vec3(1.,.48,.175),dawn);
 vec3 top=mix(vec3(.014,.032,.094),vec3(.105,.41,.635),dawn);
 vec3 c=mix(rim,top,1.-exp(-y*4.6));
 c+=mix(vec3(.27,.39,.43),vec3(1.,.56,.17),dawn)*exp(-gap*6.);
 c+=(1.-smoothstep(.072,.075,gap))*mix(vec3(.88,1.,1.),vec3(2.,1.8,.92),dawn);
 vec2 p=dir.xz/(y+.16)*vec2(1.,2.4)+vec2(phase*.07,phase*.009);
 float n=noise(p)*.60+noise(p*2.23)*.27+noise(p*4.7)*.13;
 float cloud=smoothstep(.33,.42,n)*.42+smoothstep(.45,.48,n)*.37+smoothstep(.55,.56,n)*.21;
 float mask=smoothstep(.006,.12,y)*smoothstep(.056,.15,gap);
 c=mix(c,mix(vec3(.025,.038,.076),vec3(.82,.33,.23),dawn)*(.45+1.1*(1.-n)),cloud*mask*(1.-dawn*.36));
 c+=flash*vec3(.36,.55,.7)*(.27+cloud);
 vec3 deep=mix(vec3(.002,.015,.053),vec3(.014,.40,.45),smoothstep(-.54,.68,dir.y));
 float ray=pow(max(0.,sin(dir.x*26.-dir.y*8.+sin(phase)*.4)),6.)+pow(max(0.,sin(dir.x*48.-dir.y*15.+phase*.22)),12.);
 deep+=vec3(.06,.34,.31)*ray*.17*smoothstep(-.75,.6,dir.y);
 COLOR=mix(c*mix(.68,1.,dawn),deep*.63,dive);
}