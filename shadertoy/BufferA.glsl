float sat(float x){return clamp(x,0.,1.);}
float sq(float a){return a*a;}
float ramp(float a,float b,float x){return sat((x-a)/(b-a));}
float S(float a,float b,float x){float q=ramp(a,b,x);return q*q*(3.-2.*q);}
float hash(vec2 p){
    vec3 p3=fract(p.xyx*vec3(.1031,.11369,.13787));
    p3+=dot(p3,p3.yzx+19.19);
    return fract((p3.x+p3.y)*p3.z);
}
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
// Buffer A reads itself via iChannel0. The first 19 texels store the rig.
// All other pixels are a transparent layer for the controls.
vec4 reg(int n){return texelFetch(iChannel0,ivec2(n,0),0);}
float scaleUI(){return min(iResolution.y/400.,iResolution.x/362.);}
vec2 panelCoord(vec2 p){return vec2(p.x,iResolution.y-p.y)/scaleUI()-vec2(10.,10.);}
float linkedJaw(float smile){
    float part=S(.18,1.,smile);
    return .55*part*(1.+.34*(1.-part))+.45*S(1.,2.,smile);
}
float bar(int i){return 82.+31.*float(i);}
vec2 preset(int k){
    if(k==2)return vec2(.493,0.);
    if(k==3)return vec2(-.289,.032);
    if(k==4)return vec2(1.570796,0.);
    if(k==5)return vec2(-1.570796,0.);
    if(k==6)return vec2(3.141592,0.);
    if(k==7)return vec2(0.,.38);
    return vec2(0.);
}
bool inside(vec2 p,vec2 corner,vec2 size){
    return all(greaterThanEqual(p,corner))&&all(lessThan(p,corner+size));
}
vec4 stepSpring(int i,vec2 motion,float dt,bool reset,out vec2 travel){
    vec4 old=reset?vec4(0.):reg(8+i);
    vec4 param=i==0?vec4(14.2,.56,.36,.16):i==1?vec4(8.8,.46,.59,.23):
        i==2?vec4(18.3,.242,2.8,1.64):i==3?vec4(23.8,.288,2.36,1.32):
        i==4?vec4(10.9,.62,14.,6.2):vec4(15.7,.34,.8,.41);
    vec2 lim=i==0?vec2(.089,.029):i==1?vec2(.177,.057):i==2?vec2(.43,.245):
        i==3?vec2(.37,.218):i==4?vec2(4.2,1.28):vec2(.218,.109);
    float w=param.x,a=w*param.y,b=sqrt(w*w-a*a),decay=exp(-a*dt);
    float c=decay*cos(b*dt),s=decay*sin(b*dt)/b;
    vec2 x=c*old.xy+s*(old.zw+a*old.xy)+motion*param.zw;
    vec2 v=c*old.zw-s*(a*old.zw+w*w*old.xy);
    vec2 norm=max(vec2(1.),sqrt(x*x+v*v/(w*w))/(1.8*lim));
    travel=lim*tanh(x/(norm*lim));
    return vec4(x/norm,v/norm);
}
vec4 updateRig(int slot){
    vec4 cam=reg(0),face=reg(1),flags=reg(2),aim=reg(3),scene=reg(4);
    vec4 clockState=reg(5),mouse=reg(6),initial=reg(7);
    bool first=iFrame==0||clockState.z!=42.;
    bool down=iMouse.z>0.;
    // A quick tap can start and finish between GPU frames. Shadertoy
    // retains the click origin even after the button is released.
    vec2 lastPress=reg(18).xy;
    bool changed=any(greaterThan(abs(abs(iMouse.zw)-lastPress),vec2(.25)));
    bool press=!first&&abs(iMouse.z)>.0&&(changed||(down&&mouse.w<.5)||iMouse.w>0.);
    if(slot==18)return vec4(abs(iMouse.zw),0.,0.);
    vec2 p=panelCoord(iMouse.xy),origin=panelCoord(abs(iMouse.zw));
    float dt=clamp(iTimeDelta,0.,.15);
    int drag=down?int(mouse.z):0;
    vec2 delta=press?iMouse.xy-abs(iMouse.zw):iMouse.xy-mouse.xy;
    vec2 motion=vec2(0.);
    bool reset=first;
    if(press){
        drag=-1;
        vec2 a=origin;
        if(clockState.w>.5&&inside(a,vec2(0.),vec2(55.,25.)))clockState.w=0.;
        else if(clockState.w>.5||!inside(a,vec2(0.),vec2(178.,352.)))drag=scene.w>.5?2:1;
        else if(a.y<30.)clockState.w=1.;
        else if(a.y<58.){
            if(a.x<64.){
                flags.x=1.-flags.x;
                if(flags.x>.5){
                    initial=vec4(face.x,face.z,face.y,fract(iTime*.131)*81.);
                    clockState.y=clockState.x;
                    flags.yz=vec2(0.);
                }
            }else if(a.x<116.)scene.x=1.-scene.x;
            else reset=true;
        }else if(a.y<217.){
            int row=clamp(int((a.y-58.)/31.),0,4);
            if(row==1&&a.y<105.&&a.x>=58.&&a.x<118.){
                flags.x=0.;
                flags.y=1.-flags.y;
                flags.z=1.-flags.y;
            }else drag=row+3;
        }else if(a.y<261.){
            if(a.x>116.)flags.w=0.;
            else drag=8;
        }else if(a.y<290.){
            if(a.x<64.)scene.w=0.;
            else if(a.x<116.)scene.w=1.;
            else aim.xy=vec2(0.);
        }else if(a.y<318.){
            cam.w=cam.w<.5?1.:mod(cam.w-1.+(a.x<57.?6.:1.),7.)+1.;
            cam.xy=preset(int(cam.w));
        }else{
            scene.y=mod(scene.y+(a.x<57.?2.:1.),3.);
        }
    }
    if(reset){
        cam=vec4(0.,0.,1.,1.);
        face=vec4(1.,.55,0.,first?0.:face.w);
        flags=vec4(1.,0.,0.,0.);
        aim=vec4(0.);
        scene=first?vec4(0.):vec4(scene.xyz,0.);
        clockState=vec4(0.,0.,42.,0.);
        initial=vec4(1.,0.,.55,0.);
        drag=0;
    }else if(scene.x<.5)clockState.x+=dt;
    if(drag==1){
        vec2 old=cam.xy;
        cam.xy-=delta*vec2(5.025,-3.317)/iResolution.y;
        cam.y=clamp(cam.y,-.5,.5);
        motion=cam.xy-old;
        cam.x=atan(sin(cam.x),cos(cam.x));
        cam.w=0.;
    }
    if(drag==2)aim.xy+=delta*vec2(1.,-1.)*600./(iResolution.y*cam.z);
    if(drag>=3&&drag<=7){
        float u=clamp((p.x-14.)/150.,0.,1.);
        if(u<.012)u=0.;
        if(u>.988)u=1.;
        if(drag<6)flags.x=0.;
        if(drag==3){
            face.x=abs(u-.5)<.012?1.:2.*u;
            if(flags.z<.5)flags.y=1.;
        }
        if(drag==4){face.y=u;flags.yz=vec2(0.,1.);}
        if(drag==5)face.z=abs(u-.5)<.012?0.:2.*u-1.;
        if(drag==6)face.w=u;
        if(drag==7)cam.z=abs(u-.04762)<.009?1.:.8+4.2*u;
    }
    if(drag==8){
        vec2 g=(p-vec2(79.,238.))/vec2(32.,14.);
        aim.zw=g/max(1.,length(g));
        flags.w=1.;
    }
    aim.xy=clamp(aim.xy,vec2(-82.-80./cam.z,300./cam.z-459.),vec2(82.+80./cam.z,150.+86./cam.z));
    float age=clockState.x-clockState.y;
    if(flags.x>.5)face.xzy=autoExpression(age,initial.w,initial.xyz);
    if(flags.y>.5)face.y=linkedJaw(face.x);
    if(slot==0)return cam;
    if(slot==1)return face;
    if(slot==2)return flags;
    if(slot==3)return aim;
    if(slot==4)return scene;
    if(slot==5)return clockState;
    if(slot==6)return vec4(iMouse.xy,float(drag),down?1.:0.);
    if(slot==7)return initial;
    if(slot==14)return vec4(flags.w>.5?aim.zw:flags.x>.5?autoGaze(age,initial.w):vec2(0.),flags.w,0.);
    vec2 swing;
    if(slot<14)return stepSpring(slot-8,motion,dt,reset,swing);
    vec2 swing2;
    int pair=2*(slot-15);
    stepSpring(pair,motion,dt,reset,swing);
    stepSpring(pair+1,motion,dt,reset,swing2);
    return vec4(swing,swing2);
}
const int FONT[41]=int[](0,589284910,521715247,1007715390,521717295,1041284159,34651199,1025410110,588840497,474091662,211034396,580033841,1041269793,588830577,589092465,488162862,35112495,748340782,580042287,520632382,138547359,488162865,145278513,358270513,581046609,138553905,1041305887,488162862,474091716,1042424366,488124943,301246856,488127551,488160302,69345823,488159790,487540270,866193779,31744,145536,71573634);
// Compact 5 by 6 lettering. The build script packs the captions into integers.
const vec3 ink=vec3(.072,.094,.155),paper=vec3(.944,.952,.998),muted=vec3(.676,.744,.867);
const vec3 gold=vec3(1.,.759,.488);
vec3 paint;
float aa;
vec2 uv;
float rect(vec2 center,vec2 size,float r){
    vec2 q=abs(uv-center)-.5*size+r;
    return length(max(q,0.))+min(max(q.x,q.y),0.)-r;
}
float cover(float d){return 1.-smoothstep(-aa,aa,d);}
void tile(vec2 center,vec2 size,float r,vec3 col){
    paint=mix(paint,col,cover(rect(center,size,r)));
}
void dotAt(vec2 center,float r,vec3 col){
    paint=mix(paint,col,cover(length(uv-center)-r));
}
void letter(int g,vec2 at,float size,vec3 col){
    vec2 v=(uv-at)/size;
    if(g<=0||!inside(v,vec2(0.),vec2(5.,6.)))return;
    ivec2 cell=ivec2(v);
    int bits=FONT[g];
    if(((bits>>(cell.x+cell.y*5))&1)!=0)paint=col;
}
void label(uvec3 w,vec2 at,float size,vec3 col){
    int i=int(floor((uv.x-at.x)/(6.*size)));
    if(i<0||i>=15)return;
    int g=int((w[i/5]>>uint((i%5)*6))&63u);
    letter(g,at+vec2(float(i)*6.*size,0.),size,col);
}
void number(int n,float y){
    float k=1.38;
    vec2 p=vec2(157.,y-4.);
    letter(37,p,k,paper);
    int a=abs(n);
    for(int j=0;j<3;j++){
        p.x-=8.3;
        letter(27+a%10,p,k,paper);
        a/=10;
        if(a==0)break;
    }
    if(n<0)letter(38,p-vec2(8.,0.),k,paper);
}
void button(float x,float y,float width,uvec3 words,int chars,bool on){
    vec2 p=vec2(x,y);
    tile(p,vec2(width,20.),4.,on?gold:vec3(.175,.217,.302));
    label(words,p-vec2(3.*float(chars)-.5,3.)*1.23,1.23,on?ink:paper);
}
void slider(int row,uvec3 name,float u,float percent){
    float y=bar(row);
    if(abs(uv.y-y+7.)>15.)return;
    label(name,vec2(13.,y-18.),1.32,muted);
    number(int(round(percent)),y-14.);
    tile(vec2(89.,y),vec2(150.,2.4),1.2,vec3(.31,.37,.48));
    float x=14.+150.*u;
    tile(vec2((14.+x)*.5,y),vec2(max(2.,x-14.),2.4),1.2,gold);
    if(row==0||row==2)tile(vec2(89.,y),vec2(1.2,5.),.5,paper);
    dotAt(vec2(x,y),5.,ink);
    dotAt(vec2(x,y),3.85,gold);
}
vec4 panel(vec2 p){
    uv=p;
    aa=.57/scaleUI();
    bool compact=reg(5).w>.5;
    vec2 size=compact?vec2(55.,25.):vec2(178.,352.);
    if(!inside(p,vec2(-1.),size+2.))return vec4(0.);
    float edge=rect(size*.5,size,compact?7.:11.);
    paint=mix(ink,vec3(.21,.27,.40),cover(-edge-1.));
    if(compact){
        label(uvec3(10224213u,0u,0u),vec2(12.,8.),1.44,gold);
    }else if(p.y<58.){
        label(uvec3(238572115u,1u,0u),vec2(14.,11.),1.86,paper);
        tile(vec2(157.,16.),vec2(12.,2.),1.,muted);
        button(36.,43.,50.,uvec3(4015425u,0u,0u),4,reg(2).x>.5);
        bool pause=reg(4).x>.5;
        button(89.,43.,48.,pause?uvec3(6558480u,0u,0u):uvec3(88952912u,0u,0u),pause?4:5,pause);
        button(142.,43.,50.,uvec3(336933202u,0u,0u),5,false);
    }else if(p.y<217.){
        vec4 f=reg(1);
        float z=reg(0).z;
        slider(0,uvec3(87069523u,0u,0u),.5*f.x,100.*f.x);
        slider(1,uvec3(139547597u,0u,0u),f.y,100.*f.y);
        slider(2,uvec3(324859010u,0u,0u),f.z*.5+.5,100.*f.z);
        slider(3,uvec3(5002821u,0u,0u),f.w,100.*f.w);
        slider(4,uvec3(3470298u,0u,0u),(z-.8)/4.2,100.*z);
        if(p.y>88.&&p.y<108.){
            bool link=reg(2).y>.5;
            tile(vec2(85.,99.),vec2(40.,14.),4.,link?gold:vec3(.175,.217,.302));
            label(uvec3(2941516u,0u,0u),vec2(71.,95.5),1.2,link?ink:paper);
        }
    }else if(p.y<261.){
        bool manual=reg(2).w>.5;
        label(uvec3(1417287u,0u,0u),vec2(12.,234.),1.22,muted);
        vec2 c=vec2(79.,238.);
        tile(c,vec2(69.,32.),5.,vec3(.158,.199,.275));
        tile(c,vec2(65.,1.),.5,vec3(.319,.364,.457));
        tile(c,vec2(1.,28.),.5,vec3(.319,.364,.457));
        vec2 d=manual?reg(3).zw:reg(14).xy/vec2(.51,.28);
        dotAt(c+d*vec2(31.,13.),3.5,gold);
        button(143.,238.,48.,uvec3(5038412u,0u,0u),4,!manual);
    }else if(p.y<290.){
        bool move=reg(4).w>.5;
        button(36.,275.,50.,uvec3(337912975u,0u,0u),5,!move);
        button(89.,275.,48.,uvec3(1401805u,0u,0u),4,move);
        button(142.,275.,50.,uvec3(89186627u,18u,0u),6,false);
    }else{
        int row=p.y<318.?0:1;
        float y=304.+28.*float(row);
        int view=int(reg(0).w),bg=int(reg(4).y);
        uvec3 word=view==1?uvec3(339276934u,0u,0u):view==2?uvec3(85271060u,4801600u,0u):view==3?uvec3(303325522u,1323909u,0u):view==4?uvec3(5267788u,0u,0u):
            view==5?uvec3(337670738u,0u,0u):view==6?uvec3(2895938u,0u,0u):view==7?uvec3(95180u,0u,0u):uvec3(256980291u,13u,0u);
        if(row==1)word=bg==0?uvec3(205059021u,5276105u,0u):bg==1?uvec3(6636099u,0u,0u):uvec3(152130835u,15u,0u);
        tile(vec2(89.,y),vec2(156.,23.),4.,vec3(.15,.185,.27));
        label(row==0?uvec3(6050390u,0u,0u):uvec3(87576787u,0u,0u),vec2(16.,y-3.7),1.22,muted);
        label(word,vec2(72.,y-3.7),1.22,paper);
        label(uvec3(40u,0u,0u),vec2(154.,y-3.7),1.22,gold);
    }
    return vec4(paint,.965*cover(edge));
}
void mainImage(out vec4 color,in vec2 F){
    if(F.y<1.&&F.x<19.)color=updateRig(int(F.x));
    else color=panel(panelCoord(F));
}
