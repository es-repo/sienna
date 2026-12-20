// Render motion at the player's full pixel dimensions.
// The panel's Pause retains its existing 1080p still limit.
vec2 resolutionForPortrait(){
    bool still=texelFetch(iChannel0,ivec2(4,0),0).x>.5&&iMouse.z<=0.;
    if(!still||iResolution.y<=1080.)return iResolution.xy;
    return floor(iResolution.xy*(1080./iResolution.y));
}
// The panel and controls use Buffer A in iChannel0.
// Drag portrait to orbit. Click SIENNA to hide the controls.
// Use the native Shadertoy capture control for stills.
vec4 rig(int n){return texelFetch(iChannel0,ivec2(n,0),0);}
vec3 viewPose,gazeControl;
vec4 hairSwing,hoopSwing,necklaceSwing;
vec2 modelOffset;
int fastPass,backdropMode;
float eyeSizeControl,smileControl,motionTime,browControl,mouthControl;
#define SIENNA_VIEWER
#define MODE 0
#define AA 2
vec2 renderSize;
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
    vec4 x=vec4(k.x,k.x+1.,k.x,k.x+1.);
    vec4 y=vec4(k.y,k.y,k.y+1.,k.y+1.);
    vec4 u=fract(x*.1031),v=fract(y*.11369),w=fract(x*.13787);
    vec3 a0=vec3(u.x,v.x,w.x),a1=vec3(u.y,v.y,w.y),a2=vec3(u.z,v.z,w.z),a3=vec3(u.w,v.w,w.w);
    vec4 m=vec4(dot(a0,a0.yzx+19.19),dot(a1,a1.yzx+19.19),dot(a2,a2.yzx+19.19),dot(a3,a3.yzx+19.19));
    u+=m;v+=m;w+=m;
    vec4 a=fract((u+v)*w);
    return mix(mix(a.x,a.y,f.x),mix(a.z,a.w,f.x),f.y);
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
        vec2 m=clamp(iMouse.xy/renderSize.xy,vec2(0.),vec2(1.))-.5;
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

// Anterior cross sections. Width follows temple, cheek arch, masseter
// and jaw in turn. The back of the cranium has its own curved surface.
vec4 section(float y){
    float top=sqrt(max(.0001,1.-sq(min(0.,(y-173.)/113.))));
    // Let the temples flow into a modest arch. Keep the width at
    // the jaw angle independent of the front projection of the chin.
    float width=104.5+.6*bell((y-157.)/42.)-5.08*bell((y-223.)/30.)
                -3.54*S(205.,303.,y)+1.17*bell((y-265.)/28.)
                -10.25*S(258.,339.,y)-12.19*S(304.,381.,y)-38.56*S(331.,415.,y);
    float side=5.+14.*S(135.,202.,y)+11.5*bell((y-229.)/47.)
                -4.*S(268.,317.,y)+55.*S(309.,411.,y);
    float front=116.+4.46*bell((y-198.)/41.)-3.62*S(196.,119.,y)-5.*S(200.,271.,y)
            -2.16*bell((y-298.)/23.)-3.71*S(334.,367.,y)-6.69*S(380.,407.,y);
    front-=1.23*S(342.,368.,y);
    float rear=105.-55.*S(168.,308.,y);
    return vec4(width*top,side,(front-side)*top,rear*top);
}

float vault(vec3 p){
    vec3 q=p-vec3(0,183.,-14.);
    // The parietal eminences sit above and behind the ears. Flatten
    // the vertex a little and turn the occiput in toward the nape.
    float high=S(184.,73.,p.y);
    float parietal=G((p.y-161.)/65.,(p.z+48.)/76.);
    q.z+=5.1*bell((q.y-26.)/51.)+3.3*bell((q.y+42.)/56.);
    q.z-=4.3*S(209.,274.,p.y);
    float width=101.+4.3*parietal+5.1*high;
    return ell(q,vec3(width,127.,122.5+5.7*high));
}

// Brow position drives both the ridge in the skin and the hairs.
float browShift(float px){
    float x=abs(px);
    float u=S(16.,83.,x);
    float lift=eyeSize*(5.1+2.5*bell((x-50.)/25.));
    // One arch leads slightly during the lift. Both settle at full travel.
    float lead=3.3*browUp*(1.-browUp)*clamp(px/41.,-1.,1.);
    return lead-lift+browDown*(10.6-9.4*u)-browUp*(11.3+4.1*bell((x-44.)/23.)-5.8*u);
}
// The cheek on the higher lip corner engages first. Use the same lift
// from the smile fold to the eyelid, including its fine creases.
float cheekDrive(float px){
    return cheekLift-.22*clamp(px/44.,-1.,1.)*lipPull*(1.-lipPull);
}
float browGather(float x){return 5.3*browDown*S(59.,17.,x);}
float forehead(vec2 p){
    float x=abs(p.x),y=p.y;
    // Creases bunch towards the lifted brow. Stagger the ends and
    // leave a shallower, shorter fold nearest the hairline.
    float arc=y+.0034*x*x+.49*sin(.17*p.x)+.23*sin(.081*p.x+1.);
    float folds=bell((arc-172.+3.*browUp)/1.57)*bell((p.x-2.)/51.);
    folds+=.77*bell((arc-162.+2.2*browUp-.53*sin(.112*p.x))/1.73)*bell((p.x+4.)/47.);
    folds+=.35*bell((arc-153.4+1.5*browUp+.64*sin(.09*p.x))/1.94)*bell(x/39.);
    float lift=-.326*browUp*(.34+.66*browUp)*folds;
    if(browDown==0.)return lift;
    // Inward pull gathers skin at the inner brow. The two furrows
    // taper above the bridge and a short transverse fold forms below.
    float v=y-207.-.9*sign(p.x);
    float u=x-8.9+.21*v+1.25*browDown+.34*sin(.27*v+.4*p.x);
    float gather=1.98*G((softMax(-p.x,p.x,12.)-14.)/9.4,(y-216.)/12.);
    float crease=G(u/2.53,v/12.8)*S(0.,4.,x);
    float root=G((p.x-.75)/11.7,(y-222.3+.0031*x*x-.38*sin(.33*p.x))/2.28);
    return lift+browDown*(gather-(.48+.55*browDown)*crease-.49*browDown*root);
}
// Both lids meet at the canthi. Cheek compression mostly lifts the
// lower arc, with a smaller movement of the upper lid and lashes.
// Use the same corner positions for the two lids, wet rim and lash roots.
float eyeStart(){return mix(24.,18.5,eyeSize);}
float eyeWidth(){return mix(50.,62.,eyeSize);}
vec4 lids(vec2 p){
    float t=(abs(p.x)-eyeStart())/eyeWidth();
    float u=sat(t),s=sign(p.x);
    float arch=pow(max(.00001,4.*u*(1.-u)),mix(.81,.66,eyeSize));
    float line=243.19-5.79*u-.38*s-.75*bell((u-.054)/.047);
    float upper=line-(5.17+.176*s)*arch*(1.27-.55*u)+.5*bell((u-.09)/.075);
    float lower=line+3.51*arch*(1.08-.07*u)+.51*bell((u-.082)/.07);
    float cheek=cheekDrive(p.x);
    upper-=(1.-cheek)*arch*(1.15-.33*u);
    lower+=(1.-cheek)*arch*(1.77+1.48*u);
    // Widen the opening over the same globe. The canthi remain pinned.
    upper+=arch*(browDown*(2.91-1.02*u)-browUp*(5.21-.44*cheekLift));
    lower+=arch*(1.19*browUp-1.01*browDown);
    float follow=lookAxis.y*arch;
    upper+=16.9*follow-.61*arch*abs(lookAxis.x);
    lower+=14.69*follow+.92*arch*abs(lookAxis.x);
    // The upper lid sweeps over the cornea while the lower one rises
    // slightly. Both margins meet on the same bowed line.
    float closed=mix(upper,lower,.838)-.37*arch;
    // Morph in a common corner-to-corner coordinate before blinking.
    // Both lids and their lashes meet on one seam at every size.
    float wideLine=244.5-8.8*u-.32*s;
    float lift=18.25-2.65*cheekLift+4.35*browUp-6.2*browDown;
    float wideTop=wideLine-arch*(lift*(1.14-.28*u)-21.*lookAxis.y);
    float wideLow=wideLine+arch*((13.45-5.3*cheekLift+1.4*browUp-1.9*browDown)
                                  *(.9+.2*u)+14.*lookAxis.y);
    upper=mix(upper,wideTop,eyeSize);
    lower=mix(lower,wideLow,eyeSize);
    closed=mix(closed,wideLine+arch*(6.8-3.1*cheekLift+5.5*lookAxis.y),eyeSize);
    // Cheek compression raises the lower rim more than the upper lid
    // descends. Squeeze the remaining gap so brow and gaze still work.
    float squeeze=laugh*max(0.,lower-upper)*(.29+.16*u);
    upper+=.35*squeeze;
    lower-=.65*squeeze;
    closed-=.65*squeeze;
    return vec4(t,mix(upper,closed,blink),mix(lower,closed,blink),mix(line,wideLine,eyeSize));
}
float aperture(vec4 l,float y){
    return min(min(y-l.y,l.z-y),eyeWidth()*min(l.x,1.-l.x));
}
vec3 eyeCenter(float side){
    return mix(vec3(50.85*side,240.13-.39*side,80.13),
               vec3(49.5*side,238.6-.32*side,72.),eyeSize);
}
vec3 gaze(float side){return normalize(lookAxis-vec3(mix(.055,.078,eyeSize)*side,-.001,0.));}
float eyeRadius(){return mix(24.5,37.5,eyeSize);}
float corneaRadius(){return mix(15.5,27.8,eyeSize);}
float corneaOffset(){return mix(10.43,11.85,eyeSize);}
// Let the enlarged outer rim turn back into the temple with the face.
// Remove this depth change again when evaluating the refracted iris.
float templeDepth(float x){
    // Keep the outer corner behind the canthus at either eye size.
    // The same slope positions the lashes and the refracted iris.
    return mix(7.35*S(66.5,78.2,abs(x)),10.2*S(61.,86.,abs(x)),eyeSize);
}
float globe(vec2 p){
    float s=sign(p.x);
    vec3 c=eyeCenter(s);
    vec2 d=p-c.xy;
    // Continue the sclera into the tear duct, where the caruncle fills
    // the space between the globe and the inner corner.
    d.x=softMax(d.x*s,mix(-10.5,-14.5,eyeSize),10.5);
    d.x=mix(d.x,softMin(d.x,32.5,6.),eyeSize);
    float sclera=c.z+sqrt(softMax(101.,sq(eyeRadius())-dot(d,d),85.))+3.24*S(43.,22.,abs(p.x));
    vec3 cap=c+corneaOffset()*gaze(s);
    vec2 q=p-cap.xy;
    float cap2=sq(corneaRadius())-dot(q,q);
    float cornea=cap.z+sqrt(max(4.,cap2))+.25*min(0.,cap2-4.);
    return softMax(sclera,cornea,.91)-templeDepth(p.x);
}
float orbit(vec2 p,float base){
    vec4 l=lids(p);
    float u=l.x,top=l.y-p.y,low=p.y-l.z;
    // Move the support of the orbit with the aperture. The temple rolls
    // back around the outer corner as the eye grows.
    float along=S(mix(-.13,-.132,eyeSize),mix(.24,.17,eyeSize),u)
               *S(mix(1.24,1.19,eyeSize),mix(.785,.982,eyeSize),u);
    float corner=mix(.87,1.,eyeSize)*(S(.81,1.04,u)+S(.15,-.075,u));
    top=mix(top,l.w-p.y-3.4,corner);
    low=mix(low,p.y-l.w-2.6,corner);
    float span=along*S(mix(21.8,19.,eyeSize),mix(-1.9,.5,eyeSize),max(top,low));
    float roll=1.26+1.23*bell((top-1.8)/3.28)+.31*bell((low-1.)/2.2);
    float rim=1.53+1.04*bell((top-1.6)/3.1)+.41*bell((low-1.35)/2.12);
    float z=mix(base,globe(p)+mix(roll,rim,eyeSize),span);
    float closure=blink*(1.-eyeSize);
    float lidArc=bell((u-.49)/.39);
    float fold=top-mix(7.6,6.3,eyeSize)-mix(1.2,1.6,eyeSize)*sin(u*mix(3.14,PI,eyeSize))
                    -mix(5.6,9.,eyeSize)*blink;
    fold=mix(fold,l.w-p.y-7.7-4.1*lidArc,closure);
    float relief=mix(.6*bell((top-4.2)/2.83),.58*bell((top-3.8)/2.85),eyeSize);
    z+=along*(1.-corner)*(relief-mix(.98,.87,eyeSize)*bell(fold/(1.92+.5*closure)));
    // The lower lid wraps the globe and is supported by the cheek pad.
    float dx=abs(p.x)-50.;
    float cheek=106.65-.175*dx-.0072*dx*dx+.132*low-(1.-cheekLift)*(1.62+.064*low);
    cheek=mix(cheek,108.-.162*dx-.007*dx*dx+.108*low-2.*(1.-cheekLift),eyeSize);
    float pad=softMax(z,cheek,mix(3.8,4.,eyeSize))
              -(1.-eyeSize)*mix(.13,.44,cheekLift)*bell((low-6.2)/2.6);
    float support=S(mix(-.1,0.,eyeSize),mix(6.9,8.,eyeSize),low)*S(24.,mix(5.8,9.,eyeSize),low);
    // Taper the under-eye pad before each corner to meet the cheek.
    float bridge=S(.02,.4,u)*S(1.05,.74,u);
    z=mix(z,pad,along*support*mix(.28+.72*bridge,S(.996,.68,u),eyeSize));
    // The medial lid rolls into the nose along an inclined plane.
    // Broaden the transition below the tear duct, clear of the rim.
    float medial=106.03+.59*cheekLift-.23*(dx+6.)+.102*(low-8.);
    float sweep=G((dx+13.)/22.,(low-9.2)/10.25)*S(-1.,8.9,low);
    sweep*=S(-.16,.09,u)*S(.69,.38,u)*S(270.,259.,p.y);
    return mix(z,medial,(1.-eyeSize)*sweep);
}
// Cut the eyelid opening out of the skin, leaving a rounded margin.
// The globe is a separate surface, visible only through this opening.
vec2 socket(vec3 h,float skin){
    float gap=aperture(lids(h.xy),h.y);
    float delta=h.z-globe(h.xy);
    // Relax the incision into a shallow crease as the lids meet.
    float margin=gap+.113*delta-.94*blink*blink;
    margin-=.32*eyeSize*S(76.,80.5,abs(h.x));
    skin=softMax(skin,min(margin,delta+4.5),1.63);
    float wet=max(.71*delta,-margin-.85+1.91*blink*blink);
    return wet<skin?vec2(wet,6.):vec2(skin,1.);
}

// A lifted commissure and a shallow Cupid's bow frame a separate mouth
// opening. In order, the four heights are skin, upper wet margin,
// lower wet margin and skin again. Y increases downwards.
vec4 lips(vec2 p){
    float x=abs(p.x),u=sat(x/smileWidth);
    // One corner lifts a little higher. The upper lip bunches near
    // the centre and the lower lip is stretched over the canines.
    float asym=p.x/smileWidth;
    float corner=mix(330.26+.38*asym,317.76+1.22*asym,lipPull)+cornerDrop;
    corner+=2.3*asym*lipPull*(1.-lipPull);
    float bow=1.57*bell((p.x-.69)/7.6)-1.22*bell((x-11.)/8.2);
    float top=mix(310.74+bow+.21*asym,corner,pow(u,2.8));
    float arch=mix(322.79+.69*bell((p.x-1.)/8.2)-.84*bell((x-15.)/10.4)
                    +.71*asym,corner,pow(u,2.18));
    float rim=mix(336.51+.15*bell((x-11.)/8.)+.56*asym,corner,pow(u,2.365));
    float bottom=mix(356.26+.39*bell((x-10.)/15.)-.67*asym,corner,pow(u,2.49));
    float tuck=bell((x-43.)/6.4)*S(1.,.94,u);
    float gather=bell((x-31.)/9.1)*S(1.,.94,u);
    vec4 full=vec4(top-.71*tuck,arch-1.13*tuck+.38*gather,
                   rim+.63*tuck-.47*gather,bottom-.54*tuck+.42*gather);
    // One common seam keeps both lips touching as the corners lift.
    // Stretch the vermilion around that seam before opening the mouth.
    // A soft central contact flattens as the corners pull apart.
    // Keep the bow on the upper outline, with one arc at the lip seal.
    float cushion=(.48-.31*lipPull)*bell((p.x-.55)/13.6);
    float seam=mix(332.1-2.6*lipPull+cushion,corner,u*u*(.83+.17*u));
    float upper=mix(318.2-1.6*lipPull+1.34*bow,corner,pow(u,1.89));
    float lower=mix(351.87-2.6*lipPull+.16*bell(x/21.),corner,pow(u,2.33));
    vec4 m=mix(vec4(upper,seam,seam,lower),full,lipPart);
    // Keep a continuous wet margin at both corners as the jaw drops.
    float mid=1.-pow(u,2.16);
    float relax=sq(1.-lipPull)*lipPart;
    m.xy+=vec2(3.8,4.25)*relax*mid;
    // Lift the upper lip over the fixed incisors. The lower lip stretches
    // around a wider arc while both ends stay pinned to the corners.
    m.xy-=vec2(1.22,1.4)*laugh*lipPart*mid;
    m.zw+=vec2(lipDrop,.92*lipDrop)*mid;
    // Wrap the lower vermilion over the canines as the jaw drops.
    // The outer margin stays fuller where it turns up into the corner.
    float stretch=lipDrop*u*u*mid;
    m.zw+=vec2(.26,.52)*laugh*stretch;
    m.xy+=vec2(.06,.105)*laugh*stretch;
    return m;
}
float mouthRise(vec2 p){
    vec4 m=lips(p);
    float x=abs(p.x),y=p.y,u=x/smileWidth;
    // A central upper tubercle and two lower pads roll back into
    // the mouth. Release the tension gradually into the smile folds.
    float upper=G(x/55.,(y-mix(m.x,m.y,.645))/6.11);
    float lower=bell((y-mix(m.z,m.w,.358))/(8.34+2.1*bell(x/24.)));
    float roll=(3.27+.79*bell(x/8.8))*upper+(4.23+.62*bell((x-16.)/12.))*lower;
    float corners=3.15*G((x-smileWidth-1.2)/7.96,(y-m.y-1.6)/6.32);
    corners*=1.-S(1.,1.18,u)*S(0.,.38,laugh);
    float tuck=.84*G(x/26.,(y-m.z+.84)/7.6)+.63*G(x/28.,(y-m.w+2.8)/5.1);
    tuck+=.92*G(x/24.,(y-m.x+3.6)/4.7);
    float pad=1.9*G((x-31.)/12.7,(y-m.z-4.6)/8.1);
    pad+=1.52*G((x-36.)/10.7,(y-m.y+2.9)/4.2);
    float raised=roll*S(1.04,.51,u)-corners-tuck+pad;
    // Keep the lip seal behind the upper lip. The lower pads reach
    // their fullest point farther down, then turn in at the skin border.
    float closedTop=5.94*bell((y-mix(m.x,m.y,.59))/7.51);
    float cushion=5.05+.63*bell((x-12.)/13.);
    float closedBottom=cushion*bell((y-mix(m.z,m.w,.52))/8.51);
    float crease=1.93*bell((y-m.y)/2.69);
    float resting=(closedTop+closedBottom-crease)*S(1.035,.38,u)-corners;
    float underside=G(x/26.,(y-m.w+5.3)/5.57);
    // Keep the lower lip supported as the cheek stretches sideways.
    float cushionOpen=.187*G(x/25.,(y-m.z-4.7)/14.);
    cushionOpen+=.132*G((x-24.)/16.,(y-m.z-3.5)/11.);
    cushionOpen+=.12*laugh*G((x-34.)/13.,(y-m.z-3.)/8.);
    return mix(resting,raised,lipPart)+lipDrop*cushionOpen+.78*(1.-lipPart)*underside;
}
// Use distance around the dental arch so the incisors, canines and
// premolars retain their widths as they turn away from the viewer.
const float archCenter=70.18;
const float archRadius=49.53;
// Parameters are centre on the arch, half width, cutting edge and
// facial offset. The tilt and rotation are local to each tooth.
vec3 toothField(vec3 q,vec4 shape,float lean,float rotation,float cusp){
    float y=q.y-shape.z;
    float x=q.x-shape.x+lean*(y+6.);
    float w=shape.y-.09*S(-6.,-16.,y);
    float u=clamp(x/w,-1.45,1.45);
    // Broad cutting edges meet in small rounded embrasures. Most of
    // the curvature belongs at the two corners, not across the centre.
    float edge=y+(.36+.68*cusp)*u*u+(.56+.42*cusp)*sq(sq(u))
                 +(.13+.33*cusp+.69*rotation)*u-.62*lean*x+.077*sin(1.08*x+shape.z);
    float depth=q.z-shape.w+(1.17+.53*cusp)*u*u+rotation*u
                 +.012*sq(y+5.7)+.31*S(-2.3,.2,y);
    // Fine longitudinal ridges break up the reflections without
    // leaving a dark groove between otherwise touching crowns.
    depth+=.078*cos(1.23*x-.04*y+shape.z)*S(-14.,-3.,y);
    float side=abs(x)-w;
    float d=softMax(side,edge,1.76+.82*cusp);
    return vec3(softMax(d,max(depth,-depth-7.2),2.21),u,edge);
}
vec3 closerTooth(vec3 a,vec3 b){return a.x<b.x?a:b;}
vec4 crown(vec3 p){
    vec2 q=vec2(p.x-.55+.062*(p.y-329.),p.z-archCenter);
    q.x*=1.-.047*S(10.,41.,abs(q.x));
    float s=q.x<0.?-1.:1.;
    float a=archRadius*atan(abs(q.x),q.y);
    vec3 at=vec3(a,p.y,length(q)-archRadius);
    // Fit neighbouring crowns independently, including the contact
    // across the slightly off-centre midline.
    vec3 d=vec3(80.);
    if(a<17.){
        d=toothField(at,vec4(5.74+.19*s,6.08+.19*s,335.34-.21*s,.46+.29*s),
                     -.016+.014*s,.17+.24*s,.02);
        if(a<3.7){
            vec3 across=vec3(-a,at.yz);
            d=closerTooth(d,toothField(across,vec4(5.74-.19*s,6.08-.19*s,335.34+.21*s,.46-.29*s),
                                      -.016-.014*s,.17-.24*s,.02));
        }
    }
    if(a>9.&&a<27.)
        d=closerTooth(d,toothField(at,vec4(16.08+.32*s,5.42-.12*s,334.44-.145*s,.09+.5*s),
                                  .038-.054*s,-.11-.29*s,.33));
    if(a>18.&&a<36.)
        d=closerTooth(d,toothField(at,vec4(25.83+.17*s,5.38+.13*s,334.48+.29*s,.42-.28*s),
                                  .055+.046*s,.22+.26*s,1.13));
    if(a>28.&&a<46.)
        d=closerTooth(d,toothField(at,vec4(35.57+.24*s,5.31-.08*s,331.71+.16*s,.16),
                                  .13,.16-.27*s,.85));
    if(a>38.)
        d=closerTooth(d,toothField(at,vec4(45.51+.14*s,5.37,328.52-.4*s,-1.06),
                                  .12,.34,.77));
    d.x=max(d.x,310.2-p.y);
    return vec4(d,a);
}
// The smaller lower incisors sit behind the upper row. Their arc
// travels down and back as the jaw opens, just inside the inner lip.
vec3 lowerCrown(vec3 h){
    // Translate slightly forward as the jaw hinges. This keeps the
    // lower arch recessed a few units behind the fixed upper arch.
    vec2 jaw=h.yz-vec2(259.+.15*laugh*jawDrop,13.+.30*jawDrop);
    jaw=turn(jaw,.0082*jawDrop)+vec2(259.,13.);
    vec2 q=vec2(h.x+.34,jaw.y-73.);
    float s=sign(q.x);
    float arc=44.35*atan(abs(q.x),q.y);
    vec3 at=vec3(arc,334.94-.0008*arc*arc-jaw.x,length(q)-44.35);
    vec3 d=toothField(at,vec4(4.24,4.51,-.10*s,.12*s),-.034,.082*s,.02);
    if(arc>5.)d=closerTooth(d,toothField(at,vec4(12.64,4.61,-.07+.26*s,-.15),.042,.17*s,.15));
    if(arc>13.)d=closerTooth(d,toothField(at,vec4(21.82,5.15,.51+.18*s,-.12),.08,.11,.62));
    if(arc>23.)d=closerTooth(d,toothField(at,vec4(31.82,5.25,-.4,-.59),.062,.26,.62));
    return d;
}
float lipDepth(vec3 p){return archCenter+archRadius+6.64-.0103*p.x*p.x-p.z;}
vec2 smile(vec3 h,float skin){
    vec4 m=lips(h.xy);
    float x=abs(h.x);
    // Let the inner margins turn toward each other where the corners fold.
    float depth=lipDepth(h)-.30*lipDrop*S(m.y,max(m.y+6.,m.z),h.y)*S(smileWidth,smileWidth-9.,x);
    float side=S(18.,46.,x);
    // The inside of the lower lip rolls down into the vestibule just
    // before the enamel. A flat shelf here leaves a gap in high views.
    float roll=S(1.,8.,jawDrop)*S(3.,13.,depth)*S(32.,12.,x);
    float curl=S(11.,44.,x)*S(1.,20.,jawDrop);
    float gap=min(h.y-m.y-(.103+.048*side)*depth,m.z-h.y-(.057+.104*side)*depth+.64*roll);
    gap-=curl*(.38+.11*max(0.,depth));
    // A shallow groove remains when the opening closes. Keep the
    // dental arch stationary behind the moving lips.
    gap-=1.24*S(.27,0.,lipPart);
    gap=softMin(gap,smileWidth-.27*depth-x,10.54);
    float cavity=min(gap,h.z-71.);
    float shell=softMax(skin,cavity,8.38);
    // The cavity clips every tooth. Skip the arch when even its lower
    // distance bound cannot beat the lip surface.
    if(lipPart<=0.||-cavity-.58>=shell)return vec2(shell,1.);
    vec4 tooth=crown(h);
    float enamel=max(.75*tooth.x,-cavity-.58);
    if(jawDrop>1.&&h.y>332.){
        float lower=max(.72*lowerCrown(h).x,-cavity-.42);
        if(lower<min(enamel,shell))return vec2(lower,9.);
        // Only the raised front of the tongue is visible in the gap.
        float tongue=ell(h-vec3(0.,349.8+(.65-.28*laugh)*jawDrop,74.),vec3(32.,17.,23.));
        float tip=max(tongue,-cavity);
        if(tip<min(enamel,shell))return vec2(tip,10.);
    }
    if(enamel<shell)return vec2(enamel,7.);
    return vec2(shell,1.);
}
// The bridge blends into an independent tip, alae and columella.
// Carve the nasal openings from below so their depth reads in profile.
// Alar bases lift and spread with the upper lip. The septum stays
// narrower, with a small downward roll at the tip during a full smile.
// Use this same inverse deformation for cartilage, nostrils and skin.
vec2 nasalRest(vec2 p){
    float x=abs(p.x);
    float strain=(.71*lipPull+.29*cheekLift+.31*laugh)*S(255.,287.,p.y)
                 *S(313.,298.,p.y)*S(48.,30.,x);
    float wing=S(4.,20.,x);
    return p+strain*vec2(-1.31*sign(p.x)*wing,mix(-.53,1.26,wing));
}
float noseRise(float x,float y){
    float w=15.97+5.41*bell((y-222.)/25.)+3.28*bell((y-284.)/18.);
    float ridge=(2.91*S(207.,230.,y)+20.54*S(230.,285.,y))*bell(x/w)*S(306.-.006*x*x,277.-.003*x*x,y);
    float flank=5.38*G((x-18.4)/14.7,(y-288.)/12.5);
    float crease=1.64*G((x-29.38+.047*sq(y-290.))/3.51,(y-290.)/8.7);
    return ridge+flank-crease;
}
float naris(vec3 p){
    vec3 q=vec3(abs(p.x)-13.75,p.y-298.44,p.z-132.81);
    q.y+=.019*sq(q.x+1.4)-.061*q.x;
    q.xz=turn(q.xz,.54);
    q.yz=turn(q.yz,.33);
    return ell(q,vec3(6.92,3.94,3.18));
}
float cartilage(vec3 p,float d){
    vec3 q=vec3(abs(p.x),p.y,p.z);
    float tip=ell(q-vec3(0,285.42,134.18),vec3(14.73,11.56,13.1));
    float wing=ell(q-vec3(18.43,289.81,125.84),vec3(10.07,8.96,10.88));
    vec3 mid=q-vec3(0,293.44,132.5);
    mid.yz=turn(mid.yz,-.561);
    float column=ell(mid,vec3(6.62,6.38,11.05));
    d=softMin(d,wing,5.26);
    d=softMin(d,tip,9.45);
    d=softMin(d,column,9.42);
    return softMax(d,-naris(p),1.4);
}
// Signed horizontal offsets from the moving folds, shared with shading.
float smileFold(float x,float y){
    float dy=y-307.-8.1*(1.-lipPull);
    return x-mix(41.1,52.1,lipPull)-.56*dy+.019*sq(dy)-3.15*laugh*S(281.,314.,y);
}
float smileDimple(float x,float y){
    float dy=y-315.-12.5*(1.-lipPull)-cornerDrop;
    return x-smileWidth-6.29+.026*dy*dy;
}
// Narrow folds as the orbicularis closes over the raised cheek.
// Work in head space so the creases turn with the skin and catch light.
float fineLines(vec2 p){
    float x=abs(p.x),s=sign(p.x),y=p.y;
    float height=0.;
    if(y>224.&&y<276.&&x>23.&&x<96.){
        float tension=.26+.64*cheekDrive(p.x)+.10*blink;
        float dx=x-mix(72.,79.,eyeSize);
        float jitter=.29*sin(.51*x+1.34*s)+.13*sin(1.05*x+.6*s);
        float v=y-238.3+.33*s-1.84*(1.-cheekLift)+jitter;
        // The upper fan is shorter. Two folds continue down the cheek.
        float fan=.73*G((dx-9.8)/6.65,(v+1.27+.287*dx)/.89);
        fan+=G((dx-10.34-.65*s)/8.18,(v-1.6-.08*dx-.009*dx*dx)/.98);
        fan+=.74*G((dx-8.1)/7.4,(v-4.8-.53*dx-.28*s)/1.01);
        fan+=.43*G((dx-5.1)/6.4,(v-9.1-.66*dx+.46*s)/1.21);
        height+=tension*fan*S(-3.,3.1,dx)*S(95.,87.,x);
        float u=x-51.;
        float arc=y-mix(254.8,260.8,eyeSize)-3.45*(1.-cheekLift)+.0097*u*u+.117*u+.34*s;
        arc-=4.3*lookAxis.y+.77*browUp-.72*browDown;
        arc+=.32*sin(u*.29+.65*s)+.33*jitter;
        float lower=G((u-1.84)/15.7,arc/1.01);
        lower+=.55*G((u-9.)/12.6,(arc-3.38+.31*sin(.29*u))/1.14);
        height+=(.4+.46*cheekLift)*lower*S(24.,37.,x)*S(79.,68.,x);
    }
    if(y>283.&&y<350.&&x>22.&&x<78.){
        float delta=y-308.-8.1*(1.-lipPull);
        float fold=smileFold(x,y)-1.1-.31*sin(.42*delta+s);
        height+=(.33+.76*lipPull)*G(fold/1.46,(delta+3.)/12.6);
        float side=y-320.-10.*(1.-lipPull)-.87*cornerDrop;
        float d=x-smileWidth-10.4+.016*side*side+.154*side+.35*sin(side*.39+s);
        height+=.76*lipPull*G(d/1.37,side/10.23);
    }
    return height;
}
float tissue(vec2 p,float base,vec2 mouthPoint){
    float x=abs(p.x),y=p.y;
    // The maxilla supports the nose and upper lip. Reduce the extra
    // depth toward the zygomatic arch to keep the cheeks from flaring.
    float midface=5.36*S(207.,291.,y)*S(366.,322.,y);
    float v=base+midface*(1.-.78*S(23.,78.,x));
    // Small side-to-side differences in the cheek pads and brow.
    v+=1.03*G((p.x-53.)/26.,(y-277.)/27.)-.82*G((p.x+64.)/34.,(y-272.)/32.);
    v+=.74*G((p.x+63.)/22.,(y-199.)/18.);
    // Frontal eminences, brow ridges and the recess of the bony orbit.
    // Blend the paired pads across the midline to avoid a crease
    // running straight down the middle of the forehead at rest.
    float pair=softMax(-p.x,p.x,12.);
    v+=2.5*G((pair-39.)/29.,(y-172.)/35.);
    v-=4.12*G((pair-86.)/22.,(y-217.)/37.);
    v+=3.83*G((pair-70.)/28.,(y-194.)/30.);
    v-=10.7*G((pair-43.)/29.,(y-237.)/21.);
    float shift=browShift(p.x);
    v+=1.68*G((pair-43.)/35.,(y-208.+.095*(pair-37.))/15.);
    v+=(1.71+.78*browDown)*G((pair+browGather(x)-43.)/35.,(y-208.-shift+.095*(pair-37.))/15.);
    if(y>133.&&y<243.&&browUp+browDown>0.)v+=forehead(p);
    // The high point of the cheek sweeps up and back from the malar
    // pad to the lateral orbital rim. Its slope changes below the arch.
    float rest=1.-cheekDrive(p.x);
    float ridge=y-273.45-5.4*rest+.31*(x-54.)+.0034*sq(x-54.)+1.17*S(11.,59.,p.x);
    float hollow=y-314.+.58*(x-55.);
    v+=(9.57-3.07*rest)*G((x-52.-2.*rest)/27.,ridge/(26.9+3.*rest));
    v+=(4.26+.55*rest)*G((x-76.)/21.,(y-270.-3.*rest+.24*(x-72.))/21.8);
    v+=(3.21-1.27*rest)*G((x-39.)/24.,(y-275.-6.*rest+.14*(x-38.))/25.);
    v+=(4.41-1.24*rest)*G((x-54.+2.*rest)/22.,(y-295.-7.*rest+.51*(x-47.))/22.);
    v-=(2.94-.48*rest)*G((x-71.)/23.,hollow/24.);
    v+=2.02*G((x-76.)/17.,(y-309.)/28.);
    v-=(1.29-.53*rest)*G((x-39.)/25.,(y-253.-4.2*rest-.19*(x-35.))/6.3);
    // Canine fossa, smile fold, mouth mound and paired philtral columns.
    v+=(7.08+2.62*lipPart)*G(x/48.,(y-323.)/32.)+2.51*G(x/20.,(y-302.)/11.8);
    v+=2.39*G((x-25.)/18.7,(y-317.)/19.);
    v-=(2.55-1.43*rest)*G(smileFold(x,y)/7.09,(y-304.-7.*rest)/18.6);
    v+=(3.03-1.25*rest)*G((x-58.+6.*rest)/12.,(y-304.-14.*rest+.53*(x-57.))/17.7);
    v-=1.73*lipPull*G(smileDimple(x,y)/3.68,(y-316.-12.5*(1.-lipPull)-.025*p.x)/8.42);
    v+=(.94+.19*rest)*G((x-5.65-.16*(y-304.-4.*rest))/4.04,(y-306.-4.*rest)/(7.+3.*rest));
    v-=1.29*G((x-32.)/10.,(y-356.+.41*(x-33.))/12.);
    // Round mental pad below the curved labiomental sulcus.
    v+=9.46*G(x/41.,(y-374.9)/22.95)+.94*G((x-16.)/17.,(y-375.)/18.);
    v-=(2.53+.81*lipPart)*G(x/29.,(y-359.7+2.64*(1.-lipPart)+.0047*x*x)/10.98);
    if(y>mix(192.,182.,eyeSize)&&y<mix(270.,284.,eyeSize)&&x<mix(91.,94.,eyeSize))v=orbit(p,v);
    if(y>198.&&y<328.&&x<55.){
        vec2 nose=nasalRest(vec2(x,y));
        v+=noseRise(nose.x,nose.y);
    }
    v-=.193*fineLines(p);
    // Fade residual lip relief onto the chin, even at full jaw excursion.
    if(mouthPoint.y>298.&&mouthPoint.y<403.&&x<62.)
        v+=mouthRise(mouthPoint)*S(298.,308.,mouthPoint.y)*S(403.,380.,mouthPoint.y)*S(62.,56.,x);
    return v;
}
// The underside runs from a rounded corner below the ear to the chin.
// Keep this angle independent of the narrowing frontal silhouette.
float mandible(vec3 p,float jaw){
    float underChin=8.1*G(p.x/43.,(p.z-48.)/32.);
    float lower=.905*(p.y-362.63-.443*(p.z-20.)+.00144*p.x*p.x-underChin);
    float angle=softMax(lower,-11.6-p.z+.098*(p.y-308.),37.);
    float underside=softMax(angle,p.y-402.42+.00317*p.x*p.x,16.);
    return softMax(jaw,underside,21.8+7.1*S(42.,96.,p.z));
}

// Rotate the chin and jaw back into their rest space about a hinge
// just in front of the ears. Blend into the cheeks below the maxilla.
// The lips and upper teeth use the original point in skull space.
vec3 jawPoint(vec3 p){
    if(jawDrop<=0.||p.y<302.)return p;
    float weight=S(323.-.19*abs(p.x),359.+.66*jawDrop,p.y)*S(-14.,43.,p.z);
    vec2 joint=vec2(259.,13.);
    // As the mouth opens wide the joint also glides forward, keeping
    // the chin under the lip and the lower incisors inside it.
    p.z-=(.36+.23*laugh)*jawDrop*weight;
    p.yz=joint+turn(p.yz-joint,(.0101-.00165*laugh)*jawDrop*weight);
    return p;
}
float head(vec3 samplePoint){
    vec3 p=jawPoint(samplePoint);
    float y=clamp(p.y,62.1,406.);
    vec4 k=section(y);
    // The outer arch continues around the side of the face. Above
    // and below it the temporal fossa and cheek hollow recede.
    float side=S(42.,89.,abs(p.x));
    float arch=1.04*G((p.z-55.)/35.,(y-265.-.068*(p.z-55.))/19.);
    float hollow=1.18*G((p.z-66.)/32.,(y-298.-.23*(p.z-63.))/24.);
    // The masseter wraps the jaw angle in front of the earlobe.
    // The masseter lengthens over the moving ramus. The softer tissue
    // just ahead of it draws in as the mandible descends.
    float gape=sat(jawDrop/23.2);
    float masseter=(1.24-.86*gape)*G((p.z-27.-.18*(y-317.)-3.*gape)/30.,
                                      (y-315.-3.*gape)/(30.+5.*gape));
    hollow*=1.+.64*gape;
    k.x+=(arch-hollow+masseter)*side;
    float a=p.x/k.x, z=p.z-k.y;
    float rel=0.;
    if(p.z>30.&&abs(a)<1.&&y>88.){
        float base=k.y+k.z*sqrt(max(0.,1.-a*a));
        rel=(tissue(p.xy,base,samplePoint.xy)-base)*S(1.,.81,abs(a))*S(30.,77.,p.z)*S(415.,390.,y);
    }
    float r=z>0.?k.z:k.w;
    // Divide by the local gradient so depth and width have the same
    // scale on both sides of the section, including inside smooth unions.
    vec2 v=vec2(a,(z-rel)/r);
    float m=length(v);
    float d=m*(m-1.)/max(.00001,length(v/vec2(k.x,r)));
    d=max(d,62.-p.y);
    if(y>192.)d=mix(d,mandible(p,d),S(192.,265.,y));
    if(y<370.){
        float cranium=vault(p);
        float joined=softMin(d,cranium,11.+10.*bell((y-98.)/43.));
        d=mix(cranium,joined,S(62.,139.,y));
    }
    if(p.z>88.&&y>253.&&y<332.&&abs(p.x)<56.)d=cartilage(vec3(nasalRest(p.xy),p.z),d);
    // Leave room under the bowl of the ear so the temple never
    // closes off the entrance to the canal.
    if(abs(p.x)>73.&&abs(p.z)<46.)
        d+=4.1*G((p.z-7.)/10.,(y-253.)/13.)*S(73.,91.,abs(p.x));
    return d;
}

// Map a world sample back to the resting torso. Head rotation ends
// above the clavicles. The upper ribs expand forward and lift the sternum,
// while the shoulders rise less and roll back a little. Use the same
// coordinates for the distance field, pores, and fabric.
vec3 torsoPoint(vec3 p,vec3 h){
    vec3 q=mix(h+vec3(pivot.x,2.,0.),p,S(278.,442.,p.y));
    if(p.y<=355.)return q;
    float x=p.x-pivot.x;
    float lateral=S(44.,198.,abs(x));
    float anterior=S(-63.,65.,p.z);
    float rib=breath.x*S(373.,511.,p.y);
    float lift=breath.y*S(355.,472.,p.y);
    float rise=mix(3.42*rib,2.33*lift,lateral)*S(720.,540.,p.y);
    float reach=mix(mix(-1.14,3.87,anterior)*rib,-.96*lift,lateral);
    q.x-=.0052*x*mix(rib,lift,lateral)*S(332.,201.,abs(x));
    q.y+=rise;
    q.z-=reach;
    return q;
}

// Neck, trapezius, clavicles and sternocleidomastoids in torso space.
// Top edge of the strapless dress. Keep the arms separate.
float neckline(vec3 p){
    float x=p.x-pivot.x;
    float edge=561.-.00013*x*x-.009*x+5.*S(47.,-69.,p.z);
    return edge+3.*bell(x/58.)-p.y;
}
float torso(vec3 p,vec3 h,out float cloth){
    cloth=0.;
    float y=p.y;
    float u=h.x;
    float x=sqrt(u*u+240.);
    // The nape and the throat follow separate curves in the sagittal
    // plane. Carry the paired neck muscles from below the ears toward
    // the notch between the collarbones.
    float r=54.6+12.7*bell((y-298.)/58.)+9.4*S(382.,475.,y);
    float front=31.+5.2*bell((y-359.)/35.)+11.4*S(399.,476.,y);
    float back=-85.2-9.7*bell((y-282.)/44.)-22.9*S(342.,484.,y);
    vec2 column=vec2(u,h.z-.5*(front+back));
    float wide=(3.8*bell((y-281.)/53.)+21.*S(365.,465.,y))*S(25.,-48.,column.y);
    float n=(length(vec2(column.x/(r+wide),column.y*2./(front-back)))-1.)*r;
    // The sternocleidomastoid wraps from behind the ear to the
    // sternum. Its two lower heads straddle a shallow triangular fossa.
    if(y<520.){
        float turnHead=clamp(12.*headZ.x+7.*headX.y,-1.,1.)*u/r;
        float sweep=65.-.29*(y-320.)+1.6*turnHead;
        float sternum=G((x-sweep)/13.8,(y-382.)/88.);
        float lateral=G((x-sweep-15.)/12.,(y-437.)/49.);
        float tension=6.2+.96*turnHead+.52*breath.y+.54*laugh;
        float muscle=tension*sternum+2.6*lateral;
        float throat=G(u/15.,(y-413.+.27*jawDrop)/23.);
        n-=(muscle+(2.8+.6*laugh)*throat)*S(-26.,16.,column.y)*S(520.,485.,y);
    }
    // Posterior muscles rise toward the back of the skull, with a
    // shallow groove between them along the cervical spine.
    float tendon=G((x-33.-.115*(y-355.))/22.,(y-364.)/89.);
    n-=(5.6*tendon-2.35*bell(u/13.))*S(-18.,-60.,column.y);
    n=softMax(n,207.-y,38.);
    if(y<345.)return n;
    float ax=sqrt(u*u+52.);
    float top=410.+.32*x+.00039*x*x-7.*bell((x-155.)/51.)-.013*u;
    float collar=499.-.196*ax-.014*u+4.8*sin(.044*ax-.38)-4.3*bell((ax-158.)/31.);
    float line=5.3*G((y-collar)/10.8,(ax-84.)/95.)-9.8*G(u/16.,(y-495.)/19.)
             -6.45*G((y-collar+16.)/15.,(ax-77.)/59.);
    line+=2.9*G((y-collar-21.)/34.,(ax-65.)/71.);
    float chest=S(0.,56.,p.z);
    // The sloping spine and medial edge of each scapula sit under
    // the trapezius. Fade their relief before reaching the chest.
    float scapula=0.;
    if(p.z< -23.){
        float blade=ax-91.+.22*(y-523.);
        float spine=y-505.+.49*(ax-96.);
        scapula=13.4*G(blade/50.,(y-540.)/76.);
        scapula+=3.65*G((ax-113.)/57.,spine/15.);
        scapula-=2.8*G((blade+39.)/13.,(y-535.)/55.);
        scapula+=5.1*G((ax-36.)/26.,(y-519.)/117.)-3.1*bell(u/17.);
        scapula-=12.*S(570.,784.,y);
        scapula*=S(-23.,-72.,p.z);
    }
    float z=p.z+17.-line*chest+.009*u+scapula;
    float waist=S(649.,844.,y);
    float width=165.5-29.5*S(517.,718.,y)-15.*waist;
    float section=length(vec2(u/width,z/(103.-4.*waist)))-1.;
    float cap=length(vec2(min(0.,y-top-118.)/118.,z/100.))-1.;
    float ribs=softMax(106.*section,105.*cap,38.);
    float body=softMin(n,ribs,mix(53.+10.*S(0.,-65.,p.z),12.,S(472.,561.,y)));
    if(y>426.){
        // The anterior wall below the clavicle stays relatively flat.
        // Fullness builds lower down, with a shorter underside. Fabric
        // tension bridges the centre and carries round to the rib cage.
        float g=neckline(p);
        float support=S(55.,-24.,g);
        float center=sqrt(u*u+sq(23.+27.*support));
        float height=y-650.-.014*u;
        float rise=S(517.,661.,y);
        float forward=27.+32.8*rise-.021*x;
        float depth=87.+3.3*rise;
        float tall=mix(140.,101.,S(-12.,53.,height));
        float bust=ell(vec3(center-82.5,height,p.z-forward),vec3(72.5,tall,depth));
        // Keep the fabric bridge broad at the sternum. At the side seam
        // a tighter blend leaves clearance for the resting upper arm.
        body=softMin(body,bust,42.-10.*S(102.,151.,ax));
        // Turn the fabric over the neckline, with a rounded top cord
        // and a shallow channel where the binding meets the bodice.
        cloth=S(1.35,.33,g);
        if(g< -14.)body-=1.18;
        else if(g<1.8){
            float cord=2.28*bell((g+2.6)/2.55);
            float seam=.39*bell((g+8.6)/1.32);
            float trim=cord+.82*S(-9.,-6.,g)-seam;
            body-=S(1.8,-2.6,g)*(1.18+trim*S(179.,128.,ax));
        }
    }
    // Let the arms hang just behind the clavicles. The humerus angles
    // slightly away from the ribs before returning towards the elbow.
    if(ax<66.||y<392.)return body;
    float height=y+.014*u;
    float fall=S(486.,788.,height);
    float axis=187.8+9.*S(508.,628.,height)-10.4*S(605.,872.,height);
    float dx=abs(u)-axis;
    float dz=p.z+13.4+27.*fall-.017*u;
    float lateral=S(-33.,44.,dx);
    float posterior=S(20.,-31.,dz);
    // Stagger the deltoid insertion, triceps and biceps round the bone.
    float deltoid=bell((height-486.-29.*lateral-7.*posterior)/82.);
    float belly=bell((height-664.+26.*posterior)/83.);
    float elbow=S(688.,842.,height);
    float breadth=36.15+16.1*deltoid+(2.05+1.55*posterior)*belly-3.35*elbow;
    // The outer edge of the deltoid ends above the long arm muscles.
    // Its insertion makes a shallow change of direction in silhouette.
    breadth+=lateral*(3.1*bell((height-534.)/53.)-1.35*bell((height-598.)/32.));
    float depth=39.4+15.7*deltoid+9.1*belly-4.35*elbow;
    float limb=ell(vec3(dx,softMin(0.,height-544.,35.),dz),vec3(breadth,80.,depth));

    // Carry the long head of the triceps down the inside of the
    // posterior arm. The lateral head fans outward under the deltoid.
    if(posterior>0.){
        float longHead=G((dx+12.-.11*(height-641.))/23.,(height-652.)/91.);
        float sideHead=G((dx-21.+.16*(height-620.))/22.,(height-625.)/79.);
        float interval=G((dx-3.+.136*(height-612.))/12.,(height-614.)/71.);
        limb-=posterior*(5.9*longHead+5.1*sideHead-1.92*interval);
    }
    if(dz>14.){
        float biceps=G((dx+1.-.13*(height-640.))/23.,(height-654.)/74.);
        limb-=3.72*biceps*S(14.,45.,dz);
    }
    float rear=S(15.,-55.,p.z);
    float join=mix(23.,2.9,S(519.,568.+13.*rear,height));
    cloth*=S(-.8,.8,limb-body-2.);
    float shoulder=softMin(body,limb,join);

    // Continue the clavicle and the spine of the scapula across the
    // acromion. Only separate the arm below the two axillary folds.
    float bridge=S(65.,151.,ax)*S(586.+10.*rear,503.,height);
    if(bridge>0.){
        float inner=softMax(0.,(217.-ax)/136.,.56);
        // A shallow clavicular plane ends at the acromion. Keep its
        // reach independent of the deltoid's changing muscle radius.
        float radius=67.+30.*inner;
        float acromion=G((ax-185.)/25.,(p.z+23.)/29.);
        float roof=449.3+.22*(ax-118.)-3.1*acromion+1.8*S(179.,216.,ax);
        float v=height-roof-radius;
        // The crown of the joint sits behind the head of the humerus.
        float crown=S(529.,453.,height);
        float center=mix(dz,z,inner)+7.8*crown;
        float span=depth+(33.+12.*rear)*inner+1.6*crown;
        float reach=mix(47.,breadth,S(468.,532.,height));
        float mantle=ell(vec3(softMax(0.,dx,45.),softMin(0.,v,35.),center),vec3(reach,radius,span));
        shoulder=mix(shoulder,mantle,bridge);
    }
    // The deltopectoral groove and the posterior axillary fold
    // meet the upper arm at different heights and angles.
    if(p.z>0.){
        // The groove runs down and inward from the clavicle. The
        // pectoral fold then turns out to insert behind the deltoid.
        float path=ax-158.+.39*(height-488.);
        float groove=G(path/14.,(height-504.)/31.);
        float anterior=G((path-28.)/22.,(height-518.)/40.);
        float fold=G((ax-142.-.51*(height-537.))/11.,(height-541.)/25.);
        shoulder+=(3.45*groove-2.3*anterior+3.2*fold)*S(0.,36.,p.z);
    }
    if(rear>0.){
        float fold=G((ax-119.-.49*(height-503.))/18.,(height-538.)/46.);
        float border=G((height-534.-.92*dx)/17.,(dx+4.)/37.);
        float teres=G((ax-118.+.32*(height-549.))/21.,(height-531.)/40.);
        float ridge=G((ax-157.)/41.,(height-488.+.44*(ax-142.))/14.);
        shoulder+=rear*(3.2*fold+1.45*border-4.1*teres-1.3*ridge);
    }
    // The anterior and posterior margins of the deltoid converge
    // toward the outside of the arm, above the biceps and triceps.
    float frontEdge=G((dz-22.+.37*(height-575.))/16.,(height-575.)/59.);
    float backEdge=G((dz+19.-.55*(height-581.))/16.,(height-577.)/54.);
    float furrow=G((dz-7.+.09*(height-649.))/12.,(height-672.)/62.);
    return shoulder+lateral*(2.59*frontEdge+2.64*backEdge+2.23*furrow);
}

// Auricular coordinates. The horizontal axis runs back along the side
// of the head. Positive depth faces outwards and slightly forward.
vec3 earLocal(vec3 p){
    vec2 b=turn(vec2(abs(p.x)-101.25,p.z-2.),1.16);
    return vec3(b.x,p.y-249.,b.y);
}
float earWidth(float v){
    return 24.2+1.64*bell((v+24.)/16.)-7.35*S(5.,40.,v);
}
float earU(vec2 e){
    return e.x+.222*e.y-1.11*bell((e.y+26.)/17.)+1.6*bell((e.y-24.)/12.);
}
float auricle(vec3 p){
    vec3 e=earLocal(p);
    float v=e.y,x=earU(e.xy),w=earWidth(v);
    vec2 r=vec2(x/w,v/45.);
    float m=length(r);
    float edge=(m-1.)*mix(w,41.,sq(r.y)/max(.35,dot(r,r)));
    // Thin curved shell. The rim rolls over a narrow groove and
    // disappears into the root in front of the ear canal.
    float bowl=G((x+4.6)/10.3,(v-4.7)/14.);
    float back=.42-10.8*G((x+4.)/17.,(v-1.)/24.)-4.25*bell((v-28.)/18.);
    back-=7.4*G((x+12.)/9.4,(v+5.)/23.);
    float shell=softMax(edge,back-e.z,7.);
    float z=4.63-5.2*bowl-2.5*G((x+1.)/11.,(v+23.)/9.);
    z-=3.35*G((x+8.)/4.7,(v-4.)/5.6);
    float root=S(2.,-20.,v-.05*x);
    float roll=mix(root,S(34.,10.,v),S(-13.,8.,x));
    float rim=length(vec2(edge+4.9,e.z-.9-5.47*roll))-(1.+3.05*roll);
    // Antihelix with a superior and inferior crus, then the concha.
    float arch=x-9.18+.023*sq(v+.15);
    z+=7.31*G(arch/5.1,(v-.5)/17.);
    z+=6.28*G((x-6.6-.38*(v+14.))/4.29,(v+20.)/11.7);
    z+=5.68*G((x+.9)/8.2,(v+15.1-.34*x)/3.38);
    z+=5.72*G((x+11.6)/9.2,(v+8.7-.17*x)/3.7);
    z+=7.3*G((x-.28)/6.83,(v-17.7+.71*x)/5.);
    float ear=softMax(shell,(e.z-z)*.65,2.8);
    ear=softMin(ear,rim,3.45);
    // Tragus closes the front of the bowl. A separate soft lobule
    // continues below the tapering cartilage and carries both hoops.
    float tragus=ell(vec3(x+13.4,v-5.25-.24*(x+14.),e.z-3.1),vec3(7.2,8.25,7.36));
    ear=softMin(ear,tragus,4.45);
    // Taper the soft lobe into the lower helix and preserve the
    // thickness around the two piercing points.
    vec3 pad=e-vec3(-7.,30.1,5.72);
    pad.x+=.19*pad.y;
    pad.z-=.114*pad.y;
    float lobe=ell(pad,vec3(11.19,14.74,6.14));
    ear=softMin(ear,lobe,8.65);
    return ear*.7;
}
// A silver chain lies on the offset surface of the torso. The second
// constraint sets the drape across the clavicles and around the nape.
vec3 chainPoint(vec3 q){
    // Pin the nape and fade the slide in below the collarbones.
    return q-chainSlide*S(407.,516.,q.y)*S(-12.,47.,q.z);
}
float necklaceLine(vec3 q){
    float fall=.665*(sqrt(q.x*q.x+25.)-5.)+.423*(76.-q.z);
    return .8*(q.y-mix(518.-fall,405.,S(-14.,-102.,q.z)));
}
vec3 dropPoint(vec3 q){
    // Rotate the bail, setting and gem together about the top of the loop.
    const vec3 mount=vec3(0.,-17.75,-.67);
    vec3 d=vec3(q.x,turn(q.yz-vec2(535.,84.55),-.366))-mount;
    d.xy=turn(d.xy,dropAngles.x);
    d.yz=turn(d.yz,-dropAngles.y);
    return d+mount;
}
vec2 pear(vec3 d){
    return vec2(d.x/max(.47,1.+.039*d.y),d.y*.65);
}
vec2 necklace(vec3 point,float skin){
    vec3 q=chainPoint(point);
    float line=necklaceLine(q);
    float band=length(vec2(line,skin-1.38));
    vec2 hit=vec2(max(.56*(band-2.5),skin-3.9),11.);
    if(band<5.){
        // Small alternating highlights along the links, punctuated by
        // three polished beads on each side of the chain.
        float arc=atan(abs(q.x),q.z+24.);
        float link=.94+.165*cos(191.*arc);
        float stations=min(abs(arc-.242),min(abs(arc-.507),abs(arc-.793)));
        float bead=length(vec2(line,skin-2.12));
        hit.x=.71*min(band-link,length(vec2(bead,stations*110.))-2.14);
    }
    if(abs(q.x)<25.&&abs(q.y-533.)<33.&&q.z>50.){
        vec3 d=dropPoint(q);
        float r=length(pear(d));
        float bail=length(vec2(length(d.xy+vec2(0.,15.15))-2.6,d.z+.67))-.88;
        float stud=length(d-vec3(0.,-11.43,.28))-2.24;
        float frame=length(vec2(r-6.09,.88*d.z))-1.03;
        float setting=min(frame,min(stud,bail));
        float gem=softMax(r-5.68,abs(d.z-.23)+.39*r-3.47,.29);
        if(min(setting,gem)<hit.x)hit=vec2(.71*min(setting,gem),gem<setting?12.:11.);
    }
    return hit;
}

// Upright hoops pass through the soft lobe at the top of their arc.
// The two piercings sit at different depths along the lower ear.
const vec3 hoopA=vec3(107.15,298.25,14.14);
const vec3 hoopB=vec3(108.7,290.58,3.8);
const vec2 hoopDirection=vec2(.636,.7716891);
// Pivot each hoop at the top of its arc. The local gravity vector
// keeps the loop vertical as the ear tilts. Opposite ears accelerate
// in opposite directions during yaw. The smaller hoop is less mobile.
float hoop(vec3 q,float radius,float wire,float side,float freedom){
    q.y+=radius;
    vec2 lean=vec2(side*headX.y,headZ.y);
    lean+=ringDrive.x*vec2(.032*side,-.26*side);
    float twist=0.;
#ifdef SIENNA_VIEWER
    vec2 lag=freedom>.9?hoopSwing.xy:hoopSwing.zw;
    // Yaw moves the left and right lobes oppositely in depth.
    // A pitch impulse moves both in the same direction.
    lean+=vec2(.16*side*lag.x,-side*lag.x-lag.y);
    twist=.52*lag.x;
#endif
    vec3 down=normalize(vec3(lean.x*freedom,1.,lean.y*freedom));
    float drop=dot(q,down);
    // Rotate the tilted vertical back onto Y without changing wire length.
    vec2 horizontalProjection=q.xz-down.xz*((q.y+drop)/(1.+down.y));
    vec2 across=vec2(-hoopDirection.y,hoopDirection.x);
    vec2 axis=normalize(hoopDirection-side*freedom*(1.28*ringDrive.y+twist)*across);
    vec2 plane=vec2(dot(horizontalProjection,axis),drop-radius);
    return length(vec2(length(plane)-radius,dot(horizontalProjection,vec2(-axis.y,axis.x))))-wire;
}
float jewelry(vec3 p){
    float side=sign(p.x);
    p.x=abs(p.x);
    return min(hoop(p-hoopA,11.17,1.21,side,1.),hoop(p-hoopB,7.37,1.04,side,.68));
}
float scalp(vec3 p){
    float side=S(49.,97.,abs(p.x))*S(65.,154.,p.y);
    // Give the combed hair clearance over the parietal ridge without
    // advancing the roots at the temple or in front of the ear.
    float rear=S(6.,-78.,p.z);
    return ell(p-vec3(0,181,-5.+(14.-9.*rear)*side),
               vec3(111.65+1.47*side+2.4*rear,139,141));
}
// The forehead is defined in elevation, the temporal hairline in
// depth. Join the two above the brow, then turn down in front of the ear.
float hairEdge(vec3 p){
    float x=abs(p.x),y=p.y;
    // Slightly off-centre peak and shallow recesses ahead of the temples.
    float front=118.6+.0032*x*x-6.6*bell((x-37.)/25.)+9.*S(53.,84.,x);
    front+=2.75*bell((p.x+7.)/12.)+2.6*bell((x-57.)/9.8);
    float fringe=mix(sin(.112*p.x+.4),sin(.112*x+.4),S(39.,58.,x));
    front+=1.28*fringe+.68*sin(.231*p.x+1.7);
    // The forehead rounds into a recess, then a small temple point
    // advances above the outer brow. Sweep back again toward the helix.
    // Keep the large arcs paired. Vary the small clumps on each side.
    float s=sign(p.x),h=y-1.25-.34*s;
    float temple=83.-31.3*S(119.,154.,h)+(9.54-.71*s)*bell((h-165.7)/13.1)
                -17.05*S(163.,201.,h)-4.25*S(202.,232.,h);
    temple+=.54*sin(.152*y+.46*s)+.43*sin(.338*y+1.73*s);
    float side=S(100.,68.,p.z)*S(42.,75.,x)*S(89.,133.,y);
    float edge=mix(y-front,p.z-temple,side);
    return mix(edge,y-245.,S(27.,-41.,p.z));
}
// A broken edge of wet locks falls down the nape. The same centreline
// guides the long loose fibres and the volume of the hair.
vec3 nape(float y){
    float s=S(287.,474.,y);
    float w=95.-12.*S(250.,355.,y)+21.*s+11.4*bell((y-274.)/49.);
    // Turn broad locks toward the back as they make contact with the shoulders.
    return vec3(w,64.-11.*s+10.*bell((y-242.)/58.),-58.-10.*s-65.*S(386.,560.,y)+4.2*bell((y-314.)/36.));
}
// Small angular displacements about the neck. Blend the two spring
// responses along each lock, leaving the crown and hairline fixed.
vec3 lockOffset(vec3 p,float looseness){
    if(p.y<=248.)return vec3(0.);
    float release=S(248.,389.,p.y);
    float lengthwise=S(290.,572.,p.y);
    vec3 a=mix(bendNeck,bendEnds,lengthwise)*release;
    a+=looseness*release*(bendNeck+.32*bendEnds);
    vec3 r=p-vec3(0.,284.,-14.);
    vec3 travel=vec3(a.x*r.z-a.z*r.y,a.z*r.x+a.y*r.z,-a.x*r.x-a.y*r.y);
    // The lower lengths rest on the moving shoulders.
    float contact=S(382.,518.,p.y)*S(-216.,-105.,p.z);
    travel.y-=2.18*contact*breath.y;
    travel.z-=1.14*contact*breath.x;
    return travel;
}
vec3 hairPoint(vec3 h){
    if(h.y<=248.)return h;
    float group=.13*sin(.094*h.x+.023*h.z);
    return h-lockOffset(h,group);
}
// The hair volume and silhouette fibres follow the same root taper.
float capInset(vec3 p,float roots){
    float y=p.y;
    float side=S(65.,105.,abs(p.x));
    float cut=(6.9+9.6*bell(p.x/56.))*S(-64.,4.,roots)+.62*sin(.144*p.x+.024*p.z)
                     +.38*sin(.33*p.x-.05*y+.031*p.z);
    cut*=S(-109.,-33.,p.z);
    // Lay the slicked-back locks flat above the brow and tuck them
    // behind the helix without exposing a strip of bare scalp.
    cut+=4.95*G((abs(p.x)-61.)/23.,(y-123.)/25.)*S(58.,87.,p.z);
    cut+=4.9*bell(p.x/34.)*S(77.,114.,y)*S(71.,95.,p.z);
    cut+=side*6.1*S(204.,250.,y)*S(-39.,8.,p.z);
    cut-=.94*side*G((p.z-23.)/7.,(y-216.)/14.);
    return cut;
}
float hair(vec3 p,float closest){
    float y=p.y;
    // In front of the lower face and chest both cap and drape
    // clear the current hit, including the smooth union below.
    if(closest<17.&&p.z>95.&&y>219.)return closest;
    if(y>392.&&p.z>41.&&closest<36.)return closest;
    float cap=scalp(p);
    if(cap-2.<closest+28.){
        float roots=hairEdge(p);
        cap=softMax(cap+capInset(p,roots),roots,12.);
    }
    if(y<110.)return cap;
    if(p.z>87.&&y<306.&&min(closest,cap)<16.)return cap;
    vec3 layer=nape(y);
    vec2 v=vec2(p.x,(p.z-layer.z)*layer.x/layer.y);
    if(.665*(length(v)-layer.x-6.43)>min(cap,closest)+28.)return cap;
    float flow=v.x+.28*v.y+3.*sin(y*.047+v.x*.071)+1.7*sin(.079*y-.11*v.y);
    float gather=S(243.,408.,y);
    float ridges=gather*(3.65*sin(.168*flow)+2.*sin(.307*flow+1.8)+.78*sin(.69*flow-.008*y));
    float end=729.+gather*(17.*sin(.167*flow)+19.*sin(.073*flow+.8)+6.*sin(.462*flow));
    float taper=S(410.,709.,y)*(26.+7.*sin(.139*flow));
    float drape=.665*(length(v)-layer.x+taper-ridges);
    float back=softMax(drape,max(160.-y,(y-end)*.39),18.);
    return mix(cap,softMin(cap,back,28.),S(110.,193.,y));
}
// Discard groups outside their conservative bounds. Far from the
// surface a bound is enough to advance the ray to the next region.
vec2 scene(vec3 p,float limit){
    vec3 h=localPoint(p);
    float x=abs(h.x);
    float faceBound=max(max(x-116.,abs(h.y-240.)-190.),abs(h.z-2.)-153.);
    float bodyBound=max(208.-p.y,abs(p.z)-180.);
    float hairBound=max(max(x-131.,41.-h.y),max(h.z-138.,-h.z-153.-48.*S(377.,555.,h.y)));
    hairBound-=S(245.,535.,h.y)*65.;
    float earBound=max(max(abs(x-101.)-33.,abs(h.y-249.)-55.),abs(h.z-2.)-42.);
    float ringBound=max(max(abs(x-108.)-18.,abs(h.y-296.)-20.),abs(h.z-10.)-29.);
    float bound=min(min(faceBound,bodyBound),min(hairBound,min(earBound,ringBound)));
    if(bound>max(limit,17.))return vec2(bound,0.);
    float a=faceBound>limit+28.?faceBound:head(h);
    float neck=bodyBound,cloth=0.;
    vec3 q=vec3(0.);
    if(bodyBound<=limit+26.){
        q=torsoPoint(p,h);
        neck=torso(q,q-vec3(pivot.x,2.,0.),cloth);
    }
    float blend=12.+24.*S(24.,-27.,h.z)*bell((h.y-291.)/76.);
    blend+=12.*G((x-64.)/26.,(h.y-340.)/53.)*S(49.,1.,h.z);
    blend+=36.*G(h.x/44.,(h.z-38.)/32.);
    // Values between 1 and 2 carry the skin blend over the jaw joint.
    float bodyWeight=S(-blend,blend,a-neck);
    vec2 hit=vec2(softMin(a,neck,blend),cloth>.5?8.:1.+bodyWeight);
    if(abs(x-mix(49.,49.5,eyeSize))<mix(29.,36.,eyeSize)
       &&abs(h.y-mix(241.,238.,eyeSize))<mix(22.,34.,eyeSize)
       &&h.z>mix(76.,74.,eyeSize)&&h.z<mix(125.,132.,eyeSize))
        hit=socket(h,hit.x);
    if(x<56.&&h.y>301.&&h.y<376.&&h.z>65.&&h.z<140.)
        hit=smile(h,hit.x);
    if(earBound<hit.x+3.6){
        float ear=max(earBound,auricle(h));
        // IDs between 2 and 3 blend the skin colour into the pinna.
        float attachment=S(-3.6,3.6,hit.x-ear);
        if(attachment>0.)hit=vec2(softMin(hit.x,ear,3.6),2.+attachment);
    }
    if(MODE!=3&&p.y>350.&&p.y<589.&&abs(p.x-pivot.x)<140.&&neck<31.&&neck<hit.x+13.){
        vec2 chain=necklace(q-vec3(pivot.x,0.,0.),neck);
        if(chain.x<hit.x)hit=chain;
    }
    if(MODE!=3&&ringBound<hit.x){
        float jewel=jewelry(h);
        if(jewel<hit.x)hit=vec2(jewel,5.);
    }
    if(MODE!=3&&hairBound<hit.x){
        float t=hairBound>limit?hairBound:hair(hairPoint(h),hit.x);
        if(t<hit.x)hit=vec2(t,4.);
    }
    return hit;
}

// Parallel rays keep the proportions consistent during an orbit.
// Cross sections are distance estimates. Understep on steep relief.
// One distance-field call site for marching, bisection, both normal
// radii and the contact-shadow samples. Preserve the step sequence.
vec3 detailed,wideN;
float cavityAO;
vec2 hitTest(vec3 origin){
    float z=385.+349.*S(316.,484.,origin.y)*S(.03,.42,eyeAxis.y);
    float last=z,material=0.;
    vec3 delta=vec3(0.),g=vec3(0.);
    float amount=0.,d=1.1;
    // Negative phases are ray search and its optional seven refinements.
    // 0..5 and 6..11 are paired gradient samples, 12..16 are contact.
    int k=-8;
    // iFrame is nonnegative. Keep a dynamic loop to discourage unrolling.
    for(int iter=min(iFrame,0);iter<364;iter++){
        float depth=(k> -8 && k<0)?.5*(z+last):z;
        vec3 p=origin+eyeAxis*depth;
        if(k>=0)p+=delta;
        vec2 h=scene(p,k<0?15.:35.);
        if(k<0){
            if(k== -8){
                if(h.x>=.017){
                    last=z;
                    z-=clamp(h.x*.556,.092,78.);
                    if(z< -386.||iter>=339)return vec2(0.);
                    continue;
                }
                material=h.y;
                if(h.x>=-.025)k=-1;
            }else if(h.x>0.)last=depth;
            else{z=depth;material=h.y;}
            delta=vec3(.16,0.,0.);
        }else if(k<12){
            g+=sign(delta)*h.x;
            if(k==5||k==11){
                vec3 v=viewDir(normalize(g));
                if(k==5){
                    detailed=v;
                    if(material>3.)return vec2(z,material);
                    g=vec3(0.);
                    delta=vec3(4.65,0.,0.);
                }else{
                    wideN=v;
                    delta=modelDir(detailed)*d;
                }
            }else delta=(k&1)==0?-delta:-delta.zxy;
        }else{
            amount+=sat(.85-h.x/d);
            if(k==16)break;
            d*=2.32;
            delta=modelDir(detailed)*d;
        }
        k++;
    }
    cavityAO=exp(-.32*amount);
    return vec2(z,material);
}
// A softened occluder for the shadow cast across the neck by the jaw.
float blockers(vec3 p){
    vec3 q=jawPoint(localPoint(p));
    float cranium=ell(q-vec3(0,192,-4),vec3(103,141,121));
    float mandible=ell(q-vec3(0,295,46),vec3(85,79,64));
    float chin=ell(q-vec3(0,349,82),vec3(53,46,32));
    return softMin(cranium,softMin(mandible,chin,14.),22.);
}
float visibility(vec3 p,vec3 light){
    float v=1.,d=1.8;
    for(int i=0;i<23;i++){
        float k=blockers(p+d*light);
        v=min(v,3.2*k/d);
        d+=max(1.8,.77*k);
        if(v<=0.||d>165.)break;
    }
    return S(0.,1.,v);
}
// Soft shadow from the head on the shoulders. Find the nearest approach
// of the light ray to an ellipsoid in head space, with no distance cutoff.
float skyClearance(vec3 h,vec3 light,vec3 center,vec3 radii){
    vec3 a=(h-center)/radii,b=light/radii;
    float t=max(0.,-dot(a,b)/dot(b,b));
    return S(.88,1.14+.00072*t,length(a+t*b));
}
// Neutral modelling light for inspecting the underlying surfaces.
// All materials share the same response, including the neck joint.
vec3 sculpt(vec3 p,vec3 n){
    vec3 source=normalize(vec3(.48,-.78,.66));
    float key=sat(.16+.84*dot(n,source));
    float fill=sat(dot(n,normalize(vec3(-.82,-.05,.37))));
    float edge=sat(dot(n,normalize(vec3(-.93,-.42,-.37))));
    float ao=cavityAO;
    float high=pow(sat(dot(n,normalize(source+vec3(0,0,1)))),36.);
    float v=.335+.40*key+.139*fill+.164*edge+.054*high+.045*sat(n.z);
    return vec3(.993,.978,.965)*v*(.39+.61*ao);
}

// Softboxes reflected from a two-scale oil film. Keep the broad illumination
// on the anatomical normal. Only the highlights see individual pores.
float lobe(vec3 n,vec3 dir,float k){
    return pow(sat(dot(normalize(dir),n)),k);
}
vec3 lightSkin(vec3 p,vec3 N,vec3 micro,vec3 dye,float oil,float occlusion,float shine,float bodyWeight,vec3 bodyPoint){
    vec3 key=normalize(vec3(.28,-.563,1.));
    vec3 fill=normalize(vec3(-.95,-.13,.26));
    vec3 rim=normalize(vec3(.96,-.85,-.44));
    vec3 bounce=vec3(.079,.049,.034)*sat(.4+.6*N.y);
    float ao=mix(cavityAO,1.,.33)*occlusion;
    float shadow=1.;
    if(bodyWeight>0.&&p.y<515.){
        float vis=visibility(p+modelDir(1.2*N),modelDir(key));
        shadow=mix(1.,vis,bodyWeight*S(515.,467.,p.y));
    }
    // Approximate shallow diffusion by sampling the field on a wider
    // scale. Red light travels farther through skin than blue light.
    vec3 wide=wideN;
    vec3 softN=normalize(mix(N,wide,.42));
    vec3 energy=mix(vec3(dot(key,N)),vec3(dot(key,wide)),vec3(.74,.43,.25));
    vec3 w=vec3(.666,.381,.245);
    vec3 keylight=clamp((energy+w)/(1.+w),0.,1.);
    vec3 diffuse=vec3(.097,.071,.078)+.093*sat(softN.z)+bounce;
    diffuse+=keylight*mix(vec3(.215,.126,.081),vec3(1.092,1.044,1.032),shadow);
    diffuse+=vec3(.226,.248,.289)*sat(.91*dot(fill,softN)+.09);
    diffuse+=vec3(.438,.384,.373)*sat(dot(softN,rim));
    float scatter=pow(sat(1.-N.z),2.)*(.26+.74*sat(dot(softN,rim)));
    diffuse+=vec3(.24,.041,.022)*scatter;
    float high=G((p.x-124.)/87.,(p.y-227.)/128.);
    vec3 h=localPoint(p);
    float x=abs(h.x);
    float face=(1.-bodyWeight)*S(20.,86.,h.z);
    // Keep the warm reflected light, but let the bone structure turn
    // away from the light under the cheek, lower lip and jaw.
    float malar=G((x-61.)/39.,(h.y-293.+.42*(x-61.))/40.);
    float pad=G(x/46.,(h.y-369.)/23.);
    float underJaw=G((x-62.)/48.,(h.y-351.+.63*(x-59.))/26.);
    float sculpting=sat(.68*malar+.53*pad+.65*underJaw)*face;
    float angleLight=dot(normalize(vec3(.13,-.89,.44)),softN);
    diffuse*=.865+.182*high-.126*underJaw*face;
    diffuse*=1.+sculpting*(.269*(angleLight-.382));
    vec3 body=dye*diffuse*vec3(.19+.81*ao,.74*ao+.26*ao*ao,.58*ao+.42*ao*ao);
    vec3 view=vec3(0,0,1);
    vec3 m=normalize(N+micro);
    float k=1.+.75*shine;
    vec3 a=key+view,b=fill+view,c=rim+view;
    float spec=shadow*(.206*lobe(softN,a,16.)+.224*lobe(m,a,71.*k)+.309*lobe(m,a,282.*k));
    spec*=1.-.4*face*malar;
    float strip=lobe(m,b,97.)*.146+lobe(m,b,320.)*.38+.056*lobe(m,b,17.);
    float edge=lobe(m,c,104.)*.27+lobe(m,c,281.)*.84;
    // The rim source is hidden by the brow and temple in the socket.
    edge*=1.-.91*face*G((x-50.)/41.,(h.y-249.)/27.);
    vec3 gleam=vec3(1.,.955,.92)*spec+vec3(.83,.91,1.)*strip+vec3(1.,.98,.94)*edge;
    gleam+=vec3(.054,.049,.05)*lobe(m,vec3(.14,.5,1.),79.);
    // Rectangular strips at the sides and a softer frontal beauty dish.
    float forward=sat(worldDir(vec3(0,0,1)).z);
    float browLight=G((x-32.)/38.,(h.y-168.)/42.);
    float cheekLight=G((x-50.)/21.,(h.y-272.-5.4*(1.-cheekLift)+.18*(x-50.))/15.8);
    float aboveLip=G((x-9.)/17.,(h.y-313.-6.2*(1.-lipPart))/7.);
    float sideBox=G((x-90.)/9.,(h.y-240.)/48.);
    float chin=G(x/27.,(jawPoint(h).y-374.)/11.2);
    float dish=.414*lobe(m,vec3(-.244,-.215,1.),56.)+
               .843*lobe(m,vec3(-.284,-.252,1.),242.);
    float second=.36*lobe(m,vec3(-.311,-.036,1.),30.)+
                 .53*lobe(m,vec3(-.308,-.04,1.),85.);
    float soft=.24*lobe(softN,vec3(-.128,-.021,1.),12.)+
               .244*lobe(m,vec3(-.101,-.037,1.),58.);
    if(bodyWeight<1.){
        gleam+=vec3(1.,.99,1.06)*(.773*dish+.518*second)*browLight;
        gleam+=vec3(1.,.957,.918)*cheekLight*(soft+.126*sat(m.z)+.085*forward);
        gleam+=vec3(1.,.94,.88)*.415*aboveLip*sat(m.z);
        gleam+=vec3(1.,.95,.9)*.407*chin*sat(m.z);
        gleam+=vec3(.911,.94,1.)*sideBox*(.147+.52*lobe(m,vec3(sign(N.x)*.72,-.08,.60),25.));
    }
    if(bodyWeight>0.){
        float neck=G((bodyPoint.x-198.-.27*(bodyPoint.y-448.))/17.,(bodyPoint.y-457.)/45.);
        float clavicle=S(0.,55.,bodyPoint.z)*G((bodyPoint.x-275.)/96.,(bodyPoint.y-478.+.216*(bodyPoint.x-256.))/13.);
        float shoulder=G((bodyPoint.x-327.)/39.,(bodyPoint.y-468.)/15.);
        gleam+=vec3(.98,.94,.94)*neck*(.36*lobe(m,vec3(.45,-.259,.86),21.)+
                                    2.18*lobe(m,vec3(.474,-.213,.86),147.));
        gleam+=vec3(.97,.947,1.)*clavicle*(.22*sat(m.z)+.97*lobe(m,vec3(.28,-.43,.86),38.));
        gleam+=vec3(.91,.93,1.)*shoulder*(.31*lobe(m,vec3(.37,-.82,.44),21.)+
                                    1.99*lobe(m,vec3(.39,-.78,.55),74.));
    }
    gleam+=vec3(.89,.94,1.)*.48*lobe(m,vec3(-.86,-.05,.47),58.);
    float fuzz=.034*pow(sat(1.-abs(N.z)),3.)*S(.3,-.8,N.y);
    float chinShade=G(h.x/83.,(h.y-379.+.004*sq(h.x))/34.)*S(98.,53.,h.z);
    float reflection=mix(1.,.10+.90*shadow,bodyWeight)*(1.-.83*chinShade);
    vec3 col=body+(gleam*oil*reflection+fuzz)*ao;
    if(BACKDROP==0){
        // The distant disk stays fixed as the head turns. Its broad halo
        // follows the smooth skin, while the specular core follows pores.
        vec3 moon=normalize(vec3(moonCenter()-pivot.xy,-119.));
        vec3 halfMoon=normalize(moon+view);
        float incidence=dot(softN,moon);
        float openSky=S(-.38,.19,incidence)*ao;
        float socketShade=face*G((x-49.)/37.,(h.y-240.)/21.);
        float side=S(20.,-85.,project(p).x-pivot.x);
        // The nose shelters the upper lip and philtrum from the high source.
        float lipShade=face*G(x/35.,(h.y-316.)/14.);
        openSky*=(1.-.86*socketShade)*(1.-.94*chinShade)*(1.-.73*lipShade);
        if(bodyWeight>0.&&openSky>.001){
            vec3 dir=headDir(modelDir(moon));
            float clear=skyClearance(h,dir,vec3(0,209,-9),vec3(110,164,129));
            clear*=skyClearance(h,dir,vec3(0,309,47),vec3(82,88,65));
            openSky*=mix(1.,clear,bodyWeight);
        }
        float halo=.17*lobe(softN,halfMoon,17.);
        float disk=.64*lobe(m,halfMoon,69.)+1.24*lobe(m,halfMoon,217.);
        float sheen=halo+(.09+1.05*oil)*disk;
        // The long trail on the water also reflects at grazing angles.
        // Blur the tiny wave glints over the roughness of the skin.
        vec3 waterHalf=normalize(normalize(vec3(moon.x,.14,moon.z))+view);
        float water=(.075+.53*oil)*lobe(m,waterHalf,43.);
        float rimLight=sat(incidence+.21);
        float wrap=mix(.07,1.,side);
        col+=openSky*wrap*(vec3(.105,.247,.47)*rimLight+vec3(.52,.78,1.)*sheen
                           +vec3(.29,.55,1.)*water);
    }
    // A gentle shoulder keeps the cheek and collarbone highlights in gamut.
    vec3 over=max(vec3(0.),col-.55);
    col-=over*over/(over+.45);
    return pow(max(col,vec3(.00001)),vec3(.47));
}

// The masks below are evaluated in object space. They stay on the face
// when the camera direction is changed for a proportion check.
// Tapered 3D lash curves. Test each projected segment against the
// closest solid at this pixel. Filter subpixel tips in the live view.
float lashCurve(vec2 p,float depth,vec3 root,vec3 bend,vec3 end,float thickness){
    vec3 last=root;
    float ink=0.;
    float blur=clamp(.5*pixelWidth,.24,.96);
    for(int r=1;r<=4;r++){
        float u=float(r)*.25;
        vec3 next=root+2.*(1.-u)*u*bend+u*u*end;
        vec2 v=next.xy-last.xy;
        float f=sat(dot(p-last.xy,v)/max(.0001,dot(v,v)));
        vec3 point=mix(last,next,f);
        float t=u-(1.-f)*.25;
        float w=thickness*(1.-.86*t);
        float dist=length(point.xy-p);
        float coverage=S(w+blur,w-blur,dist)-S(-w+blur,-w-blur,dist);
        ink=max(ink,coverage*S(-.31,.47,point.z-depth)*S(1.04,.76,t));
        last=next;
    }
    return ink;
}
float lashes(vec2 p,float depth,float side){
    float facing=worldDir(vec3(.31*side,0.,.95)).z;
    if(facing<-.25)return 0.;
    vec3 center=project(headPoint(vec3(50.*side,237,103)));
    vec2 delta=p-center.xy;
    if(abs(delta.x)>52.||abs(delta.y)>mix(37.,49.,eyeSize)||depth>center.z+52.)return 0.;
    float ink=0.;
    for(int i=0;i<47;i++){
        float k=float(i);
        vec2 seed=vec2(k,side*7.48);
        float j=hash(seed),g=hash(seed+13.21);
        float t=(k+.59+.79*j)/48.;
        float x=eyeStart()+eyeWidth()*t;
        vec4 l=lids(vec2(side*x,0));
        float y=l.y-.42-.6*g;
        float z=globe(vec2(side*x,y))+2.06;
        vec3 a=project(headPoint(vec3(side*x,y,z)));
        if(abs(p.x-a.x)<19.&&abs(p.y-a.y)<18.&&depth<a.z+21.){
            float s=(.426+.636*t)*(.83+.306*g+.202*sin(2.56*k))*S(.066,.33,t);
            float spread=(10.3*t-2.87+4.5*j+2.18*sin(k*3.6))*s;
            float height=(10.42-3.72*t+2.28*j-14.7*blink)*s;
            spread+=3.*t*s*eyeSize;
            height+=3.3*s*(1.-blink)*eyeSize;
            float reach=(14.1-4.3*t+3.1*g)*s;
            vec3 b=worldDir(vec3(side*spread*.69,(1.98+4.1*blink)*s,reach*.75));
            vec3 d=worldDir(vec3(side*spread,-height,reach));
            float w=mix(1.,1.26,eyeSize)*(.284+.236*j)*(.56+.44*S(.06,.33,t));
            ink=max(ink,lashCurve(p,depth,a,b,d,w)*S(.07,.28,t));
        }
        // Sparser, finer lower lashes emerge just outside the wet rim.
        // Their tips fan out towards the temple, even during a blink.
        if(t<.148||t>.96||hash(seed+52.)<.22)continue;
        float low=l.z+.81+.58*j;
        float rootZ=globe(vec2(side*x,low))+1.98;
        vec3 root=project(headPoint(vec3(side*x,low,rootZ)));
        if(abs(p.x-root.x)>11.||abs(p.y-root.y)>11.||depth>root.z+10.)continue;
        float size=S(.13,.35,t)*(.54+.46*g)*S(1.,.83,t);
        float fan=size*(4.6*t-1.84+2.31*j+1.14*sin(1.51*k));
        vec3 control=worldDir(vec3(side*fan*.18,.85*size,4.24*size));
        vec3 tip=worldDir(vec3(side*fan,(4.7+2.3*j)*size,(5.9+1.8*g)*size));
        float strand=lashCurve(p,depth,root,control,tip,.171+.106*g);
        ink=max(ink,strand*(.48+.22*j)*S(0.,.51,size));
    }
    return ink*S(-.14,.12,facing);
}
float browY(float u,float side){
    float a=215.77-6.18*sin(2.93*u)+2.15*sin(5.8*u+.45)+.52*u;
    return a-1.27*side*u+1.93*sq(u)-S(1.,-1.,side)*4.1*u;
}
float brow(vec2 p,float side){
    float x=abs(p.x);
    p.y-=browShift(p.x);
    x+=browGather(x);
    float u=(x-19.47)/62.5;
    if(u<-.12||u>1.09||p.y<185.||p.y>232.)return 0.;
    float dy=p.y-browY(u,side);
    float w=(3.07+.93*bell((u-.25)/.27))*S(1.05,.56,u);
    float arch=S(-.04,.23,u)*S(1.04,.92,u)*S(w+3.4,w-1.3,abs(dy));
    float stroke=0.;
    for(int i=-19;i<=1;i++){
        float k=floor(x)+float(i);
        float r=(k-19.47)/62.5;
        if(r<-.04||r>.94)continue;
        for(int l=0;l<3;l++){
            vec2 sp=vec2(k+.37*float(l),side*11.+float(l));
            float a=hash(sp);
            float b=hash(sp+17.);
            float h=hash(sp+4.5);
            float len=(6.+8.*S(.04,.51,r))*(.66+.53*h);
            float t=(x-k+.3-a*.91+.06*sin(x+k*5.))/len;
            if(t<0.||t>1.)continue;
            float start=(b-.378)*8.93;
            float end=mix(-7.15+5.9*a,start*.82-1.35,S(.09,.39,r));
            float y=mix(start,end,t)-1.4*sin(PI*t)*a+.29*sin(12.*h+t*3.4);
            y*=S(1.02,.62,u);
            float d=abs(dy-y);
            float shade=S(.265+.245*h,.018,d)*S(1.,.49,t)*S(.0,.18,t);
            stroke=max(stroke,shade);
        }
    }
    return sat(.539*arch+.573*stroke*S(-.045,.09,u)*S(1.0,.83,u)+.116*grain(vec2(2.1*x+.7*dy,.38*dy))*arch);
}
vec3 eyeMakeup(vec3 c,vec2 p,vec4 lid){
    float x=abs(p.x),side=sign(p.x);
    float y=p.y, u=lid.x, h=lid.y-y;
    // Smoke towards the temple, a bronze inner lid, pencil in the lash line.
    float lifted=y-.42*browShift(p.x);
    lifted+=eyeSize*(7.-5.*blink);
    float sweep=G((x-65.)/24.,(lifted-235.+.36*(x-61.))/11.);
    float orbit=G((x-51.)/30.,(lifted-232.+.1*(x-46.))/16.);
    float closure=blink*(1.-eyeSize);
    float crease=mix(h-8.45-5.6*blink-.63*sin(u*6.3),lid.w-y-7.7-4.1*bell((u-.49)/.39),closure);
    float fold=bell(crease/(1.41+.56*closure))*S(.01,.28,u)*S(1.08,.8,u);
    float lower=G((x-53.)/24.,(y-lid.z-1.8)/3.1);
    c*=1.-vec3(.372,.487,.483)*max(sweep,.94*orbit);
    c*=1.-vec3(.44,.47,.45)*fold;
    c+=vec3(.054,.035,.022)*G((x-47.)/17.8,(h-5.2)/1.22)*(.93+.52*grain(2.3*p));
    c+=vec3(.187,.097,.084)*G((x-47.)/16.,(h-4.3)/3.3)*(.9+.46*noise(2.3*p));
    c*=1.-.505*sweep;
    c*=1.-.22*G((x-29.)/12.,(y-242.)/5.);
    c*=1.-.19*bell((h-1.5)/4.8)*S(.01,.27,u)*S(1.16,.71,u);
    c*=1.-.165*lower;
    float t=sat(u);
    float w=mix(.712,1.04,eyeSize)+mix(2.18,2.9,eyeSize)*pow(t,1.22);
    // Sweep the liner up from the outer third and soften its point.
    float wing=lid.w-y-mix(4.7,-2.4,blink)-14.*(u-.935);
    float wingH=mix(h-8.5*max(0.,u-1.),mix(h,wing,S(.842,1.,u)),eyeSize);
    float edge=mix(1.-S(.97,1.175,u),S(1.135,.892,u),eyeSize);
    float ink=S(w*edge+1.53,w*edge-.23,abs(wingH-.46*w*edge))*S(-.02,.17,u)*edge;
    ink=max(ink,mix(.63*G((x-61.)/17.,(y-lid.z-.2)/.96),
                    .69*G((u-.831)/.196,(y-lid.z-.1)/1.18)*S(1.026,.988,u),eyeSize));
    c=mix(c,vec3(.033,.017,.03),ink*.92);
    float b=brow(p,side);
    c=mix(c,vec3(.122,.079,.068)*(.91+.39*grain(p*vec2(1.8,.5))),b*.966);
    return c;
}
// Trace the viewing ray through the tear film to a recessed iris.
// The same viewing direction drives the displaced cap and its iris plane.
vec3 eye(vec3 h,vec3 normal,vec4 l){
    float side=sign(h.x);
    vec3 c=eyeCenter(side),axis=gaze(side),p=h-c;
    p.z+=templeDepth(h.x);
    vec3 tangent=normalize(vec3(axis.z,0.,-axis.x));
    vec3 down=vec3(axis.y*tangent.z,length(axis.xz),-axis.y*tangent.x);
    float depth=dot(p,axis);
    vec3 cornea=normalize(p-corneaOffset()*axis);
    float radial=length(p-depth*axis);
    float cap=S(mix(21.9,32.,eyeSize),mix(22.85,34.,eyeSize),depth)
             *S(mix(13.,21.,eyeSize),mix(9.6,16.,eyeSize),radial);
    vec3 N=normalize(mix(headDir(modelDir(normal)),cornea,cap));
    float nv=sat(dot(N,headEye));
    // Snell's law from air to the clear fluid, using the reverse ray.
    float eta=.748;
    vec3 through=eta*headEye+(sqrt(1.-sq(eta)*(1.-nv*nv))-eta*nv)*N;
    float travel=max(depth-mix(21.54,32.85,eyeSize),0.)/max(.15,dot(axis,through));
    vec3 hit=p-through*travel;
    vec2 q=vec2(dot(hit,tangent),dot(hit,down));
    float r=length(q),f=r/mix(9.92,18.35,eyeSize);
    float a=atan(q.y,q.x+.00001);
    float v=aperture(l,h.y),u=sat(l.x),top=h.y-l.y;
    // The penumbra compresses as the eye smiles. Keep the narrow
    // contact shadow at the lash line and fill the globe from below.
    float penumbra=clamp(.57*(l.z-l.y),4.1,8.4);
    float shade=.364+.54*S(-.12,penumbra,top);
    shade*=.743+.257*S(.052,.336,u)*S(.98,.72,u);
    shade*=.78+.22*S(-.18,1.63,v);
    float sideLight=sat(dot(worldDir(N),normalize(vec3(-.22,-.39,.94))));
    float j=grain(q*.46);
    float fibers=.36*noise(vec2(a*16.+j*.36,r*.35))+.39*noise(vec2(a*37.,r*.24))+.25*noise(vec2(a*78.,r*.18));
    float collarette=bell((f-.57+.046*grain(vec2(19.*a,9.)))/.077);
    vec3 iris=vec3(.273,.159,.092)*(.66+1.14*fibers+.34*collarette)*(.91+.36*q.y/9.);
    iris*=.53+.47*bell((f-.69)/.24);
    // Size the pupil in the same refracted plane as the iris fibers.
    float warmth=S(-9.,13.,q.y);
    vec3 honey=mix(vec3(.235,.092,.049),vec3(.608,.342,.151),warmth);
    honey*=.68+.68*fibers+.19*collarette;
    honey+=vec3(.167,.118,.057)*bell((f-.69)/.086)*warmth;
    iris=mix(iris,honey,eyeSize);
    vec3 ring=mix(vec3(.043,.022,.024),vec3(.066,.031,.032),eyeSize);
    iris=mix(iris,ring,S(mix(.79,.77,eyeSize),mix(.97,.936,eyeSize),f+mix(.015,.019,eyeSize)*j));
    vec3 pupil=mix(vec3(.018,.011,.016),vec3(.019,.009,.023),eyeSize);
    iris=mix(pupil,iris,S(mix(.436,.552,eyeSize),mix(.49,.593,eyeSize),f+mix(.014,.009,eyeSize)*j));
    shade=mix(shade,(.42+.55*S(-1.,12.,top))*(.74+.26*S(-.2,3.1,v)),eyeSize);
    // Warm sclera, fine vessels and the small wet inner corner.
    float medial=1.-S(.08,.246,u);
    vec3 sclera=vec3(.722,.678,.648)*(.77+.205*sideLight);
    sclera*=.82+.18*bell((u-.47)/.36);
    float vessels=grain(vec2(.35*h.x,.46*h.y));
    float veins=pow(sat(.81*noise(vec2(h.x*.28,h.y*1.57+vessels))+.28*vessels),3.);
    sclera*=1.-vec3(.043,.148,.126)*veins;
    sclera=mix(sclera,vec3(.582,.298,.268),.92*medial+.32*S(.8,.98,u));
    vec3 white=vec3(.944,.911,.919)*(.746+.208*sideLight);
    white*=.78+.22*S(.0,.28,u)*S(1.,.75,u);
    white=mix(white,vec3(.654,.38,.32),.74*S(.146,.01,u)+.21*S(.84,1.,u));
    sclera=mix(sclera,white,eyeSize);
    float limbus=S(.948,1.052,f+.008*j);
    vec3 col=mix(iris,sclera,limbus)*shade;
    vec3 reflected=worldDir(reflect(-headEye,N));
    vec2 ray=reflected.xy;
    float exposure=S(-.08,.42,reflected.z)*S(.05,1.7,top)*S(-.25,.95,v);
    float sky=G((ray.x+.04)/.69,(ray.y+.43)/.37);
    col+=vec3(.69,.72,.82)*(.021+.063*sky+.076*pow(1.-nv,3.))*(1.-.57*limbus);
    // A single pair of highlights grows and travels across the cornea.
    // Interpolate light positions before evaluating the reflections.
    vec3 card=normalize(mix(vec3(0,0,1),worldDir(axis),.66));
    vec3 right=normalize(vec3(card.z,0.,-card.x));
    vec3 vertical=vec3(card.y*right.z,length(card.xz),-card.y*right.x);
    vec3 n=worldDir(N);
    vec2 gleam=mix(ray,2.*vec2(dot(n,right),dot(n,vertical)),eyeSize);
    vec2 keyPos=gleam+mix(vec2(.28,.29),vec2(.32,.36),eyeSize);
    vec2 fillPos=gleam-mix(vec2(.59,-.32),vec2(.188,-.409),eyeSize);
    float keyGlow=G(keyPos.x/.126,keyPos.y/.12);
    float strip=G(fillPos.x/.045,fillPos.y/.212);
    vec3 softbox=exposure*(.929-.77*limbus)*(vec3(.97,.92,.88)*keyGlow+vec3(.178,.198,.23)*strip);
    float key=length(keyPos/mix(vec2(.126,.12),vec2(.208,.218),eyeSize));
    float catchlight=S(1.05,.83,key)+.94*S(.108,.073,length(fillPos));
    float rim=G((ray.x-.5)/.19,(ray.y-.49)/.097);
    float visible=S(.07,2.8,v)*S(.04,.36,n.z)*S(.75,.94,dot(card,n));
    vec3 bright=(1.-limbus)*visible*(vec3(1.,.986,.96)*(catchlight+.22*bell(.79*key))
                                     +vec3(.34,.42,.54)*rim*exposure);
    col+=mix(softbox,bright,eyeSize);
    // Broad side panels still catch the cornea when the main softbox
    // rotates out of view. The upper lid shades the edge of the film.
    float panel=G((abs(ray.x)-.857)/.056,(ray.y+.26)/.145);
    float grazing=S(.899,.396,dot(axis,headEye));
    col+=vec3(.28,.308,.354)*panel*grazing*S(.12,1.97,top)*S(-.1,.7,v)*(1.-.76*limbus);
    float water=bell((l.z-h.y-.36)/.36)*S(.05,.36,u)*S(1.,.74,u);
    col+=vec3(.31,.25,.23)*water*(.54+.42*grain(1.25*h.xy));
    return col+vec3(.163,.117,.115)*G((u-.091)/.079,(h.y-l.z+1.53)/1.16);
}
vec3 eyes(vec3 c,vec3 p){
    vec4 lid=lids(p.xy);
    vec3 plain=c;
    c=mix(c,eyeMakeup(c,p.xy,lid),S(94.,79.,abs(p.x))*S(179.,186.,p.y)*S(266.,254.,p.y));
    float u=lid.x,y=p.y;
    float water=(1.-blink)*G((u-.38)/.39,(y-lid.z-.78)/.56);
    c*=1.-eyeSize*vec3(.29,.36,.31)*G((u-.63)/.41,(y-lid.z-.54)/1.02);
    water*=mix(1.,.65,eyeSize);
    c+=vec3(.154,.113,.103)*water;
    float meniscus=(1.-blink)*bell((y-lid.z-.27)/.36)*S(.072,.265,u)*S(.917,.572,u);
    c=mix(c,vec3(.69,.43,.37),.37*meniscus);
    c*=1.-.044*G((u-.585)/.38,(y-lid.z-1.79)/.53);

    c+=vec3(.138,.082,.068)*G((u-.126)/.053,(y-lid.z+.89)/.67);
    c+=vec3(.123,.076,.071)*G((u-.077)/.123,(y-lid.z+.14)/1.51);
    c*=1.-.046*G((u-.65)/.41,(y-lid.z-3.83-.25*sin(20.*u))/1.15);
    c*=1.-.046*G((u-.56)/.47,(y-lid.z-6.5)/1.38);
    float waterGlint=(1.-blink)*G((u-.43)/.18,(y-lid.z-.53)/.31)*sat(grain(2.5*p.xy)+.45);
    c+=vec3(.339,.294,.26)*waterGlint;
    float crease=G((u-.61)/.275,(y-lid.z-7.76+.65*sin(12.*u+sign(p.x)))/.541);
    c*=1.-.056*crease;
    // A short curved crease forms under the outer half of the lifted lid.
    float line=y-lid.z-5.3+12.*sq(u-.59)+.18*grain(.53*p.xy);
    float fold=cheekDrive(p.x)*bell((u-.639)/.305);
    c*=1.-.114*fold*bell(line/.87);
    c+=vec3(.043,.022,.018)*fold*bell((line+1.18)/1.27);
    // Confine wet-line highlights to the lid, clear of the nose bridge.
    float inside=S(-.2,.03,u)*S(1.26,1.05,u);
    return mix(c,plain,eyeSize*(1.-inside));
}

// Advect fibres along meridians of the crown. v measures forward depth
// and u measures arc length across the comb. Perturb at three scales so
// parent locks, smaller groups and individual wet hairs follow each other.
vec2 comb(vec3 p){
    vec3 q=normalize((p-vec3(0,181,-5))/vec3(111,139,141));
    float u=atan(q.x,.47-.98*q.y)*151.;
    float v=p.z+.14*p.y;
    u+=.075*v+4.2*grain(vec2(u*.026,v*.013));
    u+=1.58*grain(vec2(u*.09,v*.027));
    u+=.40*grain(vec2(u*.25,v*.061));
    return vec2(u,v);
}
float filament(vec2 c){
    float u=c.x+.32*grain(c*vec2(.42,.052));
    float locks=noise(c*vec2(.075,.012));
    float ribbon=noise(vec2(u*.38,c.y*.032));
    float silk=noise(vec2(u*1.18,c.y*.047));
    float threads=noise(vec2(u*2.46,c.y*.073));
    float wisps=S(.53,.92,silk*.49+threads*.51);
    return (.18+.65*ribbon+.48*locks)*(.045+.41*silk+.53*threads+1.32*wisps);
}
vec3 inkHair(vec3 h,vec3 n){
    float height=h.y;
    vec2 c=comb(h);
    float v=c.y;
    float u=c.x;
    float hair=filament(c)*(.914+.36*grain(c*vec2(1.03,.245)));
    float band=grain(vec2(u*.19,v*.023))+.17*grain(c*.18);
    float lobe1=bell((v-42.-21.*sin(.041*u)+23.*band)/27.);
    float lobe2=bell((v+32.+20.*band)/17.);
    float satin=pow(sat(1.-n.z),1.5);
    float white=(.119*lobe1+.225*lobe2)*(.25+.75*sat(-n.y));
    white+=.48*satin*(.25+.75*sat(-n.y));
    white+=.044*noise(c*vec2(.13,.02));
    float glint=.49*sq(S(.72,.98,noise(c*vec2(.81,.065))))*(.11+white);
    float k=.005+.014*hair+white*hair*hair+glint;
    vec3 crown=vec3(.009,.006,.011)+vec3(.87,.908,1.)*k;
    // Wet locks over the nape. Their lengths and waves vary with depth.
    vec3 layer=nape(height);
    float s=atan(h.x/layer.x,(layer.z-h.z)/layer.y)*90.;
    float tail=s-.064*height-2.27*sin(.046*height+.062*s)+1.54*sin(.082*height+.103*s);
    float shift=grain(vec2(.047*s,.024*height));
    vec2 fall=vec2(tail*1.23+shift*2.8+.6*grain(vec2(.16*s,.069*height)),height);
    float lock=filament(fall);
    float line=noise(fall*vec2(.35,.026));
    float flash=S(.41,.97,line+.13*shift);
    float sheen=pow(sat(.5+.5*n.x),4.);
    float shine=.049+.02*shift+.114*flash+.067*sat(1.-n.z)+.061*sheen;
    vec3 loose=vec3(.012,.009,.017)+vec3(.85,.87,1.)*(shine*pow(lock,2.25)+.017*lock);
    float back=S(-28.,-105.,h.z);
    vec3 resultHair=mix(crown,loose,S(217.-103.*back,288.-56.*back,height));
    if(BACKDROP==0){
        float rim=pow(sat(-.91*n.x-.40*n.y),5.)*S(165.,54.,project(headPoint(h)).x);
        resultHair+=vec3(.153,.248,.498)*rim*(.32+.96*hair+.35*lock);
    }
    return resultHair;
}
// Irregular tufts with shorter tapering hairs along the skin. Use
// coordinates on the head so the temples keep their shape in profile.
vec3 roots(vec3 base,vec3 p,vec3 n,bool isHair){
    if(p.z<4.||p.y>248.||p.y<72.)return base;
    float x=abs(p.x),s=sign(p.x);
    // Thin the last short hairs just ahead of the helix.
    float d=hairEdge(p)+6.1*G((p.z-20.)/12.,(p.y-227.)/15.);
    if(d>27.||d< -32.)return base;
    float side=S(94.,51.,p.z)*S(54.,86.,x);
    float dy=p.y-122.;
    // Local streamlines sweep back in shallow groups. Vary the angle
    // along the forehead and curl the shorter hairs at the temples.
    float u=p.x+(.18+.0039*p.x+.18*sin(.091*p.x))*dy-.0021*dy*dy;
    u+=1.63*sin(.079*p.x+.071*dy)+.61*sin(.232*p.x+.067*dy);
    float arc=p.x-.31*s*p.z+1.14*s*(p.y-126.);
    arc+=s*3.26*sin(.138*p.z-.033*dy+.8*s);
    // The last hairs turn down beside the ear, away from the swept crown.
    float taper=side*S(176.,224.,p.y);
    arc+=s*taper*(1.12*(33.-p.z)+.93*sin(.22*p.z+.054*dy));
    float line=mix(u,arc,side);
    float tuft=grain(vec2(.16*line,3.3*s));
    float breakup=grain(vec2(.341*line,.047*d));
    // Fade out the clumps where only downy hairs remain beside the ear.
    float edge=d+2.42*tuft+1.31*breakup;
    edge+=side*(1.47*grain(vec2(.073*line,1.42*s))+.84*breakup)+1.1*taper;
    float fine=grain(vec2(1.39*line+.04*dy,.072*d));
    float tips=S(213.,234.,p.y)*side;
    edge=mix(edge,d+2.5+.62*breakup,tips);
    float veil=S(9.-2.*taper,-11.9-2.3*side,edge+.84*breakup);
    float density=sat(veil+.115*fine*veil*(1.-veil)*4.);
    vec3 dark=(isHair?base:inkHair(p,n))*(.82+.18*fine);
    dark+=vec3(.047,.023,.014)*S(-13.,2.,edge)*(.45+.21*breakup);
    vec3 skin=isHair?vec3(.61,.398,.283)*(.84+.15*n.z+.041*breakup):base;
    // Fine separated strands extend past the main root line. Each one
    // starts with a fine tip, then thickens and darkens into the cap.
    float strokes=0.;
    float track=line+.57*grain(vec2(.138*line,.086*d));
    for(int i=-4;i<=4;i++){
        float index=floor(track)+float(i);
        vec2 seed=vec2(index,5.24*s);
        float j=hash(seed),k=hash(seed+23.2);
        float reach=1.2+3.4*j+(6.7+3.9*side)*k*k;
        reach+=side*(1.4*tuft-1.7*taper);
        float t=sat((d+7.5)/(reach+7.5));
        float path=index+j+(.48+1.53*k)*sin(.197*d+6.28*j)+1.63*(k-.5)*t*t;
        path+=side*(1.09*tuft*t*t+.8*(j-.5)*t);
        float w=(.10+.115*j)*S(1.,.12,t);
        float strand=S(w+.31,.018,abs(path-track))*S(1.,.42,t);
        strokes=max(strokes,strand*(.22+.49*j));
    }
    float baby=grain(vec2(.082*line,1.09*(edge-.64*breakup)));
    density+=(1.-density)*(.66*strokes+.13*S(11.,1.,d)*sat(baby+.31));
    density*=1.-.59*tips*S(-6.,4.,d);
    vec3 blended=mix(skin,dark,density);
    return mix(base,blended,S(4.,15.,p.z)*S(247.,224.,p.y)*S(26.,17.,abs(d)));
}
// Trace fine cubic hairs in head space. The root and its tangent are
// fixed to the scalp. A lighter tip responds to the two existing hair
// springs and to gravity as the head tilts.
vec3 templeHair(vec3 color,vec2 p,float depth){
    float feather=clamp(.64*pixelWidth,.105,1.95);
    float alpha=0.,light=0.,shade=0.;
    for(int side=0;side<2;side++){
        float s=side==0?-1.:1.;
        vec3 center=project(headPoint(vec3(s*104.,216.,25.)));
        vec3 axis=worldDir(vec3(0,1,0));
        vec2 local=p-center.xy;
        float dy=local.y/axis.y;
        if(abs(dy)>168.||abs(local.x-axis.x*dy)>99.||depth>center.z+121.)continue;
        // Guide hairs at the forehead, temple, sideburn and back of the ear.
        for(int group=0;group<4;group++){
            vec3 a,b,c,d;
            if(group==0){
                a=vec3(84.,128.,60.); b=vec3(85.,142.,82.);
                c=vec3(97.,146.,57.); d=vec3(95.,168.,63.);
            }else if(group==1){
                a=vec3(96.,162.,51.); b=vec3(96.,181.,72.);
                c=vec3(107.,202.,35.); d=vec3(102.,220.,50.);
            }else if(group==2){
                a=vec3(103.,181.,24.); b=vec3(107.,206.,48.);
                c=vec3(105.,231.,24.); d=vec3(108.,259.,38.);
            }else{
                a=vec3(107.,166.,-14.); b=vec3(120.,195.,-30.);
                c=vec3(123.,246.,-18.); d=vec3(116.,301.,-32.);
            }
            vec3 mirror=vec3(s,1.,1.);
            vec3 root=project(headPoint(a*mirror));
            vec3 end=project(headPoint(d*mirror));
            if(p.y<root.y-4.||p.y>end.y+38.||depth>max(root.z,end.z)+40.)continue;
            if(abs(p.x-mix(root.x,end.x,ramp(root.y,end.y,p.y)))>43.)continue;
            for(int i=0;i<3;i++){
                float j=float(i)-1.;
                vec2 seed=vec2(float(group)*4.+j,s*31.);
                float k=hash(seed),v=hash(seed+9.71),r=hash(seed+81.2);
                float spread=group==3?1.32:1.;
                // Two close fibres share a lock. One finer hair breaks free.
                float split=i==0?-.24:i==1?.10:.92;
                vec3 mid=b+vec3(1.6*j,7.*k-3.,3.6*split)*spread;
                vec3 bend=c+vec3(3.7*k-1.8,10.*r-5.,6.*split+3.*v-2.)*spread;
                float trim=(i==0?10.:i==1?-5.:-16.)+12.*v-6.+s*4.;
                vec3 tip=d+vec3(7.*r-3.,trim,10.*k-4.+3.*j)*spread;
                // Let the ear hide part of the outer lock. The two sides
                // emerge at slightly different heights behind the lobe.
                if(group==3){
                    mid.x+=2.6*j-1.24*s;
                    bend.x+=3.86*j+.82*s;
                    tip.x+=4.*s+1.92*j;
                    tip.y-=s*11.;
                }
                float span=tip.y-a.y;
                vec3 lag=mix(bendNeck,bendEnds,.15+.26*k);
                vec3 move=vec3(s*(lag.x*tip.z+.5*lag.z*span+.56*headX.y*span),
                               0.,-s*lag.x*tip.x+lag.y*(tip.y-284.)+.57*headZ.y*span);
                move*=S(18.,107.,span)*(.78+.41*r);
                bend+=.26*move;
                tip+=move;
                // A shallow residual wave separates the ends as they unwind.
                vec3 curl=worldDir(vec3(s*(.68+1.22*r),0.,2.2+1.8*k))*min(1.,span/71.);
                float phase=2.6*j+1.2*s+float(group)*.97;
                float turns=6.1+3.5*v;
                if(group==3){curl.x*=2.14;turns+=2.8;}
                // Project the cubic and solve for the current scanline.
                // Its depth determines visibility against the cheek and helix.
                vec3 u=worldDir((mid-a)*mirror);
                vec3 v2=worldDir((bend-a)*mirror);
                vec3 w=worldDir((tip-a)*mirror);
                vec3 A=w-3.*(v2-u),B=3.*(v2-2.*u),C=3.*u;
                float y=p.y-root.y;
                if(y<=0.||y>=w.y+abs(curl.y))continue;
                float t=y/w.y;
                vec3 hit=vec3(0.),tangent=vec3(0.);
                for(int stepIndex=0;stepIndex<4;stepIndex++){
                    float angle=turns*t+phase;
                    float wave=sin(angle),weight=t*t*(3.-2.*t);
                    hit=((A*t+B)*t+C)*t+curl*(weight*wave);
                    tangent=(3.*A*t+2.*B)*t+C+curl*(6.*t*(1.-t)*wave+weight*turns*cos(angle));
                    if(stepIndex<3)t=sat(t-(hit.y-y)/max(5.,tangent.y));
                }
                hit+=root;
                float gap=hit.z-depth;
                if(gap<-.28||abs(hit.x-p.x)>6.)continue;
                vec2 norm=normalize(vec2(tangent.y,-tangent.x));
                float dist=dot(p-hit.xy,norm);
                float width=(.127+.076*k)*(i==0?1.15:i==1?.96:.76)*S(1.,.49,t);
                if(group==0)width*=.77;
                if(group==3)width*=.85;
                float strand=S(width+feather,max(0.,width-feather),abs(dist));
                strand*=min(1.,1.56*width/feather)*S(-.28,.26,gap)*S(.0,.17,t);
                alpha=1.-(1.-alpha)*(1.-strand*(.52+.24*r));
                float sheen=bell((t-.26-.44*v)/.15)*(.36+.64*k);
                light+=strand*sheen;
                float penumbra=.56+.18*clamp(gap,0.,16.)+feather;
                shade+=S(16.,.6,gap)*width/penumbra*bell((dist-.25*gap)/penumbra);
            }
        }
    }
    vec3 ink=vec3(.047,.028,.026)+vec3(.18,.19,.23)*min(light,1.);
    return mix(color*(1.-.49*min(.57,shade)),ink,alpha);
}
// Project each loose lock in the same space as the solid hair. Solve
// for its height along the projected vertical, then depth-test the fibres.
vec3 looseHair(vec3 c,vec2 p,float depth){
    vec3 axis=worldDir(vec3(0,1,0));
    vec3 middle=project(headPoint(vec3(0,355,-72)));
    if(abs(p.x-middle.x)>178.||abs(p.y-middle.y)>384.||depth>middle.z+121.)return c;
    float cover=0.,light=0.;
    float blur=clamp(.64*pixelWidth,.28,1.64);
    for(int i=0;i<57;i++){
        float id=float(i);
        float a=hash(vec2(id,1.17));
        float b=hash(vec2(id,3.11));
        float theta=(id+.78*a)*.0771-2.42;
        vec3 outward=vec3(sin(theta),0.,-.67*cos(theta));
        vec3 radial=worldDir(outward);
        vec3 start=middle+radial*101.;
        float dy=(p.y-start.y)/axis.y;
        if(abs(dy)>359.||abs(p.x-start.x-dy*axis.x)>65.+71.*S(31.,163.,dy))continue;
        float y=355.+dy;
        float root=190.+83.*b;
        float t=ramp(root,568.+125.*a,y);
        if(t<=0.||t>=1.)continue;
        vec3 layer=nape(y);
        float wave=3.7*sin(.049*y+21.*a)+4.8*sin(11.*b+.026*y)+1.2*sin(.084*y+8.*b);
        float fan=S(227.,381.,y)*(6.3+10.*b)*S(601.,450.,y);
        float offset=layer.x-101.+wave+22.*b-4.-26.*sq(1.-t)-23.*sq(t)+fan-2.56*bell((theta+1.84)/.61);
        vec3 delta=offset*radial+worldDir(vec3(0,0,layer.z+72.+(.67*layer.x-layer.y)*cos(theta)));
        vec3 base=start+axis*(dy-delta.y/axis.y)+delta;
        if(abs(p.x-base.x)>9.+46.*S(245.,560.,y))continue;
        // Carry the finer locks with the mass, varying their inertia.
        // Correct the projected height as well as the occlusion depth.
        vec3 point=vec3(0.,y,layer.z+(.67*layer.x-layer.y)*cos(theta))+(101.+offset)*outward;
        vec3 motion=worldDir(lockOffset(point,.16+.49*a-.24*b));
        base+=motion-axis*(motion.y/axis.y);
        if(abs(p.x-base.x)>9.||depth>base.z+3.)continue;
        float fade=S(1.,.54,t)*S(.02,.21,t);
        float f=sin(.86+theta*4.+y*.074);
        for(int j=0;j<5;j++){
            float k=float(j);
            float r=hash(vec2(id+36.,k-7.1));
            float strand=base.x+(.57+1.98*t)*(k-2.)+1.18*sin(.062*y+r*5.)+.82*f+.42*sin(y*.13+k+id);
            float d=abs(p.x-strand);
            float thick=(.094+.251*r)*(.31+.79*fade);
            float opacity=S(thick+blur,thick-blur,d)*S(.0,.23,fade)*S(-2.,1.,base.z-depth);
            opacity*=min(1.,(thick+.27)/blur);
            cover=max(cover,opacity);
            light+=opacity*sq(sat(.61*sin(.054*y+.5*k+a*63.)+.36))*.083;
        }
    }
    return mix(c,vec3(.016,.012,.019),cover*.86)+vec3(.76,.85,1.)*light;
}
vec3 haloHair(vec3 c,vec2 p,float depth){
    vec3 origin=pivot+modelDir(vec3(p-pivot.xy,0.));
    vec3 q=localPoint(origin);
    vec3 rd=localPoint(origin+eyeAxis)-q;
    vec3 r=vec3(111.,139.,141.);
    vec3 center=vec3(0,181,-5);
    float z=-dot((q-center)/r,rd/r)/dot(rd/r,rd/r);
    if(z<depth-12.)return c;
    q+=rd*z;
    float d=scalp(q);
    if(q.y>225.||d< -21.||d>13.)return c;
    float roots=hairEdge(q);
    if(roots>0.)return c;
    float a=atan(q.x,-q.y+181.)+.005*q.z;
    float offset=d+1.44+capInset(q,roots);
    if(offset>7.)return c;
    float amount=0.,g=0.;
    for(int i=0;i<18;i++){
        float k=float(i);
        float b=hash(vec2(k,3.91));
        float h=hash(vec2(k,33.1));
        float u=fract(a*.49+13.2*b)-.5;
        float wave=1.56*sin(a*15.+b*11.7)+.72*grain(vec2(k,a*30.));
        float level=2.28*b+1.9*h+wave-(210.+322.*h)*u*u;
        float alpha=S(.54,.02,abs(offset-level))*S(.33,.14,abs(u));
        amount=max(amount,alpha);
        g+=alpha*.084*sq(sin(h+a*9.));
    }
    float wisp=S(5.,.71,d)*S(225.,166.,q.y);
    return mix(c,vec3(.025,.021,.026),.37*amount*wisp)+g*wisp;
}

// Multi-scale variation in melanin, capillary tint, skin relief and oil film.
vec2 dermisUV(vec3 p,float id){
    if(id==1.){
        // Wrap the pores around the temple and jaw. A planar projection
        // stretches them into streaks when the face is seen in profile.
        // Carry the skin detail with the brow and alar wings.
        if(p.z>41.&&p.y>132.&&p.y<246.){
            float x=abs(p.x);
            float tension=S(132.,214.,p.y)*S(246.,213.,p.y)*S(92.,68.,x)*S(41.,85.,p.z);
            p.y-=.76*browShift(p.x)*tension;
            p.x+=.83*sign(p.x)*browGather(x)*S(0.,17.,x)*tension;
        }
        // Map freckles, pores and pigment back through the same moving
        // pad. The skin travels up and outward, pinned at the temple.
        if(p.z>24.&&p.y>244.&&p.y<353.){
            float x=abs(p.x);
            float pad=S(13.,45.,x)*S(97.,69.,x)*S(24.,64.,p.z)
                     *S(244.,270.,p.y)*S(353.,306.,p.y);
            float pull=lipPull*pad*S(260.,319.,p.y);
            p.y+=3.65*cheekDrive(p.x)*pad+4.4*pull;
            p.x-=sign(p.x)*(1.2*cheekDrive(p.x)*pad+3.2*pull);
        }
        if(p.z>82.&&p.y>255.&&p.y<313.)p.xy=nasalRest(p.xy);
        float side=S(56.,97.,abs(p.x));
        float u=p.x*(1.+.000023*p.x*p.x);
        if(side>0.)u=mix(u,119.*atan(p.x,p.z-5.),side);
        return vec2(u,p.y-.18*p.z);
    }
    if(id==2.){
        vec2 q=vec2(p.x-pivot.x,p.z);
        float arc=atan(q.x,q.y)*(.54*length(q)+35.);
        return vec2(arc,p.y+.109*p.z);
    }
    return vec2(p.x-.33*p.z,p.y+.26*p.z);
}
float flecks(vec2 uv){
    vec2 cell=floor(uv),f=fract(uv);
    vec2 center=.23+.53*vec2(hash(cell),hash(cell+71.));
    float k=hash(cell+20.21);
    return S(.77,1.,k)*bell(length(f-center)/(.045+.091*hash(cell+1.63)));
}
// Freckles sit in the pigment, under the specular film. Disturb the
// outline of each spot and soften its edge at the current resolution.
float sunSpots(vec2 uv,float pitch,float density){
    vec2 grid=uv/pitch;
    vec2 cell=floor(grid);
    float pick=hash(cell+10.17);
    if(pick>density)return 0.;
    vec2 center=.22+.56*vec2(hash(cell+.53),hash(cell.yx+9.76));
    vec2 d=(fract(grid)-center)*pitch;
    float r=.39+.82*sq(hash(cell+42.16));
    float dist=length(d*vec2(.88,1.12))+.18*grain(uv*1.48);
    float w=.31+.23*pixelWidth;
    return (.41+.59*hash(cell-12.3))*S(r+w,r-w,dist);
}
// Small pigment marks on the resting torso, below the skin's oil film.
float mole(vec2 d,float r){
    if(dot(d,d)>16.)return 0.;
    float edge=.32+.34*pixelWidth;
    float dist=length(vec2(d.x+.16*d.y,d.y*1.12))+.14*grain(d*1.12+r);
    return S(r+edge,r-edge,dist)*(.87+.13*grain(d*1.48));
}
float bodyMoles(vec3 p){
    if(p.z<4.||p.y<455.||p.y>555.)return 0.;
    vec2 q=vec2(p.x-pivot.x,p.y);
    float marks=.94*mole(q-vec2(-94.,509.),1.62)
               +.64*mole(q-vec2(-134.,486.),1.08)
               +.84*mole(q-vec2(47.,537.),1.36)
               +.71*mole(q-vec2(98.,498.),1.13)
               +.98*mole(q-vec2(161.,522.),1.54);
    return marks*S(4.,21.,p.z);
}
vec3 skinTone(vec3 p, vec2 uv,float id){
    float x=abs(p.x),y=p.y;
    vec3 pigment=vec3(.389,.186,.105);
    if(id==1.){
        float cheek=G((x-61.)/37.,(y-283.-5.*(1.-cheekLift)+.35*(x-57.))/25.);
        float forehead=G(x/71.,(y-174.)/43.);
        float temple=G((x-91.)/28.,(y-211.)/82.);
        float nose=G(x/25.,(y-288.)/18.);
        float muzzle=G(x/47.,(y-334.)/34.);
        float highlight=G((x-49.)/31.,(y-267.-5.*(1.-cheekLift)+.25*(x-45.))/15.);
        float hollow=G((x-68.)/23.,(y-312.+.58*(x-60.))/13.);
        float pole=G((x-16.)/8.,(y-262.)/26.);
        pigment*=1.+.048*forehead+.074*highlight-.118*temple-.091*muzzle
                      -.135*hollow-.098*pole-.096*G((x-46.)/27.,(y-233.)/24.);
        pigment*=1.+vec3(.094,-.12,-.089)*cheek+vec3(.061,-.112,-.066)*nose;
        pigment*=1.-.209*G((x-84.)/27.,(y-337.)/50.);
        pigment*=1.-.13*G((x-46.)/21.,(y-254.)/9.2);
        pigment*=1.-.157*G(x/19.,(y-305.)/6.2);
        pigment*=1.-.188*G(x/25.,(y-358.)/6.8);
        pigment+=vec3(.012,.008,.006)*highlight;
        float hairshadow=S(11.,-7.,hairEdge(p))*S(240.,212.,y);
        pigment*=1.-.42*hairshadow;
    }else if(id==3.){
        pigment*=vec3(1.04,.97,1.01);
    }else{
        pigment*=vec3(.978,.964,.898);
        pigment*=1.-vec3(.71,.83,.85)*bodyMoles(p);
        float chin=G((p.x-pivot.x)/76.,(y-367.+.004*sq(p.x-pivot.x))/39.);
        pigment*=1.-vec3(.73,.798,.79)*chin*S(-8.,42.,p.z);
        pigment*=1.-.31*bell((neckline(p)-1.9)/2.6)*S(165.,131.,abs(p.x-pivot.x));
    }
    // Broad, low-contrast capillary colour, separate from the pore relief.
    float flush=.62*grain(uv*.031)+.38*grain(uv*.079+14.2);
    pigment*=1.+vec3(.051,-.051,-.029)*flush;
    float mottle=grain(uv*.119)+grain(uv*.049)*1.19;
    float melanin=grain(uv*.35)+grain(uv*.787)*.9+grain(uv*1.65);
    pigment*=1.+vec3(.019,.025,.023)*mottle+vec3(.025,.029,.03)*melanin;
    float freckles=.27*flecks(uv*.17)+.36*flecks(uv*.11)+.21*flecks(uv*.32);
    if(id==1.){
        float cheekArea=G((x-71.)/26.,(y-274.)/23.);
        freckles+=cheekArea*(.47*flecks(uv*.28)+.42*flecks(uv*.38+28.));
        if(y>247.&&y<318.&&p.z>19.){
            float arc=y-276.-4.3*(1.-cheekLift)+.23*max(0.,x-50.)+.97*sign(p.x);
            float mask=G((x-55.)/32.,arc/15.7)+.8*G(x/22.,(y-269.)/10.1);
            mask*=S(249.,260.,y)*S(313.,289.,y)*S(23.,53.,p.z);
            float field=.92+.27*grain(uv*.079);
            float spots=sunSpots(uv,6.63,.71)+.56*sunSpots(uv+27.51,4.04,.44);
            pigment*=1.-vec3(.44,.59,.65)*min(.86,field*mask*spots);
        }
        pigment*=1.+vec3(.029,.034,.031)*grain(uv*.059)*cheekArea;
    }
    pigment*=1.-.61*freckles;
    return pigment;
}
vec3 pores(vec2 uv){
    // Small depressions in the oil film make the reflections break
    // on one edge of each pore instead of white specks on flat skin.
    vec2 cell=floor(uv*.906),f=fract(uv*.906);
    vec2 delta=f-.27-.46*vec2(hash(cell),hash(cell+12.47));
    float width=.093+.099*hash(cell-36.25);
    vec2 dent=delta/width*bell(length(delta)/width);
    vec2 grainA=vec2(grain(uv*.79),grain(uv*.83+88.3));
    vec2 grainB=vec2(grain(uv*1.65),grain(uv*1.72+4.1));
    vec2 grainC=vec2(grain(uv*3.3),grain(uv*3.2+14.6));
    return vec3(.022*grainA+.027*grainB+.031*grainC-.135*dent,0.);
}
float oilMask(vec3 h,float id){
    if(id==2.)return .117+.46*G((h.x-196.)/47.,(h.y-439.)/59.)+.37*G((h.x-279.)/89.,(h.y-475.)/21.)+.14*G((h.x-147.)/67.,(h.y-535.)/56.);
    if(id==3.)return .32;
    float x=abs(h.x),y=h.y;
    float spec=.091+.374*G((x-51.)/26.,(y-273.-5.*(1.-cheekLift)+.137*(x-53.))/20.)
                     +.422*G(x/61.,(y-171.)/48.)+.259*G(x/17.,(y-279.)/27.)
                     +.13*G((x-25.)/21.,(y-306.)/18.)+.20*G(x/29.,(y-375.)/16.)
                     +.16*G((x-85.)/17.,(y-253.)/91.);
    spec*=1.-.79*G((x-51.)/33.,(y-255.+.16*(x-49.))/11.8);
    return spec;
}
float vermilion(vec4 m,vec2 p){
    float a=min(min(p.y-m.x,m.w-p.y),smileWidth-abs(p.x));
    return S(-2.81,2.35,a+.28*grain(p*.68));
}
vec3 lipColor(vec4 m,vec2 p){
    float blend=1.41*(1.-lipPart);
    float lower=S(m.y-blend,max(m.y+.01,m.z+blend),p.y);
    float center=1.-S(.48,1.02,abs(p.x)/smileWidth);
    float rim=S(.2,4.,min(m.w-p.y,p.y-m.x));
    float v=p.x+.012*p.x*(p.y-m.z)+.14*sin(p.x*.57+p.y*.41);
    float furrow=abs(grain(vec2(v*1.39,p.y*.183)));
    vec3 tint=mix(vec3(.209,.048,.037),vec3(.361,.1,.093),lower);
    tint*=.49+.51*center;
    tint*=.83+.17*rim;
    tint*=1.+.088*grain(p*.68)+.09*grain(p*1.8)-.184*furrow;
    return tint;
}
vec3 lipFinish(vec3 c,vec3 h,vec4 m,float cover){
    float x=abs(h.x),y=h.y;
    float v=y-m.z-.27*grain(vec2(h.x*.33,y*.53));
    float lines=grain(vec2(1.36*h.x+.021*y,.23*y))+.57*grain(h.xy*2.4);
    float wet=G(x/28.,(v-6.5)/3.3)+.48*G((x-12.)/13.,(y-m.y+6.)/2.6);
    float light=grain(vec2(1.07*h.x,.57*y))+.6*grain(h.xy*2.5);
    float moisture=pow(sat(.354+.64*lines+.22*light),3.5);
    c+=vec3(1.,.89,.86)*(.147*wet*moisture+.204*G((h.x+4.)/18.,(v-6.6+.86*lines)/3.45)*sat(.49+.52*light))*cover;
    c+=vec3(.083,.053,.046)*G((x-9.)/7.,(y-m.x-.48)/1.21);
    c+=vec3(.115,.058,.054)*G(x/29.,(v-1.8)/1.65)*(.7+.43*grain(h.xy*.71));
    float edge=min(y-m.y,m.z-y);
    float depth=lipDepth(h);
    float inside=S(-.2,10.3,depth)*S(-7.1,.43,edge-.064*depth);
    inside*=S(smileWidth+.5,smileWidth-4.,x);
    float corner=G((x-smileWidth)/5.4,(y-m.y)/4.96);
    c*=1.-.346*corner;
    float fold=bell((h.x+1.6)/26.);
    float inner=S(-2.,1.7,edge)*S(1.,4.,depth);
    c*=1.-.14*fold*inner;
    c+=vec3(.079,.042,.038)*G(h.x/22.,(v-6.3)/2.8)*(.8+.4*light);
    // Along the crest of the lip the oil film catches a broken glint.
    float stripe=bell((v-6.2-.35*lines-.067*h.x)/1.32);
    c+=vec3(1.,.94,.88)*.269*stripe*pow(sat(.42+.64*light),3.)*fold*cover;
    vec3 mouth=vec3(.283,.091,.08)*(.53+.47*S(22.,6.,depth));
    // Warm inner lip below the lower incisors, following their curvature.
    float innerLip=S(1.,8.,jawDrop)*S(3.,12.,depth)*S(22.,14.,depth)*S(-4.,.8,v);
    mouth+=vec3(.105,.029,.021)*innerLip;
    float seam=bell((v+.13)/(.62+.46*bell((x-smileWidth+5.)/6.)));
    float contactLine=S(.36,.04,lipPart)*S(smileWidth+1.,smileWidth-3.,x);
    c*=1.-.26*contactLine*bell(v/3.4);
    c=mix(c,vec3(.079,.019,.024),.92*contactLine*seam);
    // Wet margins stay in shadow while there is only a narrow slit.
    float shadow=S(.49,.09,lipPart)*S(-2.,0.,edge)*cover;
    c*=1.-.39*shadow;
    return mix(c,mouth,inside*S(0.,.18,lipPart));
}
vec3 enamelColor(vec3 p,vec3 n){
    vec4 m=lips(p.xy),tooth=crown(p);
    float t=abs(tooth.y),v=tooth.z,arc=tooth.w;
    // Soft upper lip shadow, warmer toward the canine and in the
    // embrasures. Slightly translucent blue-grey incisal edges.
    float high=p.y-m.y,low=m.z-p.y;
    float side=S(12.,49.,arc);
    float depth=lipDepth(p);
    // The upper lip shields the crowns from the softbox. Toward the
    // corners the lip is closer and only warm bounce light gets in.
    float hood=high-.31*depth;
    float shade=(.476+.524*S(-1.5,7.54,hood))*(.81+.19*S(-.3,3.1,low));
    shade*=(1.-.41*side)*(1.-.85*S(28.,43.,arc));
    shade*=1.-.139*S(.72,1.06,t);
    float glancing=1.-sat(headEye.z);
    float margin=min(high,low)-.158*depth;
    shade*=1.-glancing*(.224+.17*S(6.,.1,margin));
    // The backs of the incisors and the lateral teeth receive
    // little direct light, even when the jaw opens fully.
    shade*=1.-.62*S(1.,17.,jawDrop)*S(7.,15.,depth);
    shade*=1.-S(14.,33.,arc)*(.45*S(0.,1.,glancing)+.19*laugh);
    shade*=1.-.17*laugh*S(22.,6.,margin)*S(.24,.8,glancing);
    shade*=.74+.26*sat(dot(n,normalize(vec3(.17,-.25,1.))));
    float canine=bell((arc-25.8)/7.);
    float cool=S(-3.4,.38,v+.26*grain(p.xy*.62));
    vec3 base=mix(vec3(.849,.782,.729),vec3(.754,.731,.726),cool);
    base*=1.-vec3(.012,.035,.073)*canine;
    base*=1.-vec3(.015,.027,.049)*bell((arc-16.1)/4.8);
    base*=1.+.01*grain(p.xy*.62)+.009*grain(vec2(p.x*1.82,p.y*.27));
    float film=lobe(n,vec3(-.17,-.08,1.),88.)+.42*lobe(n,vec3(.44,-.16,1.),55.);
    float gleam=.082*film+.017*bell((v+3.6+.5*t)/1.4);
    gleam+=.15*lobe(n,vec3(-.41,-.11,1.),275.)*S(-2.,-6.,v);
    vec3 color=(base+gleam)*shade+vec3(.105,.047,.035)*(1.-shade);
    color+=vec3(.092,.036,.021)*S(6.9,.4,high);
    color+=vec3(.081,.022,.01)*S(3.6,.1,low);
    // Less light reaches the stationary teeth at the first separation.
    float exposure=.23+.77*S(.128,.475,lipPart);
    return mix(vec3(.167,.051,.055),color,S(.061,.42,shade)*exposure);
}
vec3 nasal(vec3 c,vec3 h){
    h.xy=nasalRest(h.xy);
    float x=abs(h.x),y=h.y;
    float nostril=S(2.44,-.19,naris(h))*S(292.9,295.1,y);
    float groove=G((x-27.6+.047*sq(y-290.))/2.5,(y-291.)/7.7);
    c*=1.-vec3(.141,.195,.166)*groove;
    c*=1.-.219*G(x/22.,(y-298.7)/5.41);
    c=mix(c,vec3(.103,.038,.036),nostril*.83);
    return c;
}
vec3 silver(vec3 n){
    vec3 r=reflect(vec3(0,0,-1),n);
    float k=.15+.24*S(-.04,-.69,r.y)+.32*bell((r.y-.06)/.13)+.18*S(.42,.94,r.y);
    k+=.66*bell((r.x+.73)/.17)+.87*bell((r.x-.22)/.28)*S(.1,-.11,r.y);
    k+=.54*bell((r.z+.46)/.09)+.18*sq(1.-n.z);
    return mix(vec3(1.,.82,.69),vec3(.91,.94,1.),S(-.13,.31,-r.y))*k;
}
// The facets on the pavilion reflect different parts of the same
// environment as the silver rim. A broad table covers the centre.
vec3 aquamarine(vec3 q,vec3 n){
    vec2 uv=pear(dropPoint(chainPoint(q)))/5.68;
    float r=length(uv);
    float angle=atan(uv.y,uv.x)*1.9098593;
    float wedge=fract(angle);
    float ring=step(.39+.37*abs(2.*wedge-1.),r)+step(.94-.29*abs(2.*wedge-1.),r);
    float a=(floor(angle+.5*step(1.5,ring))+.5)*PI/6.;
    float slope=.38+.26*ring;
    vec3 facet=normalize(vec3(slope*cos(a),slope*sin(a),1.));
    facet.yz=turn(facet.yz,dropAngles.y);
    facet.xy=turn(facet.xy,-dropAngles.x);
    facet.yz=turn(facet.yz,.366);
    vec3 m=viewDir(facet);
    vec3 env=reflect(vec3(0,0,-1),m);
    float panel=bell((env.x+.57)/.26)+.67*bell((env.y+.23)/.28);
    float glint=bell((env.x-.42)/.095)+.88*bell((env.y-.51)/.15);
    float inner=.36+.54*bell((env.x+env.y)/.58);
    vec3 water=mix(vec3(.015,.14,.26),vec3(.31,.77,.89),inner);
    vec3 stone=water*(.44+.76*panel)+vec3(.8,.975,1.)*glint;
    stone=mix(stone,vec3(.58,.86,.95),.39*S(.49,.36,r));
    return stone+.72*lobe(n,vec3(-.41,-.58,.83),96.)+.19*S(.86,1.,r);
}
// The fabric coordinates follow the resting torso through the breath.
// Tilt each sequin independently so it lights up only in a narrow arc.
vec3 sequins(vec2 uv,vec3 n){
    vec2 grid=turn(uv,.31)/2.83;
    grid.x+=.5*mod(floor(grid.y),2.);
    vec2 cell=floor(grid);
    vec2 rnd=vec2(hash(cell),hash(cell+43.51));
    vec2 d=fract(grid)-.5+.23*(rnd-.5);
    float size=.31+.12*rnd.y;
    float aa=min(.3,.042+.107*pixelWidth/max(.42,n.z));
    float disk=S(size+aa,size-aa,length(d));
    vec2 tilt=vec2(hash(cell+5.61),hash(cell-15.4))-.5;
    vec3 facet=normalize(n+viewDir(vec3(tilt,0.))*.97);
    float key=lobe(facet,vec3(.34,-.41,.92),96.);
    float fill=lobe(facet,vec3(-.73,-.27,.74),123.);
    float rim=lobe(facet,vec3(.81,-.16,.46),74.);
    vec3 tint=mix(vec3(.61,.73,1.),vec3(1.,.76,.45),S(.48,.89,rnd.x));
    float glow=.06*rnd.y+1.34*key+1.14*fill+.82*rim;
    return tint*disk*glow;
}
// A few larger stones catch a cross-shaped reflection of the lights.
// Their centres are fixed in the cloth, including while motion is paused.
vec3 glints(vec2 uv,vec3 n){
    vec2 grid=turn(uv,-.19)/21.;
    vec2 cell=floor(grid);
    float seed=hash(cell+18.8);
    vec2 offset=vec2(hash(cell-12.9),hash(cell+7.61))-.5;
    vec2 d=turn(21.*(fract(grid)-.5-.53*offset),.26);
    float phase=seed*6.283+2.9*eyeAxis.x+1.7*eyeAxis.y;
    float flash=sat(.5+.5*cos(phase+1.13*studioTime));
    float strength=(.013+1.37*pow(flash,9.))*S(.15,.69,n.z);
    float w=.41+.23*pixelWidth;
    float core=bell(length(d)/(.65+w*.53));
    float rays=G(d.x/w,d.y/4.15)+G(d.y/w,d.x/3.76);
    return vec3(1.,.86,.65)*strength*(core+.47*rays+.124*bell(length(d)/3.6));
}
vec3 fabric(vec3 p,vec3 n){
    float v=neckline(p);
    float x=p.x-pivot.x;
    float arc=152.*atan(x/175.,(p.z+8.)/135.);
    vec2 uv=vec2(arc,p.y+.00039*arc*arc);
    float weave=noise(uv*vec2(1.53,2.6));
    float light=sat(dot(n,normalize(vec3(.3,-.6,.74))));
    float underArm=S(116.,165.,abs(x))*S(117.,33.,abs(p.z));
    float tension=bell((v+9.2)/1.52);
    float sheen=lobe(n,vec3(.28,-.49,.99),12.)+.69*lobe(n,vec3(-.84,-.19,.82),16.);
    vec3 base=vec3(.092,.084,.119)*(.54+.49*light+.147*weave-.22*tension);
    base+=vec3(.071,.077,.117)*sheen+.051*pow(1.-sat(n.z),2.);
    // Cut the sequin field at the seam. A continuous satin binding
    // catches the light along the roll and the lower folded edge.
    if(v> -10.){
        float roll=bell((v+1.75)/1.1)+.51*bell((v+6.65)/.82);
        float satin=.49+.35*light+.35*sheen+.1*weave;
        vec3 trim=vec3(.116,.113,.168)*satin+vec3(.21,.22,.27)*roll*(.36+.52*light+.59*sheen);
        base=mix(base,trim,S(-9.,-7.,v))*(1.-.37*tension);
    }
    vec3 sparkle=sequins(uv,n)+glints(uv,n);
    return (base+sparkle*S(-9.,-11.5,v))*(1.-.62*underArm);
}
vec3 subject(vec3 p,vec3 n,float id){
    float bodyWeight=id<=2.?id-1.:0.;
    bool joint=id>1.&&id<2.;
    float earWeight=id>2.&&id<=3.?id-2.:0.;
    if(joint||earWeight>0.)id=1.;
    if(MODE==1||MODE==3)return sculpt(p,n);
    if(MODE==2)return n*.5+.5;
    vec3 h=localPoint(p);
    vec3 bodyPoint=bodyWeight>0.?torsoPoint(p,h):p;
    if(id==2.)h=bodyPoint;
    if(id==7.)return enamelColor(h,n);
    if(id==9.){
        vec3 tooth=lowerCrown(h);
        float rim=lips(h.xy).z-h.y;
        float across=S(7.,29.,abs(h.x));
        float margin=.67+.33*S(-1.7,3.,rim);
        float light=(.57+.36*sat(n.z-.57*n.y))*margin;
        light*=1.-.79*across;
        light*=1.-.22*S(.65,1.02,abs(tooth.y));
        light*=.58+.42*sat(headEye.z-.45*headEye.y);
        float edge=bell((tooth.z+.7)/.65);
        vec3 ivory=mix(vec3(.552,.473,.421),vec3(.586,.552,.532),edge);
        vec3 bounce=vec3(.096,.036,.026)*S(4.,.1,rim);
        return mix(vec3(.162,.047,.043),ivory*light+bounce,S(1.,5.,jawDrop));
    }
    if(id==10.){
        float tip=S(73.,94.,h.z)*S(0.,10.,h.y-335.)*bell(h.x/24.);
        float crease=.79+.21*S(0.,5.,abs(h.x));
        return vec3(.135,.037,.04)+vec3(.175,.069,.067)*tip*crease*(.86+.16*grain(h.xy));
    }
    if(id==6.)return eye(h,n,lids(h.xy));
    if(id==5.)return silver(n)*(1.-.46*S(3.5,-.25,auricle(h)));
    if(id==11.)return silver(n)*vec3(1.08,1.11,1.17)+.058;
    if(id==12.)return aquamarine(torsoPoint(p,h)-vec3(pivot.x,0.,0.),n);
    if(id==8.)return fabric(torsoPoint(p,h),n);
    if(id==4.){
        vec3 lock=hairPoint(h);
        return roots(inkHair(lock,n),lock,n,true);
    }
    vec2 uv=dermisUV(id==1.?jawPoint(h):h,id);
    vec3 dye=skinTone(h,uv,id);
    vec3 bump=pores(uv);
    float oil=oilMask(h,id);
    float gloss=.693+.243*grain(uv*2.38)+.194*grain(uv*1.46)+.146*grain(uv*.76);
    oil*=max(.1,gloss);
    vec4 m=lips(h.xy);
    float cover=0.;
    if(id==1.&&h.z>70.&&abs(h.x)<58.&&h.y>301.&&h.y<386.){
        cover=vermilion(m,h.xy);
        dye=mix(dye,lipColor(m,h.xy),cover);
        oil=mix(oil,.129*max(.05,gloss),cover);
        bump.x+=.096*cover*grain(h.xy*vec2(1.37,.26));
    }
    // Anchor pore directions to the skin through the camera rotation.
    bump=id==2.?viewDir(bump):worldDir(bump);
    bump-=n*dot(bump,n);
    float shadow=1.;
    if(id==1.&&h.z>60.){
        float j=abs(h.x);
        float hood=G((j-51.)/26.,(h.y-232.)/18.);
        float faceShade=G((j-19.)/9.,(h.y-256.)/25.);
        shadow=1.-.086*hood-.073*faceShade;
        if(browUp>0.&&h.y>133.&&h.y<187.)shadow+=.29*forehead(h.xy);
        oil+=.181*G((j-8.3)/15.,(h.y-314.)/4.9);
    }
    if(earWeight>0.){
        vec3 e=earLocal(h);
        float x=earU(e.xy),v=e.y;
        float bowl=G((x+5.)/10.,(v-4.)/13.);
        float canal=G((x+8.)/4.9,(v-4.7)/6.7);
        float fossa=G((x+2.)/10.,(v+22.)/9.);
        float rim=length(vec2(x/earWidth(v),v/45.));
        float scapha=G((rim-.65)/.146,(v+16.)/27.);
        float cavity=S(-8.,-.5,e.z)*S(8.,.2,e.z);
        shadow*=1.-earWeight*cavity*(.22*bowl+.44*canal+.28*fossa+.21*scapha);
        float edge=S(3.,10.,e.z);
        vec3 earDye=skinTone(h,uv,3.)*mix(vec3(1.,1.02,1.),vec3(.85,.58,.51),cavity);
        earDye*=1.+.12*edge-.18*canal;
        dye=mix(dye,earDye,earWeight);
        oil=mix(oil,oilMask(h,3.)*gloss*(.47+.42*edge),earWeight);
    }
    if(joint){
        vec2 neckUV=dermisUV(bodyPoint,2.);
        dye=mix(dye,skinTone(bodyPoint,neckUV,2.),bodyWeight);
        oil=mix(oil,oilMask(bodyPoint,2.)*max(.1,gloss),bodyWeight);
        vec3 relief=viewDir(pores(neckUV));
        bump=mix(bump,relief-n*dot(relief,n),bodyWeight);
    }
    vec3 lit=lightSkin(p,n,bump,dye,oil,shadow,cover,bodyWeight,bodyPoint);
    if(id==2.&&h.y>382.&&h.y<558.){
        vec3 q=chainPoint(h-vec3(pivot.x,0.,0.));
        float chain=bell((necklaceLine(q)-1.16)/1.84);
        lit*=1.-.21*chain;
        if(abs(q.x)<38.&&q.y>500.&&q.z>53.){
            vec3 d=dropPoint(q);
            float drop=G((d.x+.85)/6.39,(d.y-2.1)/11.42)*S(53.,69.,q.z);
            lit*=1.-(.37-1.05*dropAngles.y)*drop;
        }
    }
    if(id==1.&&h.z>5.&&earWeight<1.){
        float a=abs(h.x);
        float crease=fineLines(h.xy)*S(21.,53.,h.z);
        lit*=1.-vec3(.125,.148,.153)*crease;
        float groove=G(smileFold(a,h.y)/4.32,(h.y-305.-7.*(1.-cheekLift))/18.);
        lit*=1.-mix(.026,.087,cheekLift)*groove;
        float y=h.y-12.5*(1.-lipPull)-cornerDrop;
        float dimple=G(smileDimple(a,h.y)/3.55,(y-316.-.025*h.x)/8.4);
        lit*=1.-.187*lipPull*dimple;
        lit*=1.-.086*lipPull*G((a-smileWidth-2.84-.06*(y-318.))/3.9,(y-322.)/8.1);
        lit+=vec3(.044,.034,.025)*lipPull*G((a-smileWidth-.84)/4.7,(y-311.+.2*(a-50.))/3.2);
        if(h.y<250.)lit=mix(roots(lit,h,n,false),lit,earWeight);
        if(h.y>184.&&h.y<268.)lit=eyes(lit,h);
        if(h.y>274.&&h.y<320.)lit=nasal(lit,h);
        if(a<58.&&h.y>301.&&h.y<386.)lit=mix(lit,lipFinish(lit,h,m,cover),S(smileWidth+4.,smileWidth-.8,a));
    }
    return lit;
}

// The distant lights have a soft aperture edge and a broad halo.
// Keep them in the camera frame while the subject turns.
float defocus(vec2 p,float x,float y,float radius,float blur){
    float r=length((p-vec2(x,y))*vec2(1.05,1.));
    float lens=S(radius+blur,radius-blur,r);
    return .69*lens+.13*bell((r-radius)/blur)+.31*bell(r/(1.84*radius));
}
vec3 evening(vec2 screen){
    vec2 p=screen-vec2(pivot.x,0.);
    float x=p.x+.026*(p.y-230.);
    float y=p.y;
    // A blue evening sky seen through the darker bands of a window.
    vec3 sky=mix(vec3(.115,.157,.222),vec3(.462,.515,.571),S(-132.,345.,y));
    sky+=vec3(.133,.099,.069)*G((x+81.)/185.,(y-14.)/146.);
    sky*=1.-.41*bell((x+199.)/28.)-.34*bell((x-114.)/25.);
    vec3 wall=vec3(.177,.13,.138)+vec3(.21,.124,.055)*bell((x-184.)/39.);
    wall+=vec3(.21,.14,.078)*G((x-130.)/82.,(y-296.)/156.);
    vec3 c=mix(sky,wall,S(81.,183.,x));
    c=mix(c,vec3(.084,.078,.114),.82*S(191.,501.,y));
    c+=vec3(.142,.083,.056)*G((x+163.)/47.,(y-336.)/112.);
    c+=vec3(.113,.107,.151)*G((x-33.)/196.,(y-187.)/129.);
    float amber=.63*defocus(p,172.,108.,18.,9.)+.31*defocus(p,192.,78.,13.,8.);
    amber+=.39*defocus(p,159.,206.,9.,6.)+.31*defocus(p,174.,210.,7.,6.);
    amber+=.60*defocus(p,201.,284.,28.,14.)+.26*defocus(p,149.,313.,13.,10.);
    amber+=.61*defocus(p,128.,367.,14.,7.)+.51*defocus(p,173.,382.,8.,6.);
    amber+=.34*defocus(p,-143.,320.,9.,7.)+.61*defocus(p,-174.,302.,17.,8.);
    amber+=.39*defocus(p,-194.,331.,11.,7.)+.53*defocus(p,-119.,382.,9.,6.);
    amber+=.32*defocus(p,-158.,398.,21.,14.)+.35*defocus(p,-225.,258.,15.,8.);
    float cool=.27*defocus(p,-180.,207.,21.,14.)+.23*defocus(p,-149.,225.,9.,6.);
    cool+=.32*defocus(p,-210.,362.,18.,10.)+.18*defocus(p,155.,419.,15.,13.);
    // Additional reflections enter the frame at wide aspect ratios.
    if(abs(p.x)>213.){
        float band=.5+.5*grain(vec2(.021*x,.002*y));
        c+=vec3(.087,.082,.101)*band*S(213.,279.,abs(x));
        amber+=.46*defocus(p,-296.,234.,14.,11.)+.54*defocus(p,-324.,201.,19.,10.);
        amber+=.57*defocus(p,297.,166.,14.,9.)+.32*defocus(p,319.,151.,9.,6.);
        amber+=.38*defocus(p,356.,284.,21.,12.)+.48*defocus(p,421.,268.,18.,11.);
        cool+=.18*defocus(p,-378.,280.,34.,16.)+.33*defocus(p,-405.,302.,20.,13.);
    }
    c+=amber*vec3(1.,.636,.302)+cool*vec3(.66,.83,1.);
    return c*(1.-.26*S(122.,386.,length(vec2(.96*x,.62*(y-228.)))));
}
// Thin high clouds and a slower bank on the horizon. Move each
// noise octave in the same direction but at a different speed.
float cloudField(vec2 u,float t){
    u.x-=t;
    float billow=grain(u);
    u+=vec2(.26,.43)*billow;
    return .56*billow+.28*grain(u*2.3+vec2(6.-.17*t,1.5))
          +.12*grain(u*5.4+vec2(2.-.52*t,4.))+.04*grain(u*10.1);
}
float stars(vec2 p){
    vec2 grid=p/17.;
    vec2 cell=floor(grid);
    float k=hash(cell+4.59);
    if(k<.61)return 0.;
    vec2 pt=fract(grid)-.16-.68*vec2(hash(cell+.63),hash(cell-22.35));
    float r=length(pt)*17.;
    return sq((k-.61)/.39)*(.58*bell(r/(.52+.24*pixelWidth))+.083*bell(r/2.4));
}
// The near-full moon has mottled dark maria and a softly lit limb.
vec3 moonDisk(vec2 q){
    float r=length(q);
    float sphere=sqrt(max(0.,1.-r*r));
    vec2 uv=q*(1.26-.26*sphere);
    float maria=noise(uv*2.65+21.)+.24*grain(uv*6.4)+.132*grain(uv*14.);
    float shade=1.-.29*S(.41,.82,maria)-.055*grain(uv*23.);
    shade*=.78+.22*sphere+.064*q.x-.051*q.y;
    return vec3(.96,1.02,1.08)*shade+vec3(.058,.097,.13);
}
vec3 ocean(vec2 screen){
    float x=screen.x-pivot.x,y=screen.y,h=y-353.;
    float t=studioTime;
    vec2 moon=screen-moonCenter();
    float d=length(moon);
    vec3 sky=mix(vec3(.024,.046,.142),vec3(.119,.234,.417),S(-86.,239.,y));
    sky=mix(sky,vec3(.449,.47,.63),S(202.,372.,y));
    sky+=vec3(.063,.12,.194)*bell(d/159.);
    sky+=vec3(.21,.254,.31)*bell(d/57.);
    sky+=vec3(.195,.23,.245)*bell(d/28.);
    sky+=vec3(.82,.89,1.)*stars(vec2(x,y))*S(310.,96.,y)*S(28.,112.,d);
    if(d<24.)sky=mix(sky,moonDisk(moon/20.6),S(22.8,18.9,d));
    // Wispy silver edges cross the moon, leaving its core visible.
    float high=cloudField(vec2(.009*x,.031*y+.003*x),.074*t);
    float veil=S(-.05,.52,high)*(.76-.52*bell(d/40.));
    vec3 mist=vec3(.224,.309,.496)+vec3(.304,.394,.451)*bell(d/103.);
    sky=mix(sky,mist,.58*veil);
    sky+=vec3(.056,.083,.126)*bell((high-.135)/.176)*S(47.,154.,y)*bell(d/207.);
    float low=cloudField(vec2(x*.014,.058*y)+9.42,.043*t);
    float bank=S(.006,.49,low)*S(169.,281.,y)*S(353.,331.,y);
    sky=mix(sky,vec3(.136,.165,.297)+.065*bell(d/169.),.59*bank);
    sky+=vec3(.102,.082,.088)*bell((h+13.)/27.);
    float farH=S(39.,232.,x)*(25.+13.*grain(vec2(.033*x,3.61))+3.2*grain(vec2(.078*x,1.1)));
    float nearH=S(104.,255.,x)*(34.+8.*grain(vec2(.026*x,7.2)));
    sky=mix(sky,vec3(.152,.185,.333),.78*S(-farH-6.,-farH+4.,h));
    sky=mix(sky,vec3(.062,.104,.206),.81*S(-nearH-4.,-nearH+4.,h));
    if(h< -4.)return sky;
    // A slow swell carries shorter crossing waves. Their slopes change
    // faster than the crests travel, breaking up the reflected moon.
    float depth=max(0.,h);
    float scale=7.2+.023*depth;
    vec2 water=vec2(x/(23.+.17*depth),1.5*depth/scale);
    float swell=grain(water+vec2(-.152*t,-.349*t));
    float crest=grain(water*vec2(1.74,1.83)+vec2(.45,-1.05)*t+.48*swell);
    float ripple=grain(water*vec2(3.74,3.91)+vec2(-.91,-2.74)*t+.68*crest);
    float wave=.51*swell+.32*crest+.17*ripple;
    vec3 sea=mix(vec3(.164,.235,.399),vec3(.021,.073,.168),S(-21.,141.,h));
    sea+=vec3(.114,.147,.201)*wave;
    sea+=vec3(.125,.094,.099)*bell(depth/18.);
    float across=moon.x/(16.+.19*depth);
    float wash=bell(across*.68+.24*swell);
    sea+=vec3(.115,.201,.288)*bell(moon.x/98.)*(.44+.42*wave+.43*wash);
    sea+=vec3(.206,.253,.364)*S(.36,.78,wave+.32*ripple)*bell(h/134.);
    if(abs(across)<5.){
        // Project the moon onto the distribution of local facet tilts.
        // Integrate unresolved ripples into a softer lobe near the horizon.
        float footprint=pixelWidth*10.8/(scale*scale);
        float detail=1.-S(.105,.38,footprint);
        float crossWave=grain(water*vec2(2.9,3.24)+vec2(1.48,2.06)*t+vec2(4.6,1.3)+.42*swell);
        float chop=grain(water*vec2(6.3,7.4)+vec2(-2.34,-4.45)*t+.61*crossWave);
        float capillary=sin(13.41*water.y-9.11*t+1.17*water.x+1.23*crossWave+.94*swell);
        float along=.27*swell+.39*crest+.53*ripple+.44*crossWave+.31*detail*chop+.17*capillary;
        float side=across+.46*crest-.39*crossWave+.21*ripple;
        float facing=softMax(.63-along,0.,.29);
        float spread=.255+.16*(1.-detail);
        float glint=G(side/1.08,facing/spread);
        float halo=G(.65*side,facing/.65);
        float light=.138*wash*bell(depth/23.)+.336*halo+glint*(.62+.33*detail);
        // Only a few of the small wavelets reflect the brightest part of the disc.
        light+=.38*detail*halo*S(.36,.80,chop+.38*capillary);
        sea+=vec3(.81,.936,1.)*light;
    }
    return mix(sky,sea,S(-3.9,4.6,h));
}
// Translate only the model's rays and attached details. The environment
// and vignette retain their original coordinates when reframing a shot.
#ifndef POSITION
#ifdef SIENNA_VIEWER
#define POSITION modelOffset
#else
#define POSITION vec2(0.)
#endif
#endif
// The solid model lies in the union of these conservative boxes.
// The loose strands and lashes still run on rays missing all the solids.
bool probeBox(vec3 p,vec3 inv,vec3 halfSize){
    vec3 c=-p*inv,r=abs(inv)*halfSize;
    vec3 lo=c-r,hi=c+r;
    return max(max(lo.x,lo.y),lo.z)<=min(min(hi.x,hi.y),hi.z);
}
bool candidates(vec3 origin){
    vec3 oh=localPoint(origin),ih=1./(headEye+vec3(1.e-15));
    if(probeBox(oh-vec3(0,233,0),ih,vec3(137,204,158)))return true;
    if(probeBox(oh-vec3(0,506,-95),ih,vec3(132.+200.*abs(bendEnds.x)+520.*abs(bendEnds.z)+90.*length(bendNeck),293.,164.)))return true;
    vec3 q=origin-vec3(pivot.x,0.,0.),ir=1./(eyeAxis+vec3(1.e-15));
    if(probeBox(q-vec3(0,352,-30),ir,vec3(112,167,112)))return true;
    if(probeBox(q-vec3(0,1100,0),ir,vec3(186,701,182)))return true;
    return probeBox(q-vec3(0,1100,0),ir,vec3(272,646,148));
}
vec3 picture(vec2 screen){
    vec2 p=screen-POSITION;
    vec3 origin=pivot+modelDir(vec3(p-pivot.xy,0.));
    vec2 hit=vec2(0.);
    if(candidates(origin))hit=hitTest(origin);
    vec3 c;
    if(hit.y>0.){
        vec3 pt=origin+eyeAxis*hit.x;
        c=subject(pt,detailed,hit.y);
    }else if(MODE==0&&BACKDROP==0)c=ocean(screen);
    else if(MODE==0&&BACKDROP==1)c=evening(screen);
    else c=vec3(.396,.366,.348)+.131*G((screen.x-159.)/221.,(screen.y-315.)/290.);
    if(MODE==0){
        float depth=hit.y==0.?-410.:hit.x;
        float strands=max(lashes(p,depth,-1.),lashes(p,depth,1.));
        c=mix(c,vec3(.019,.012,.018),.963*strands);
        c=haloHair(c,p,depth);
        c=looseHair(c,p,depth);
        c=templeHair(c,p,depth);
    }
    return c;
}
#ifndef FRAME
#define FRAME 600.
#endif
#ifndef CENTER_X
#define CENTER_X pivot.x
#endif
#ifndef CENTER_Y
#define CENTER_Y 300.
#endif
void renderSienna(out vec4 color,in vec2 F){
    camera();
    float pitch=FRAME/(renderSize.y*magnification);
    pixelWidth=pitch;
    vec3 c=vec3(0.);
    float closeUp=sat((magnification-1.)*1.7);
    // At high magnification keep the focus in front of the ears
    // through both profiles. Pan toward the nape as the face disappears.
    float profile=S(1.36,2.72,magnification);
    float front=S(-.65,.58-.69*profile,eyeAxis.z);
    float detail=S(1.67,3.,magnification);
    // As the frame narrows keep room ahead of the nose in profile.
    float depth=71.+16.*detail+14.*S(3.,4.,magnification)+11.*S(4.,5.,magnification);
    vec2 focus=project(vec3(pivot.x,253.+32.*detail,mix(-45.,depth,front))).xy;
    vec2 center=(F-.5*renderSize.xy)*vec2(pitch,-pitch)+mix(vec2(CENTER_X,CENTER_Y),focus,closeUp);
    float radius=.045+.21*S(105.,171.,length((center-vec2(126,244))*vec2(.98,.81)));
    int samples=livePass?1:AA;
    // Supersample the moving lip seal as well as exposed tooth edges.
    if(livePass&&AA>1&&MODE==0&&headEye.z>-.14){
        vec2 offset=center-POSITION-project(headPoint(vec3(0.,334.,114.))).xy;
        if(abs(offset.x)<53.&&abs(offset.y)<23.+14.*abs(headEye.y))samples=2;
    }
    for(int tap=0;tap<samples*samples;tap++){
        int i=tap>>1,j=tap&1;
        vec2 o=(vec2(i,j)+.5)/float(samples)-.5;
        vec2 aperture=vec2(hash(F+o),hash(F.yx+o+12.69))-.5;
        vec2 p=center+o*vec2(pitch,-pitch)+radius*aperture;
        c+=picture(p);
    }
    c/=float(samples*samples);
    if(MODE==0){
        float frame=.982+.055*G((center.x-139.)/147.,(center.y-238.)/207.);
        c=(c-.42)*1.048+.422;
        c*=frame*vec3(.998,1.,1.003);
        c+=.016*(hash(F+1.03)-.5);
    }
    color=vec4(c,1.);
}

void mainImage(out vec4 color,in vec2 F){
    renderSize=resolutionForPortrait();
    if(any(greaterThanEqual(F,renderSize))){color=vec4(0.);return;}
    vec4 face=rig(1),scene=rig(4);
    viewPose=rig(0).xyz;
    smileControl=face.x;
    mouthControl=face.y;
    browControl=face.z;
    eyeSizeControl=face.w;
    backdropMode=int(scene.y);
    fastPass=scene.x<.5||iMouse.z>0.||iResolution.y>850.?1:0;
    motionTime=rig(5).x;
    modelOffset=rig(3).xy;
    gazeControl=rig(14).xyz;
    hairSwing=rig(15);
    hoopSwing=rig(16);
    necklaceSwing=rig(17);
    // Keep the face clear of the panel in a landscape player.
    float bias=rig(5).w>.5?0.:.095*renderSize.x;
    renderSienna(color,F-vec2(bias,0.));
}
