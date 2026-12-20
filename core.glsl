// SIENNA    /    interactive studio portrait
// One Image pass. Y is down, Z towards the lens. No texture inputs.
// Units are relative to the eye separation (about 104 units).
#ifndef AA
#define AA 2
#endif
#ifndef PITCH
#define PITCH 0.
#endif
#ifndef YAW
#define YAW openingYaw
#endif
// Fixed controls take precedence over the standalone performance.
#if !defined(SMILE) && !defined(BROWS) && !defined(MOUTH) && !defined(SIENNA_NATIVE)
#define SIENNA_AUTO_FACE
#endif
// 0 = neutral, 1 = reference smile, 2 = full laugh.
#ifndef SMILE
#define SMILE 1.
#endif
// A negative value couples the lip opening to the smile.
#ifndef MOUTH
#define MOUTH -1.
#endif
#ifndef BROWS
#define BROWS 0.
#endif
#ifndef MOTION_TIME
#ifdef SIENNA_NATIVE
#define MOTION_TIME 0.
#else
#define MOTION_TIME iTime
#endif
#endif
#ifndef MODE
#define MODE 0
#endif
// Choose 0 for moonlight, 1 for city lights or 2 for a neutral studio.
#ifndef BACKDROP
#ifdef SIENNA_VIEWER
#define BACKDROP backdropMode
#else
#define BACKDROP 0
#endif
#endif
// Eye size in the Image pass ranges from 0. (original) to 1. (cartoon).
#ifndef BIG_EYES
#ifdef SIENNA_VIEWER
#define BIG_EYES eyeSizeControl
#else
#define BIG_EYES 0.
#endif
#endif
const float PI=3.14159265;
float sat(float x){return clamp(x,0.,1.);}
float sq(float a){return a*a;}
float ramp(float a,float b,float x){return sat((x-a)/(b-a));}
float S(float a,float b,float x){float q=ramp(a,b,x);return q*q*(3.-2.*q);}
float bell(float a){return exp(-a*a);}
float G(float x,float y){return exp(-x*x-y*y);}
float softMin(float a,float b,float w){
    return min(a,b)-.25*sq(max(0.,w-abs(a-b)))/w;
}
float softMax(float a,float b,float w){return -softMin(-a,-b,w);}
vec2 turn(vec2 p,float a){
    float s=sin(a),c=cos(a);
    return vec2(p.x*c-p.y*s,p.y*c+p.x*s);
}
float hash(vec2 p){
    vec3 p3=fract(p.xyx*vec3(.1031,.11369,.13787));
    p3+=dot(p3,p3.yzx+19.19);
    return fract((p3.x+p3.y)*p3.z);
}
float noise(vec2 p){
    vec2 f=fract(p),k=floor(p);
    f=f*f*(3.-2.*f);
    return mix(mix(hash(k),hash(k+vec2(1,0)),f.x),mix(hash(k+vec2(0,1)),hash(k+1.),f.x),f.y);
}
float grain(vec2 p){return 2.*noise(p)-1.;}
float ell(vec3 p,vec3 r){
    vec3 v=p/r;
    float k=length(v);
    return k*(k-1.)/max(.0001,length(v/r));
}
// The skull, neck and shoulders share a vertical axis. Orbit the camera
// around that axis. Open at the centre of the frontal view.
const float openingYaw=0.;
#define pivot vec3(159,251,0)
// Shared by the ocean background and the reflected light on the subject.
vec2 moonCenter(){return vec2(pivot.x-146.,127.);}
#ifdef SIENNA_NATIVE
#define CAMERA_STATE thread_local
#else
#define CAMERA_STATE
#endif
CAMERA_STATE vec3 rightAxis,downAxis,eyeAxis,lookAxis;
CAMERA_STATE float magnification,pixelWidth,studioTime;
CAMERA_STATE bool livePass;
CAMERA_STATE float lipPull,lipPart,cheekLift,smileWidth,laugh;
CAMERA_STATE float jawDrop,lipDrop,cornerDrop;
CAMERA_STATE float browUp,browDown,eyeSize;
// Smile, brow lift and lip opening travel together. Pick a new intention
// per beat, never per frame. Cooler moments separate the broader smiles.
vec3 faceTarget(float key,float seed){
    vec2 k=vec2(key,seed);
    float a=hash(k+2.34),b=hash(k+53.1),c=hash(k+13.6);
    // Offset successive choices to avoid several near-identical poses in a row.
    float mood=fract(.382*(key-1.)+.08+.32*(hash(k+76.1)-.5));
    if(key==1.||mood<.26)
        return vec3(.08+.31*a,-.18+.31*b,0.);
    if(mood<.5)
        return vec3(.13+.32*a,.32+.32*b,.08+.15*c);
    if(mood<.76)
        return vec3(.46+.27*a,-.13+.3*b,.08+.24*c);
    return vec3(.81+.19*a,.02+.28*b,.4+.16*c);
}
vec3 autoExpression(float t,float seed,vec3 initial){
    // Vary the pace without advancing the clock on pause or tab return.
    float beat=(t+.33*(sin(t*.83+seed)-sin(seed)))/2.27;
    float key=floor(beat),u=fract(beat);
    vec3 current=key<.5?initial:faceTarget(key,seed);
    vec3 nextPose=faceTarget(key+1.,seed);
    // When the brows lift in surprise, part the lips just after them.
    // In a smile the corners lead instead. Unwind the jaw first on release.
    float surprise=S(.24,.46,nextPose.y)*S(.58,.3,nextPose.x);
    float delay=nextPose.z>current.z?mix(.07,-.038,surprise):-.04;
    float pull=S(-.06,.36,nextPose.x-current.x);
    vec3 ease=vec3(S(.21-.042*pull,.8-.09*pull,u),
                   S(.14-.05*surprise,.54-.056*surprise,u),S(.21+delay,.75+delay,u));
    vec3 pose=mix(current,nextPose,ease);
    // A brief brow accent settles before the mouth. Let an open jaw
    // relax a little while the smile is held.
    pose.y+=.109*S(.18,.43,u)*S(.77,.43,u)*S(-.12,.22,nextPose.y-current.y);
    pose.z*=1.-.14*S(.66,.81,u)*S(1.,.81,u);
    return pose;
}
void expression(float amount,float brows,float mouth){
    browUp=sat(brows);
    browDown=sat(-brows);
    // Mouth corners move first. The lips part later, while the
    // cheek pads gradually compress the lower eyelids.
    float s=sat(amount);
    lipPull=s*(1.32-.32*s);
    lipPart=S(.18,1.,s);
    lipPart+=.34*lipPart*(1.-lipPart);
    // A second expression starts at the reference pose. The cheeks and
    // corners lead the jaw, then ease into its full excursion.
    float t=sat(amount-1.);
    float release=t*t*(3.-2.*t);
    laugh=mix(t,release,.52);
    cheekLift=mix(s,S(.075,1.,s),.7)+.49*laugh;
    // At 55% the lips part to the reference smile. Further opening
    // comes mainly from the mandible. Relaxed lips expose less enamel.
    float opening=mouth<0.?.55*lipPart+.45*release:sat(mouth);
    lipPart=sat(opening/.55);
    float extra=max(0.,(opening-.55)/.45);
    float relaxed=sq(1.-lipPull)*lipPart;
    lipDrop=(13.8+9.4*laugh)*extra+5.2*relaxed;
    jawDrop=lipDrop+.54*lipPart*(1.-lipPart);
    cornerDrop=4.8*extra+1.6*relaxed-(4.2+5.3*extra)*laugh;
    smileWidth=mix(40.7,49.16,lipPull)-extra*(4.1-2.6*lipPull)-1.7*relaxed+4.65*laugh;
}
// Rotate about the joint below the skull. The camera, torso and lights
// stay in world space. Use the inverse basis when sampling the head SDF.
CAMERA_STATE vec3 headX,headY,headZ,headEye;
CAMERA_STATE float blink;
CAMERA_STATE vec2 breath;
// A shorter inhale, a longer release and a gentle change of pace.
// Sample the same cycle slightly later at the shoulder girdle.
float respiration(float t){
    float phase=fract(.219*t+.018*sin(.91*t)+.012*sin(.37*t));
    float volume=S(0.,.418,phase)*S(1.,.418,phase);
    return volume*(.93+.07*sin(.73*t));
}
void poseTorso(float t){
    breath=vec2(respiration(t),respiration(max(0.,t-.135)));
}
const vec3 jointPivot=vec3(159.,286.,-14.);
vec3 rotateHead(vec3 d){return headX*d.x+headY*d.y+headZ*d.z;}
vec3 headDir(vec3 d){return vec3(dot(d,headX),dot(d,headY),dot(d,headZ));}
float blinkAt(float t){
    return S(0.,.096,t)*S(.335,.151,t);
}
float glance(float t,float hold){
    return S(0.,.093,t)*S(hold+.14,hold,t);
}
// Both eyes acquire the same target, make a small correction and settle
// back on the lens. Vary onset, direction and dwell time independently.
vec2 autoGaze(float t,float seed){
    float key=floor(t/2.68);
    vec2 k=vec2(key,seed);
    float age=t-2.68*key-(.53+.85*hash(k+24.6));
    float hold=.34+.68*hash(k+41.8);
    if(age<=0.||age>=hold+.14)return vec2(0.);
    float a=6.2831853*hash(k+65.5);
    float extent=.57+.43*hash(k+36.2);
    vec2 target=vec2(.188*cos(a),.103*sin(a))*extent;
    vec2 correction=vec2(-.14*target.x,.014*cos(2.*a));
    return (target+correction*S(.22,.30,age))*glance(age,hold);
}
// Steady-state solution of a damped spring driven by one head harmonic.
// Evaluate from time alone so a still matches playback at any frame rate.
float spring(float s,float c,float ratio,float damping){
    float a=1.-ratio*ratio,b=2.*damping*ratio;
    return (a*s-b*c)/(a*a+b*b);
}
vec4 harmonic(float t,float w){
    float s=sin(t*w),c=cos(t*w);
    // Head, upper locks, hanging ends and filtered negative acceleration.
    return vec4(s,spring(s,c,w/4.6,.74),spring(s,c,w/2.76,.63),
                w*w*spring(s,c,w/6.52,.41));
}
CAMERA_STATE vec3 bendNeck,bendEnds;
CAMERA_STATE vec2 ringDrive,dropAngles;
CAMERA_STATE vec3 chainSlide;
vec2 poseHead(float t){
    vec4 pan=.049*harmonic(t,1.12)+.028*harmonic(t,.53)+.009*harmonic(t,1.94);
    vec4 pitch=.025*harmonic(t,1.49)+.014*harmonic(t,.62)-.008*harmonic(t,2.63);
    vec4 tilt=.029*harmonic(t,.85)-.017*harmonic(t,1.37);
    float yaw=pan.x,nod=pitch.x,roll=tilt.x;
    vec3 headAngles=vec3(yaw,nod,roll);
    // Express both bends relative to the rotating skull. At the ends
    // gravity and contact with the back absorb most of the tilt.
    float start=S(0.,.61,t);
    bendNeck=(vec3(pan.y,pitch.y,tilt.y)-headAngles)*start;
    bendEnds=(vec3(.63*pan.z,.22*pitch.z,.18*tilt.z)-headAngles)*start;
    ringDrive=vec2(pan.w,pan.y-yaw)*start;
    float cy=cos(yaw),sy=sin(yaw),cn=cos(nod),sn=sin(nod);
    float cr=cos(roll),sr=sin(roll);
    vec3 right=vec3(cy,0.,-sy);
    vec3 down=vec3(-sy*sn,cn,-cy*sn);
    headX=cr*right+sr*down;
    headY=cr*down-sr*right;
    headZ=vec3(sy*cn,sn,cy*cn);
    float phase=mod(t,22.8);
    // A rapid double blink, then a longer, softer closure.
    blink=blinkAt(phase-2.12)+blinkAt(1.11*(phase-6.21))+blinkAt(1.22*(phase-9.34))
         +blinkAt(1.34*(phase-9.86))+blinkAt(.88*(phase-15.2))+blinkAt(1.06*(phase-19.68));
    return vec2(.009*sin(2.21*t),.006*sin(1.77*t));
}
void camera(){
    eyeSize=sat(float(BIG_EYES));
    float a=YAW;
    float b=PITCH;
    magnification=1.;
    livePass=false;
#ifdef SIENNA_VIEWER
    expression(smileControl,browControl,mouthControl);
    a=openingYaw+viewPose.x;
    b=viewPose.y;
    magnification=viewPose.z;
    livePass=fastPass!=0;
    float time=motionTime;
#else
    float time=MOTION_TIME;
#ifdef SIENNA_AUTO_FACE
    vec3 face=autoExpression(time,0.,vec3(1.,0.,.55));
    expression(face.x,face.y,face.z);
#else
    expression(SMILE,BROWS,MOUTH);
#endif
#ifndef SIENNA_NATIVE
    // In a standalone Image pass the centre of the mouse pad is the
    // original view. Use absolute click coordinates after releasing.
    if(abs(iMouse.z)+abs(iMouse.w)>.001){
        vec2 m=clamp(iMouse.xy/iResolution.xy,vec2(0.),vec2(1.))-.5;
        a=openingYaw-m.x*2.*PI;
        b=1.02*m.y;
    }
#endif
#endif
    studioTime=time;
    vec2 shift=poseHead(time);
    poseTorso(time);
    chainSlide=vec3(0.);
    dropAngles=vec2(0.);
#ifdef SIENNA_VIEWER
    // The viewer integrates relative angles from user input once per
    // frame. Add them in head space to the deterministic idle motion.
    bendNeck.xy+=hairSwing.xy;
    bendEnds.xy+=hairSwing.zw;
    // Slide along the chest. The pendant can swing out from the skin,
    // but the chest arrests its inward travel.
    chainSlide=vec3(necklaceSwing.x,turn(vec2(necklaceSwing.y,0.),.366));
    dropAngles=vec2(necklaceSwing.z,max(0.,necklaceSwing.w)+.42*sq(necklaceSwing.z));
#endif
    float ca=cos(a),sa=sin(a),cb=cos(b),sb=sin(b);
    rightAxis=vec3(ca,0.,-sa);
    downAxis=vec3(-sa*sb,cb,-ca*sb);
    eyeAxis=vec3(sa*cb,sb,ca*cb);
    // Aim at the lens over the central arc. Ease into the eye's
    // rotation limits in profile and bring the gaze home behind the head.
    headEye=headDir(eyeAxis);
    float pan=atan(headEye.x,headEye.z);
    float elevation=atan(headEye.y,length(headEye.xz));
    float yaw=sign(pan)*softMin(abs(pan)*.848,.576,.296)*S(-.96,-.19,headEye.z);
    float tilt=sign(elevation)*softMin(abs(elevation)*.773,.304,.19);
    yaw+=shift.x*S(-.25,.55,headEye.z);
    tilt+=shift.y;
    // Manual gaze is relative to the skull and stays put on orbit.
    // Positive X and Y mean right and down in the straight-on view.
#ifdef SIENNA_VIEWER
    vec3 target=gazeControl;
#elif defined(GAZE)
    vec3 target=vec3(GAZE,1.);
#elif defined(SIENNA_AUTO_FACE)
    vec3 target=vec3(autoGaze(time,0.),0.);
#else
    vec3 target=vec3(0.);
#endif
    if(target.z>.5){
        vec2 aim=target.xy/max(1.,length(target.xy));
        yaw=.505*aim.x+.17*shift.x;
        tilt=.284*aim.y+.17*shift.y;
    }else{
        // When following the camera, only add glances within the range
        // still available to the eyes as the head turns away from it.
        yaw+=target.x*S(.61,.33,abs(yaw))*S(-.12,.69,headEye.z);
        tilt+=target.y*S(.33,.17,abs(tilt))*S(-.28,.28,headEye.z);
        // Larger globes cover the same visible width in a shorter turn.
        // Ease off automatic tracking before a pupil hits the outer lid.
        yaw*=1.-.295*eyeSize*S(.035,.52,abs(yaw));
        tilt*=mix(1.,.83,eyeSize);
    }
    lookAxis=vec3(sin(yaw)*cos(tilt),sin(tilt),cos(yaw)*cos(tilt));
}
vec3 viewDir(vec3 v){return vec3(dot(rightAxis,v),dot(downAxis,v),dot(eyeAxis,v));}
vec3 modelDir(vec3 v){return rightAxis*v.x+downAxis*v.y+eyeAxis*v.z;}
vec3 project(vec3 p){return pivot+viewDir(p-pivot);}
vec3 localPoint(vec3 p){
    return headDir(p-jointPivot)+(jointPivot-vec3(pivot.x,2.,0.));
}
vec3 headPoint(vec3 h){
    return jointPivot+rotateHead(h-(jointPivot-vec3(pivot.x,2.,0.)));
}
vec3 worldDir(vec3 d){return viewDir(rotateHead(d));}
