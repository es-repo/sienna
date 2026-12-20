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
