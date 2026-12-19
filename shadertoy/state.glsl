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
        else if(clockState.w>.5||!inside(a,vec2(0.),vec2(178.,380.)))drag=scene.w>.5?2:1;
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
        }else if(a.y<346.){
            scene.y=mod(scene.y+(a.x<57.?2.:1.),3.);
            scene.z=0.;
        }else scene.z=scene.z==0.?1.:scene.z==1.?3.:0.;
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
