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
