// The panel and controls use Buffer A in iChannel0.
// Drag portrait to orbit. Click SIENNA to hide the controls.
// Use the native Shadertoy volume and capture controls for sound and stills.
vec4 rig(int n){return texelFetch(iChannel0,ivec2(n,0),0);}
vec3 viewPose,gazeControl;
vec4 hairSwing,hoopSwing,necklaceSwing;
vec2 modelOffset;
int materialMode,fastPass,backdropMode;
float eyeSizeControl,smileControl,motionTime,browControl,mouthControl;
#define SIENNA_VIEWER
#define MODE materialMode
#define AA 2
vec2 renderSize;
// PORTRAIT
void mainImage(out vec4 color,in vec2 F){
    renderSize=resolutionForPortrait();
    if(any(greaterThanEqual(F,renderSize))){color=vec4(0.);return;}
    vec4 face=rig(1),scene=rig(4);
    viewPose=rig(0).xyz;
    smileControl=face.x;
    mouthControl=face.y;
    browControl=face.z;
    eyeSizeControl=face.w;
    materialMode=int(scene.z);
    backdropMode=int(scene.y);
    fastPass=scene.x<.5||iMouse.z>0.||iResolution.y>850.?1:0;
    motionTime=rig(5).x;
    modelOffset=rig(3).xy;
    gazeControl=rig(14).xyz;
    hairSwing=rig(15);
    hoopSwing=rig(16);
    necklaceSwing=rig(17);
    // Keep the face clear of the panel in a landscape player.
    float bias=rig(5).w>.5?0.:.095*renderSize.x;
    renderSienna(color,F-vec2(bias,0.));
}
