float noise(vec2 p){
    vec2 f=fract(p),k=floor(p);
    f=f*f*(3.-2.*f);
    vec4 x=vec4(k.x,k.x+1.,k.x,k.x+1.);
    vec4 y=vec4(k.y,k.y,k.y+1.,k.y+1.);
    vec4 u=fract(x*.1031),v=fract(y*.11369),w=fract(x*.13787);
    vec3 a0=vec3(u.x,v.x,w.x),a1=vec3(u.y,v.y,w.y),a2=vec3(u.z,v.z,w.z),a3=vec3(u.w,v.w,w.w);
    vec4 m=vec4(dot(a0,a0.yzx+19.19),dot(a1,a1.yzx+19.19),dot(a2,a2.yzx+19.19),dot(a3,a3.yzx+19.19));
    u+=m;v+=m;w+=m;
    vec4 a=fract((u+v)*w);
    return mix(mix(a.x,a.y,f.x),mix(a.z,a.w,f.x),f.y);
}
