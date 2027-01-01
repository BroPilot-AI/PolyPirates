shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never, specular_schlick_ggx;

uniform vec3 glass_tint : source_color = vec3(0.77, 0.925, 0.945);
uniform float glass_ior = 1.51;
uniform float polish = 0.14;
varying vec2 face;

// The impact is hidden by the cut. The fracture belongs to the lens, not the dial.
uniform bool damaged = false;

// Coordinates are fractions of the lens radius. Width falls to zero at each tip.
float fissure(vec2 p, vec2 a, vec2 b, float w0, float w1) {
    vec2 axis = b-a;
    float t = clamp(dot(p-a,axis)/dot(axis,axis),0.0,1.0);
    return length(p-a-axis*t)-mix(w0,w1,t);
}

float fracture(vec2 p) {
    vec2 a = vec2(.465,-.906);
    vec2 b = vec2(.435,-.784);
    vec2 c = vec2(.462,-.749);
    vec2 d = vec2(.398,-.672);
    vec2 e = vec2(.373,-.592);
    vec2 f = vec2(.302,-.558);
    vec2 g = vec2(.315,-.510);
    vec2 h = vec2(.243,-.421);
    float dist = fissure(p,a,b,.009,.006);
    dist=min(dist,fissure(p,b,c,.006,.0056));
    dist=min(dist,fissure(p,c,d,.0056,.0052));
    dist=min(dist,fissure(p,d,e,.0052,.0047));
    dist=min(dist,fissure(p,e,f,.0047,.004));
    dist=min(dist,fissure(p,f,g,.004,.0036));
    dist=min(dist,fissure(p,g,h,.0036,.0027));
    dist=min(dist,fissure(p,h,vec2(.174,-.295),.0027,0.0));
    vec2 i = vec2(.511,-.543);
    vec2 j = vec2(.532,-.492);
    dist=min(dist,fissure(p,e,i,.0037,.003));
    dist=min(dist,fissure(p,i,j,.003,.002));
    dist=min(dist,fissure(p,j,vec2(.682,-.420),.002,0.0));
    vec2 k=vec2(.318,-.792);
    dist=min(dist,fissure(p,b,k,.0033,.0018));
    dist=min(dist,fissure(p,k,vec2(.238,-.864),.0018,0.0));
    return dist;
}

void vertex() {
    face = VERTEX.xz / 0.05755;
}

void fragment() {
    float radius = length(face);
    vec3 n = normalize(NORMAL);
    vec3 r = normalize((INV_VIEW_MATRIX * vec4(reflect(-VIEW,n),0.)).xyz);
    float facing = clamp(dot(n, VIEW),0.,1.);
    float f0 = pow((glass_ior-1.)/(glass_ior+1.),2.);
    float fresnel = f0 + (1.-f0)*pow(1.-facing,4.);
    float shoulder = smoothstep(0.76,1.,radius);
    float rim = smoothstep(0.94,0.98,radius);
    // A broad strip of sky and a narrow streak reflect across the curved crystal.
    float stripe = dot(r,normalize(vec3(0.79,0.13,-0.55)));
    float sky = smoothstep(-0.155,-0.121,stripe) * (1.-smoothstep(0.04,0.26,stripe));
    float streak = 1.-smoothstep(0.014,0.033,abs(stripe+0.214));
    float glimmer = pow(max(0.,dot(r,normalize(vec3(-0.38,0.88,-0.32)))),120.);
    float strength = (0.095*sky+0.135*streak+0.145*glimmer)*(0.52+0.48*radius);
    float edge = (0.085*shoulder+0.19*rim)*(0.7+0.30*cos(atan(face.y,face.x)*2.+r.x*3.));
    ALBEDO = glass_tint*mix(0.56,0.93,sky);
    ROUGHNESS = polish;
    SPECULAR = 0.23;
    EMISSION = vec3(0.37,0.61,0.73)*(0.09+0.28*sky+glimmer*0.68+0.33*streak+0.24*rim);
    ALPHA = clamp(0.017+0.52*fresnel+edge+strength,0.,0.76);
    float pixel = max(length(dFdx(face)),length(dFdy(face)));
    if (damaged && radius < 1.0 && face.x > .13 && face.x < .73 && face.y < -.25) {
        float aa = max(.0006, .6*pixel);
        vec2 offset = vec2(.0063,.0028);
        float dark = 1.-smoothstep(-aa,aa,fracture(face-offset));
        float bright = 1.-smoothstep(-aa,aa,fracture(face));
        float falloff = smoothstep(.28,.55,radius) * (1.-smoothstep(.945,1.,radius));
        // Keep the steep-angle shimmer narrow so the markings stay legible.
        float shine = .58+.42*pow(max(0.,dot(r,normalize(vec3(.45,.83,-.29)))),5.);
        float shadow = .77*dark*falloff;
        float glint = bright*falloff*shine;
        ALBEDO = mix(ALBEDO, vec3(.012,.026,.035),shadow);
        EMISSION *= 1.-shadow;
        ALBEDO = mix(ALBEDO,glass_tint,glint);
        EMISSION += vec3(.39,.65,.71)*glint;
        ALPHA = max(ALPHA,max(shadow,glint*.94));
    }
}
