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
vec3 picture(vec2 screen){
    vec2 p=screen-POSITION;
    vec3 origin=pivot+modelDir(vec3(p-pivot.xy,0.));
    vec2 hit=hitTest(origin);
    vec3 c;
    if(hit.y>0.){
        vec3 pt=origin+eyeAxis*hit.x;
        c=subject(pt,viewDir(normalAt(pt)),hit.y);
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
void mainImage(out vec4 color,in vec2 F){
    camera();
    float pitch=FRAME/(iResolution.y*magnification);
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
    vec2 center=(F-.5*iResolution.xy)*vec2(pitch,-pitch)+mix(vec2(CENTER_X,CENTER_Y),focus,closeUp);
    float radius=.045+.21*S(105.,171.,length((center-vec2(126,244))*vec2(.98,.81)));
    int samples=livePass?1:AA;
    // Supersample the moving lip seal as well as exposed tooth edges.
    if(livePass&&AA>1&&MODE==0&&headEye.z>-.14){
        vec2 offset=center-POSITION-project(headPoint(vec3(0.,334.,114.))).xy;
        if(abs(offset.x)<53.&&abs(offset.y)<23.+14.*abs(headEye.y))samples=2;
    }
    for(int i=0;i<samples;i++)for(int j=0;j<samples;j++){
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
