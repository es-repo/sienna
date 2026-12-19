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
