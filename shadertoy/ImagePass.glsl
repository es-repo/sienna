// Render motion at the player's full pixel dimensions.
// The panel's Pause retains its existing 1080p still limit.
vec2 resolutionForPortrait(){
    bool still=texelFetch(iChannel0,ivec2(4,0),0).x>.5&&iMouse.z<=0.;
    if(!still||iResolution.y<=1080.)return iResolution.xy;
    return floor(iResolution.xy*(1080./iResolution.y));
}
// SIENNA | drag to orbit or move, click SIENNA to hide the panel.
// Buffer A = feedback controls and damped motion. Buffer B = portrait.
// Full viewer and offline copy: https://es-repo.github.io/sienna/
void mainImage(out vec4 color,in vec2 F){
    vec4 ui=F.y<1.?vec4(0.):texelFetch(iChannel0,ivec2(F),0);
    vec2 res=resolutionForPortrait();
    if(all(equal(res,iResolution.xy))){
        color=mix(texelFetch(iChannel1,ivec2(F),0),vec4(ui.rgb,1.),ui.a);
        return;
    }
    // Bilinear reconstruction regardless of the player's sampler setting.
    vec2 p=clamp(F*res/iResolution.xy-.5,vec2(0.),res-1.);
    ivec2 a=ivec2(p),b=min(a+1,ivec2(res)-1);
    vec2 w=fract(p);
    vec4 lo=mix(texelFetch(iChannel1,a,0),texelFetch(iChannel1,ivec2(b.x,a.y),0),w.x);
    vec4 hi=mix(texelFetch(iChannel1,ivec2(a.x,b.y),0),texelFetch(iChannel1,b,0),w.x);
    color=mix(mix(lo,hi,w.y),vec4(ui.rgb,1.),ui.a);
}
