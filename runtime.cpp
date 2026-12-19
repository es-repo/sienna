// Clang vector bindings for offline reference rendering and the WebAssembly fallback.
// All geometry, materials, light and pixel sampling live in the GLSL source.
#ifndef __wasm__
#include <stdio.h>
#include <stdlib.h>
#include <pthread.h>
#endif
using vec2=float __attribute__((ext_vector_type(2)));
using vec3=float __attribute__((ext_vector_type(3)));
using vec4=float __attribute__((ext_vector_type(4)));
using uint=unsigned;
float dot(vec2 a, vec2 b){return a.x*b.x+a.y*b.y;}
float dot(vec3 a, vec3 b){return a.x*b.x+a.y*b.y+a.z*b.z;}
float sqrt(float v){return __builtin_sqrtf(v);}
#ifdef __wasm__
float abs(float v){return __builtin_fabsf(v);}
#endif
float floor(float v){return __builtin_floorf(v);}
#ifdef __wasm__
// Keep the hot functions inside Wasm. Each ray would otherwise cross
// the JavaScript boundary hundreds of times just to evaluate the fields.
float exp(float x){
    // Gaussian tails below this cutoff are invisible even before quantisation.
    if(x < -22.f)return 0.f;
    float n=floor(x*1.4426950409f+.5f);
    float r=x-n*.69314718056f;
    float scale=__builtin_bit_cast(float,(int(n)+127)<<23);
    return scale*(1.f+r*(1.f+r*(.5f+r*(.166666667f+r*(.041666667f+
                 r*(.008333333f+r*.001388889f))))));
}
float sin(float x){
    float n=floor(x*.15915494309f+.5f);
    float a=(x-n*6.28125f)-n*.00193530718f;
    float t=__builtin_fabsf(a);
    t=__builtin_fminf(t,3.141592654f-t);
    float q=t*t;
    float y=t*(1.f+q*(-.1666666667f+q*(.0083333333f+q*(-.0001984127f+
              q*(.000002755732f-q*.0000000250521f)))));
    return a<0.f?-y:y;
}
float cos(float v){return sin(v+1.5707963268f);}
#else
float sin(float v){return __builtin_sinf(v);}
float cos(float v){return __builtin_cosf(v);}
float exp(float v){return __builtin_expf(v);}
#endif
float pow(float v,float k){return __builtin_powf(v,k);}
float atan(float v,float w){return __builtin_atan2f(v,w);}
float min(float a,float b){return __builtin_fminf(a,b);}
float max(float a,float b){return __builtin_fmaxf(a,b);}
float fract(float x){return x-floor(x);}
float mod(float x, float y){return x-y*floor(x/y);}
float sign(float x){return (x>0)-(x<0);}
float step(float edge,float x){return x>=edge;}
float clamp(float x,float l,float h){return min(h,max(l,x));}
template<typename T> T mix(T a,T b,float t){return a+(b-a)*t;}
template<typename T> float length(T a){return sqrt(dot(a,a));}
template<typename T> T normalize(T a){return a/length(a);}
template<typename T> T reflect(T a,T n){return a-2.f*dot(a,n)*n;}
#define VECFN(fn) vec2 fn(vec2 a){return {fn(a.x),fn(a.y)};} vec3 fn(vec3 a){return {fn(a.x),fn(a.y),fn(a.z)};}
VECFN(abs)
VECFN(floor)
VECFN(fract)
VECFN(sqrt)
VECFN(sin)
vec3 max(vec3 a,vec3 b){return {max(a.x,b.x),max(a.y,b.y),max(a.z,b.z)};}
vec3 min(vec3 a,vec3 b){return {min(a.x,b.x),min(a.y,b.y),min(a.z,b.z)};}
vec3 clamp(vec3 v,float a,float b){return {clamp(v.x,a,b),clamp(v.y,a,b),clamp(v.z,a,b)};}
vec3 pow(vec3 v,vec3 k){return {pow(v.x,k.x),pow(v.y,k.y),pow(v.z,k.z)};}
vec3 mix(vec3 a,vec3 b,vec3 k){return a+(b-a)*k;}
float smoothstep(float a,float b,float x){float t=clamp((x-a)/(b-a),0.f,1.f);return t*t*(3.f-2.f*t);}
vec2 make2(float a){return {a,a};}
vec2 make2(float a,float b){return {a,b};}
vec3 make3(float a){return {a,a,a};}
vec3 make3(float a,float b,float c){return {a,b,c};}
vec3 make3(vec2 a,float b){return {a.x,a.y,b};}
vec3 make3(float a,vec2 b){return {a,b.x,b.y};}
vec4 make4(float a){return {a,a,a,a};}
vec4 make4(float a,float b,float c,float d){return {a,b,c,d};}
vec4 make4(vec3 a,float b){return {a.x,a.y,a.z,b};}
vec4 make4(vec2 a,vec2 b){return {a.x,a.y,b.x,b.y};}
vec4 make4(vec2 a,float b,float c){return {a.x,a.y,b,c};}
#define vec2(...) make2(__VA_ARGS__)
#define vec3(...) make3(__VA_ARGS__)
#define vec4(...) make4(__VA_ARGS__)
vec3 iResolution;
int materialMode,fastPass,backdropMode;
float eyeSizeControl=0.f;
vec3 viewPose,gazeControl;
vec2 modelOffset;
float smileControl=1.f,motionTime,browControl,mouthControl=-1.f;
vec4 hairSwing,hoopSwing,necklaceSwing;
#define SIENNA_NATIVE
#include "portrait.inc"
#ifdef __wasm__
#include "sound.inc"
#endif
extern "C" {
#ifdef __wasm__
// Sample the same performance as the Image pass once per viewer frame.
float faceValues[5];
void sampleExpression(float seconds,float seed,float smile,float brows,float mouth){
    vec3 pose=autoExpression(seconds,seed,vec3(smile,brows,mouth));
    for(int i=0;i<3;i++)faceValues[i]=pose[i];
    vec2 eyes=autoGaze(seconds,seed);
    faceValues[3]=eyes.x;
    faceValues[4]=eyes.y;
}
// Evaluate the standalone GLSL Sound pass without a second synth in JS.
float soundSamples[8192*2];
int soundLength(int rate){return int(loopSeconds*rate+.5f);}
void renderSound(int rate,int start,int count){
    for(int i=0;i<count&&i<8192;i++){
        int s=start+i;
        vec2 lr=mainSound(s,float(s)/float(rate));
        soundSamples[2*i]=lr.x;
        soundSamples[2*i+1]=lr.y;
    }
}
#endif
unsigned char pixels[16384*4];
void render(int w,int h,int start,int count,int mode,float yaw,float pitch,float zoom,int fast,float smile,float seconds,float brows,float mouth,
            float upperYaw,float upperPitch,float tipYaw,float tipPitch,
            float largeYaw,float largePitch,float smallYaw,float smallPitch,
            float slideX,float slideY,float sway,float lift,
            float gazeX,float gazeY,float manual,int backdrop,float panX,float panY,float size){
    eyeSizeControl=size;
    modelOffset=vec2(panX,panY);
    backdropMode=backdrop;
    gazeControl=vec3(gazeX,gazeY,manual);
    mouthControl=mouth;
    hairSwing=vec4(upperYaw,upperPitch,tipYaw,tipPitch);
    hoopSwing=vec4(largeYaw,largePitch,smallYaw,smallPitch);
    necklaceSwing=vec4(slideX,slideY,sway,lift);
    browControl=brows;
    motionTime=seconds;
    smileControl=smile;
    viewPose=vec3(yaw,pitch,zoom);
    fastPass=fast;
    materialMode=mode;
    iResolution=vec3(w,h,1.f);
    for(int i=0;i<count;i++){
        int n=start+i;
        vec4 c;
        mainImage(c,vec2(n%w+.5f,h-n/w-.5f));
        for(int k=0;k<3;k++)pixels[i*4+k]=clamp(c[k]*255.f+.5f,0.f,255.f);
        pixels[i*4+3]=255;
    }
}
}
#ifndef __wasm__
int row=0;
unsigned char *image;
void *threadRunner(void *){
    int w=iResolution.x,h=iResolution.y;
    for(;;){
        int y=__atomic_fetch_add(&row,1,__ATOMIC_RELAXED); if(y>=h) return nullptr;
        for(int x=0;x<w;x++){
            vec4 c;
            mainImage(c,vec2(x+.5f,h-y-.5f));
            for(int k=0;k<3;k++) image[(y*w+x)*3+k]=clamp(c[k]*255.f+.5f,0.f,255.f);
        }
    }
}
int main(int argc,char**argv){
    int w=atoi(argv[1]),h=atoi(argv[2]);
#ifdef SIENNA_VIEWER
    if(const char* value=getenv("SIENNA_BIG_EYES"))eyeSizeControl=atof(value);
    if(argc<8||(argc>12&&argc!=20&&argc!=22&&argc!=26))return 1;
    if(argc>=9)smileControl=atof(argv[8]);
    if(argc>=10)motionTime=atof(argv[9]);
    if(argc>=11)browControl=atof(argv[10]);
    if(argc>=12)mouthControl=atof(argv[11]);
    if(argc==22||argc==26)gazeControl=vec3(atof(argv[20]),atof(argv[21]),1.f);
    if(argc>=20)for(int i=0;i<4;i++){
        hairSwing[i]=atof(argv[12+i]);
        hoopSwing[i]=atof(argv[16+i]);
        if(argc==26)necklaceSwing[i]=atof(argv[22+i]);
    }
    viewPose=vec3(atof(argv[3])-openingYaw,atof(argv[4]),atof(argv[5]));
    materialMode=atoi(argv[6]);
    fastPass=atoi(argv[7]);
#endif
    image=new unsigned char[w*h*3];
    iResolution=vec3(w,h,1.f);
    // Leave CPU headroom for the interactive viewer during offline previews.
    pthread_t threads[4];
    for(auto &t:threads)pthread_create(&t,nullptr,threadRunner,nullptr);
    for(auto t:threads)pthread_join(t,nullptr);
    fwrite(image,1,w*h*3,stdout);
}
#endif
