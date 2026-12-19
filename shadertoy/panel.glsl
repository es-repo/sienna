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
    vec2 size=compact?vec2(55.,25.):vec2(178.,380.);
    if(!inside(p,vec2(-1.),size+2.))return vec4(0.);
    float edge=rect(size*.5,size,compact?7.:11.);
    paint=mix(ink,vec3(.21,.27,.40),cover(-edge-1.));
    if(compact){
        label("UI +",vec2(12.,8.),1.44,gold);
    }else if(p.y<58.){
        label("SIENNA",vec2(14.,11.),1.86,paper);
        tile(vec2(157.,16.),vec2(12.,2.),1.,muted);
        button(36.,43.,50.,"AUTO",4,reg(2).x>.5);
        bool pause=reg(4).x>.5;
        button(89.,43.,48.,pause?"PLAY":"PAUSE",pause?4:5,pause);
        button(142.,43.,50.,"RESET",5,false);
    }else if(p.y<217.){
        vec4 f=reg(1);
        float z=reg(0).z;
        slider(0,"SMILE",.5*f.x,100.*f.x);
        slider(1,"MOUTH",f.y,100.*f.y);
        slider(2,"BROWS",f.z*.5+.5,100.*f.z);
        slider(3,"EYES",f.w,100.*f.w);
        slider(4,"ZOOM",(z-.8)/4.2,100.*z);
        if(p.y>88.&&p.y<108.){
            bool link=reg(2).y>.5;
            tile(vec2(85.,99.),vec2(40.,14.),4.,link?gold:vec3(.175,.217,.302));
            label("LINK",vec2(71.,95.5),1.2,link?ink:paper);
        }
    }else if(p.y<261.){
        bool manual=reg(2).w>.5;
        label("GAZE",vec2(12.,234.),1.22,muted);
        vec2 c=vec2(79.,238.);
        tile(c,vec2(69.,32.),5.,vec3(.158,.199,.275));
        tile(c,vec2(65.,1.),.5,vec3(.319,.364,.457));
        tile(c,vec2(1.,28.),.5,vec3(.319,.364,.457));
        vec2 d=manual?reg(3).zw:reg(14).xy/vec2(.51,.28);
        dotAt(c+d*vec2(31.,13.),3.5,gold);
        button(143.,238.,48.,"LENS",4,!manual);
    }else if(p.y<290.){
        bool move=reg(4).w>.5;
        button(36.,275.,50.,"ORBIT",5,!move);
        button(89.,275.,48.,"MOVE",4,move);
        button(142.,275.,50.,"CENTER",6,false);
    }else{
        int row=clamp(int((p.y-290.)/28.),0,2);
        float y=304.+28.*float(row);
        int view=int(reg(0).w),bg=int(reg(4).y),mat=int(reg(4).z);
        uvec3 word=view==1?"FRONT":view==2?"THREE QTR":view==3?"REFERENCE":view==4?"LEFT":
            view==5?"RIGHT":view==6?"BACK":view==7?"LOW":"CUSTOM";
        if(row==1)word=bg==0?"MOONLIGHT":bg==1?"CITY":"STUDIO";
        if(row==2)word=mat==0?"PORTRAIT":mat==1?"CLAY":"SCULPT";
        tile(vec2(89.,y),vec2(156.,23.),4.,vec3(.15,.185,.27));
        label(row==0?"VIEW":row==1?"SCENE":"MODE",vec2(16.,y-3.7),1.22,muted);
        label(word,vec2(72.,y-3.7),1.22,paper);
        label(">",vec2(154.,y-3.7),1.22,gold);
    }
    return vec4(paint,.965*cover(edge));
}
void mainImage(out vec4 color,in vec2 F){
    if(F.y<1.&&F.x<19.)color=updateRig(int(F.x));
    else color=panel(panelCoord(F));
}
