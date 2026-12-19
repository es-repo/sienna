float hair(vec3 p,float closest){
    float y=p.y;
    // In front of the lower face and chest both cap and drape
    // clear the current hit, including the smooth union below.
    if(closest<17.&&p.z>95.&&y>219.)return closest;
    if(y>392.&&p.z>41.&&closest<36.)return closest;
    float cap=scalp(p);
    if(cap-2.<closest+28.){
        float roots=hairEdge(p);
        cap=softMax(cap+capInset(p,roots),roots,12.);
    }
    if(y<110.)return cap;
    if(p.z>87.&&y<306.&&min(closest,cap)<16.)return cap;
    vec3 layer=nape(y);
    vec2 v=vec2(p.x,(p.z-layer.z)*layer.x/layer.y);
    if(.665*(length(v)-layer.x-6.43)>min(cap,closest)+28.)return cap;
