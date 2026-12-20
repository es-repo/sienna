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
float hair(vec3 p){
    float y=p.y;
    float roots=hairEdge(p);
    float cap=softMax(scalp(p)+capInset(p,roots),roots,12.);
    if(y<92.)return cap;
    vec3 layer=nape(y);
    vec2 v=vec2(p.x,(p.z-layer.z)*layer.x/layer.y);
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
        float t=hairBound>limit?hairBound:hair(hairPoint(h));
        if(t<hit.x)hit=vec2(t,4.);
    }
    return hit;
}
