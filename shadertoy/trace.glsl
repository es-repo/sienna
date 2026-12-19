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
