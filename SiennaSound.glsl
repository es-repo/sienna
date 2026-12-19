// Sienna | two faced by purc, 00:50 to 01:17
// Synthesized with oscillators, envelopes and noise. No sampled audio.
const float loopSeconds=27.;
const float beatSeconds=60./74.;
const float tauSound=6.28318530718;
float wave(float phase){return sin(tauSound*fract(phase));}
float dust(float n){
    vec3 p=fract(vec3(mod(n,113.),floor(n/113.),mod(n,59.))*vec3(.1031,.11369,.13787));
    p+=dot(p,p.yzx+19.19);
    return 2.*fract((p.x+p.y)*p.z)-1.;
}
// A sliding sine with a short pitched attack and a compressed low tail.
float thump(float t){
    if(t>=.26)return 0.;
    float a=min(t,.042);
    float phase=47.5*t+104.*a-1110.*a*a+.233*(1.-exp(-72.*t));
    phase+=.083*(1.-exp(-47.*max(0.,t-.042)));
    float body=wave(phase)+.13*wave(phase*3.)+.14*wave(phase*2.)*exp(-34.*t);
    float envelope=smoothstep(0.,.005,t)*(1.-smoothstep(.092,.178,t));
    return 1.49*envelope*body;
}
float snare(float t,float noiseA,float noiseB){
    if(t>=.38)return 0.;
    float strike=smoothstep(0.,.003,t);
    float phase=201.8*t+.36*(1.-exp(-197.*t));
    float shell=.39*wave(phase)*smoothstep(0.,.034,t)*(1.-smoothstep(.045,.1,t));
    float wires=(.298*noiseA-.083*noiseB)*exp(-10.*t);
    float crack=.238*noiseA*exp(-55.*t)+.137*wave(399.*t)*exp(-46.*t);
    return strike*(shell+wires+crack);
}
// Bar accents follow a four-bar break on a sixteenth-note grid.
float kickAge(float b){
    float u=mod(b,16.);
    float hit=u<1.75?0.:u<2.5?1.75:u<4.?2.5:u<6.25?4.:u<6.5?6.25:
              u<7.25?6.5:u<8.?7.25:u<10.5?8.:u<12.?10.5:u<14.5?12.:u<15.25?14.5:15.25;
    return (u-hit)*beatSeconds;
}
// A detuned pair of string oscillators and the bright upper partials.
vec2 stringPair(float t,float f,float phase,float spread){
    float flutter=.041*wave(.38*t+phase)+.025*wave(1.13*t+phase*.6);
    vec2 ramp=t*vec2(f-spread,f+spread)+vec2(phase,-phase)+flutter;
    vec2 tone=sin(tauSound*fract(ramp))+.58*sin(tauSound*fract(ramp*2.));
    tone+=.41*sin(tauSound*fract(ramp*3.))+.23*sin(tauSound*fract(ramp*4.));
    return tone;
}
float chord(float b,float start,float end){
    return smoothstep(start-.34,start+.21,b)*(1.-smoothstep(end-.34,end+.21,b));
}
vec2 strings(float t,float b){
    // The A and B shimmer over a moving lower voice. Crossfade the
    // voices across changes to leave the reverberation of the last one.
    float a=chord(b,-4.,3.5)+chord(b,16.,19.5)+chord(b,28.,32.);
    float c=chord(b,3.5,8.);
    float g=chord(b,8.,11.5)+chord(b,19.5,24.);
    float fs=chord(b,11.5,16.)+chord(b,24.,28.);
    vec2 bed=.037*stringPair(t,439.,.14,.12)+.04*stringPair(t,493.8,.23,.25);
    bed+=.026*stringPair(t,496.8,.67,.16)+.021*stringPair(t,738.55,.84,.66);
    bed+=(.033*a+.012*fs)*stringPair(t,246.3,.23,.41);
    bed+=(.026*a+.022*fs)*stringPair(t,184.65,.19,.14);
    bed+=(.033*c+.014*g)*stringPair(t,261.15,.47,.23);
    bed+=(.026*c+.035*g)*stringPair(t,391.5,.35,.45);
    bed+=.022*g*stringPair(t,293.45,.55,.19);
    bed+=.019*fs*(stringPair(t,277.1,.14,.59)+stringPair(t,164.45,.3,.26));
    bed+=.019*stringPair(t,878.,.61,.56)+.014*stringPair(t,985.6,.363,.66);
    bed+=.011*stringPair(t,123.35,.76,.27)*a;
    float passing=chord(b,2.8,3.8)+chord(b,10.9,11.7);
    bed+=.025*passing*stringPair(t,525.2,.71,1.68);
    vec2 choir=vec2(0.);
    for(int i=0;i<4;i++){
        float j=float(i);
        float pitch=.998+.0017*j;
        float wobble=.33*wave(.71*t+.46*j)+.18*wave(2.07*t+j*.312);
        vec2 phase=vec2(.14*j,.27*j+.42)+wobble;
        vec2 high=vec2(2973.3,2646.1)*t*(.997+.002*j)+phase;
        choir+=sin(tauSound*fract(high))+.67*sin(tauSound*fract(high.yx*1.497));
        choir+=.47*sin(tauSound*fract(phase+vec2(3449.,3477.2)*pitch*t));
        choir+=.36*sin(tauSound*fract(phase+vec2(7929.,9932.)*t*(.995+.003*j)));
    }
    return bed+.0155*(choir+.54*choir.yx);
}
vec2 mainSound(int samp,float time){
    float t=mod(time,loopSeconds);
    float b=(t-1.895)/beatSeconds;
    float n=mod(float(samp),1190700.);
    float w=dust(n),h=(w-dust(n-1.))*.707;
    // Wide, diffuse upper harmonics between the transients.
    float previous=dust(n-2.);
    float air=(w+1.72*dust(n-1.)+previous)*.43;
    vec2 pad=strings(t,b)+.024*vec2(air+.42*h,air-.33*h);
    vec2 mixLR=pad;
    if(b>=0.){
        float age=kickAge(b);
        float f=b<3.5?61.735:b<8.?65.407:b<11.5?49.:b<16.?46.25:
                b<19.5?61.735:b<24.?49.:b<28.?46.25:61.735;
        float start=b<3.5?0.:b<8.?3.5:b<11.5?8.:b<16.?11.5:b<19.5?16.:b<24.?19.5:b<28.?24.:28.;
        float p=f*((b-start)*beatSeconds);
        float bass=(f>55.?.261:.294)*(wave(p)+.16*wave(2.*p))*smoothstep(0.,.036,b-start);
        float hatTime=mod(b,.5)*beatSeconds;
        float hat=.128*h*smoothstep(.002,.019,hatTime)*exp(-24.*max(0.,hatTime-.021));
        float off=mod(b-.293,.5)*beatSeconds;
        hat+=.056*h*exp(-28.*off);
        float clap=snare(mod(b+1.,2.)*beatSeconds,air+.38*w,h);
        float duck=.55+.45*smoothstep(.03,.19,age);
        mixLR=thump(age)+clap+hat*vec2(.94,1.06)+duck*(bass+pad*1.16);
    }
    float seam=smoothstep(0.,.009,t)*(1.-smoothstep(loopSeconds-.009,loopSeconds,t));
    vec2 level=mixLR*1.08;
    return .97*seam*level/sqrt(1.+level*level);
}
