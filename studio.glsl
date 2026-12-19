// Parallel rays keep the proportions consistent during an orbit.
// Cross sections are distance estimates. Understep on steep relief.
vec2 hitTest(vec3 origin){
    // The near plane must clear the closer shoulder at full elevation.
    float z=385.+349.*S(316.,484.,origin.y)*S(.03,.42,eyeAxis.y),last=z;
    for(int i=0;i<340;i++){
        vec2 s=scene(origin+eyeAxis*z,15.);
        if(s.x<.017){
            if(s.x<-.025){
                for(int j=0;j<7;j++){
                    float mid=.5*(z+last);
                    vec2 k=scene(origin+eyeAxis*mid,15.);
                    if(k.x>0.)last=mid;
                    else {z=mid;s=k;}
                }
            }
            return vec2(z,s.y);
        }
        last=z;
        // The sloped jaw and rounded chin now share a continuous field.
        // A small minimum advance avoids stalling along their silhouette.
        z-=clamp(s.x*.556,.092,78.);
        if(z< -386.)break;
    }
    return vec2(0.);
}
float field(vec3 p){return scene(p,35.).x;}
vec3 normalAtScale(vec3 p,float radius){
    vec2 e=vec2(radius,0);
    return normalize(vec3(field(p+e.xyy)-field(p-e.xyy),
            field(p+e.yxy)-field(p-e.yxy),field(p+e.yyx)-field(p-e.yyx)));
}
vec3 normalAt(vec3 p){return normalAtScale(p,.16);}
float contact(vec3 p,vec3 n){
    float amount=0.,d=1.1;
    for(int i=0;i<5;i++){
        amount+=sat(.85-field(p+n*d)/d);
        d*=2.32;
    }
    return exp(-.32*amount);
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
    float ao=contact(p,modelDir(n));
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
    float ao=mix(contact(p,modelDir(N)),1.,.33)*occlusion;
    float shadow=1.;
    if(bodyWeight>0.&&p.y<515.){
        float vis=visibility(p+modelDir(1.2*N),modelDir(key));
        shadow=mix(1.,vis,bodyWeight*S(515.,467.,p.y));
    }
    // Approximate shallow diffusion by sampling the field on a wider
    // scale. Red light travels farther through skin than blue light.
    vec3 wide=viewDir(normalAtScale(p,4.65));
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
