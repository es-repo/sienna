// Render motion at the player's full pixel dimensions.
// The panel's Pause retains its existing 1080p still limit.
vec2 resolutionForPortrait(){
    bool still=texelFetch(iChannel0,ivec2(4,0),0).x>.5&&iMouse.z<=0.;
    if(!still||iResolution.y<=1080.)return iResolution.xy;
    return floor(iResolution.xy*(1080./iResolution.y));
}
