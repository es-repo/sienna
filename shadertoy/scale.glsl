// Keep animation responsive on high-DPI displays. Pausing uses a
// larger render target. The controls always use the native resolution.
vec2 resolutionForPortrait(){
    bool still=texelFetch(iChannel0,ivec2(4,0),0).x>.5&&iMouse.z<=0.;
    float target=still?1080.:490.;
    return floor(iResolution.xy*min(1.,target/iResolution.y));
}
