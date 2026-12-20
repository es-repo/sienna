// Tests the compiled offline path, without launching a browser.
import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
const page=readFileSync(new URL('index.html',import.meta.url),'utf8');
const src=readFileSync(new URL('Sienna.glsl',import.meta.url),'utf8');
const modules=['core','anatomy','studio','eyes','hair','surface','lens'];
assert.equal(src,modules.map(n=>readFileSync(new URL(n+'.glsl',import.meta.url),'utf8')).join('\n'),
             'Rebuild Sienna.glsl after editing its modules');
const webgl=page.split('<script id="image" type="text/glsl">')[1].split('</script>')[0].trim();
const bufferB=readFileSync(new URL('shadertoy/BufferB.glsl',import.meta.url),'utf8');
const image=readFileSync(new URL('shadertoy/ImagePass.glsl',import.meta.url),'utf8');
// Both renderers must use the same optimized geometry. Undo only the
// adapter for Shadertoy's entry point, dimensions and portrait-only UI.
const portrait=bufferB.slice(bufferB.indexOf('// SIENNA    /'),bufferB.indexOf('void mainImage(out vec4 color,in vec2 F)'));
assert.equal(portrait.replace('void renderSienna(', 'void mainImage(')
    .replaceAll('renderSize.', 'iResolution.').replace('if(material>3.)return','if(MODE==0&&material>3.)return').trim(),webgl);
assert(webgl.includes('if(candidates(origin))')&&webgl.includes('cavityAO'));
assert([bufferB,image].every(s=>s.includes('if(!still||iResolution.y<=1080.)return iResolution.xy;')));
assert(image.includes('texelFetch(iChannel1,ivec2(F),0)'));
assert(!/\b(?:sampler\w+|texture\w*|texelFetch|iFrame)\b/.test(src.replace(/\/\/[^\n]*/g,'')));
assert(page.includes('gl.drawArrays(gl.POINTS,'));
assert(page.includes('uniform float smileControl,motionTime,browControl;'));
assert(src.includes('#define MOTION_TIME iTime'));
assert(!page.includes('id="excerpt"') && page.includes('id="localAudio"'));
const binary=Buffer.from(page.match(/const cpu="(.*?)";/)[1], 'base64');
const js=page.split('<script>')[1].split('</script>')[0];
new Function(js);
const dimensions=new Function(js.slice(js.indexOf('function dimensions('),js.indexOf('function resetCounter('))+';return dimensions')();
assert.deepEqual(dimensions(475.5,713.25,2,1),[951,1427]);
assert.deepEqual(dimensions(475.5,713.25,2,.5),[476,713]);
assert.deepEqual(dimensions(390,585,3,.25),[293,439]);
assert(page.includes('<option value="1" selected>Native</option>'));
const countFrames=new Function('fps','performance','document',
    'let playing=true,exporting=false,frameStart=0,frameCount=0;'+
    js.slice(js.indexOf('function resetCounter('),js.indexOf('function sizePortrait('))+
    'return {presented,resetCounter}');
const fps={},clock={t:100,now(){return this.t}};
const meter=countFrames(fps,clock,{hidden:false});
for(let i=0;i<=15;i++){meter.presented();clock.t+=50}
assert.equal(fps.textContent,'20.0 FPS');
meter.resetCounter();
assert.equal(fps.textContent,'— FPS');
const {bindings,renderSegment}=new Function(js.slice(js.indexOf('function bindings'),js.indexOf('// Render the GLSL Sound'))
    +js.slice(js.indexOf('function eyeTarget'),js.indexOf('function workerMain'))+';return {bindings,renderSegment}')();
const {instance}=await WebAssembly.instantiate(binary,bindings());
// Only the expression clock advances the performance. A user takeover
// must be able to restart from any pose without changing it on frame zero.
const api=instance.exports;
const faceValues=new Float32Array(api.memory.buffer,api.faceValues.value,3);
function faceAt(t,seed=0,initial=[1,0,.55]){
    api.sampleExpression(t,seed,...initial);
    return [...faceValues];
}
for(const seed of [0,3.42,66.8]){
    const manual=[.21,-.9,.83];
    assert.deepEqual(faceAt(0,seed,manual),manual.map(Math.fround));
    let prev=faceAt(0,seed);
    assert.deepEqual(prev,[1,0,Math.fround(.55)]);
    const poses=[];
    for(let i=1;i<=30*45;i++){
        const pose=faceAt(i/30,seed);
        assert(pose.every((v,k)=>v>=(k===1?-1:0)&&v<=1&&Math.abs(v-prev[k])<.079),
               'Continuous automatic expression at frame '+i);
        poses.push(pose);
        prev=pose;
    }
    assert(poses.some(([s,b,m])=>m===0&&s<.4),'A relaxed closed smile');
    assert(poses.some(([s,b,m])=>b>.36&&m>.05),'A raised brow and parted lips');
    assert(poses.slice(90).some(([s,b,m])=>s>.8&&m>.34),'A return to an open smile');
}
assert.notDeepEqual(faceAt(2,0),faceAt(2,3.42),'Vary the performance between sessions');
console.log('Automatic expressions and seamless restart OK');
const glanceValues=new Float32Array(api.memory.buffer,api.faceValues.value+3*4,2);
function glanceAt(t,seed=0){
    faceAt(t,seed);
    return [...glanceValues];
}
for(const seed of [0,7.81,71.54]){
    assert.deepEqual(glanceAt(0,seed),[0,0]);
    const glances=Array.from({length:900},(_,i)=>glanceAt(i/30,seed));
    assert(glances.every(([x,y])=>Math.abs(x)<.19&&Math.abs(y)<.12),'Comfortable gaze range');
    assert(glances.some(([x])=>x<-.05)&&glances.some(([x])=>x>.05),'Glance to both sides');
    assert(glances.filter(([x,y])=>x===0&&y===0).length>440,'Most of the time looking at the camera');
}
console.log('Automatic glances and eye contact OK');
const sound=instance.exports,rate=44100,loop=sound.soundLength(rate);
assert.equal(loop,rate*27);
let peak=0,energy=0,sideEnergy=0,last=0,first=0;
for(let i=0;i<loop;i+=8192){
    const count=Math.min(8192,loop-i);
    sound.renderSound(rate,i,count);
    const lr=new Float32Array(sound.memory.buffer,sound.soundSamples.value,count*2);
    if(!i)first=lr[0];
    for(let j=0;j<lr.length;j+=2){
        peak=Math.max(peak,Math.abs(lr[j]),Math.abs(lr[j+1]));
        energy+=lr[j]**2;
        sideEnergy+=(lr[j]-lr[j+1])**2;
        last=lr[j];
    }
}
assert(peak<1&&energy/loop>.0005&&sideEnergy/loop>.00001,'Finite stereo sound without clipping');
assert(Math.abs(first-last)<.02,'Clean audio loop point');
console.log('Procedural stereo loop OK');
const w=336,h=504;
for(const material of [0,1,3]){
    const buffer=Buffer.alloc(w*h*4);
    for(let n=0;n<w*h;n+=8192){
        const pixels=renderSegment(instance.exports,w,h,n,Math.min(8192,w*h-n),{mode:material,yaw:0,pitch:0,zoom:1},false);
        buffer.set(pixels,n*4);
    }
    const at=(x,y)=>Array.from(buffer.subarray((y*w+x)*4,(y*w+x)*4+3));
    const [r,g,b]=at(0,0);
    if(material)assert(r>70&&r>b,'Neutral studio backdrop for inspection');
    else {
        assert(b>r+20&&b<139,'Night sky');
        const [rr,gg,bb]=at(45,106);
        assert(rr>154&&gg>180&&bb>201,'Moon visible high on the left');
        const [oceanR,,oceanB]=at(323,370);
        assert(oceanB>oceanR+10,'Cool water under the moon');
    }
    assert(at(144,160)[0]>92);
    assert(!buffer.some((v,i)=>i%4===3&&v!==255));
    if(!material){
        assert(at(141,153)[0]>at(141,153)[2]+28,'Warm skin');
        assert(at(159,61)[1]<85,'Dark hair');
    }
    if(material===3)assert(at(159,61)[1]>90,'Sculpt exposes the forehead and crown');
    if(process.argv[2])writeFileSync(process.argv[2]+material+'.rgba',buffer);
    console.log(({0:'Portrait',1:'Clay',3:'Sculpt'})[material]+' OK');
}

// Exercise the actual Wasm entry point with different camera poses.
// The rear view should occlude the face, with an unchanged studio backdrop.
const draft=(yaw,pitch=0,zoom=1,mode=0,smile=1,time=0)=>{
    const width=96,height=144;
    const data=renderSegment(instance.exports,width,height,0,width*height,
                             {mode,yaw,pitch,zoom,smile,time},true);
    assert(data.every((v,i)=>i%4!==3||v===255),'Opaque pixels');
    return data;
};
function difference(a,b){
    let sum=0;
    for(let i=0;i<a.length;i+=4)sum+=Math.abs(a[i]-b[i]);
    return 4*sum/a.length;
}
const initial=draft(0);
const reverse=draft(Math.PI);
assert(initial[(66*96+48)*4]>120,'Front cheek');
assert(reverse[(66*96+48)*4]<80,'Back of head');
assert(draft(Math.PI,0,1,3)[(66*96+48)*4]>90,'Sculpt exposes the back of the head');
assert(difference(initial,draft(.59))>12,'Horizontal camera movement');
assert(difference(initial,draft(0,.34))>12,'Vertical camera movement');
assert(difference(initial,draft(0,0,.8))>10,'Zoom out');
assert(page.includes('id="zoom" type="range" min="80" max="500"'));
assert(difference(draft(0,0,3),draft(0,0,4))>15,'400% face close-up');
assert(difference(draft(0,0,4),draft(0,0,5))>10,'500% face close-up');
assert(difference(initial,draft(Math.PI*2))<.55,'Orbit wraps');
assert.deepEqual(draft(0),initial,'Reset reproduces the original view');
console.log('Orbit, elevation, zoom and reset OK');

// In the normal pass the blue channel encodes the forward component.
// Find the silhouette independently of skin tone or studio lighting.
function outline(yaw,y,zoom=1,smile=1,time=0){
    const pose={mode:2,yaw,pitch:0,zoom,smile,time};
    const row=renderSegment(instance.exports,400,600,400*y,400,pose,false);
    let left=0,right=399;
    while(left<400&&row[left*4+2]<133)left++;
    while(right>=0&&row[right*4+2]<133)right--;
    assert(left<right,'Missing surface at row '+y);
    return [left,399-right];
}
const front=0;
const profile=Math.PI/2+front;
const opposite=-Math.PI/2+front;
// Look for the fold and chin within their vertical ranges. A change in
// tilt moves the extrema between rows even with the same anatomy.
for(const [angle,side] of [[profile,0],[opposite,1]]){
    const edge=y=>outline(angle,y)[side];
    const chin=Math.min(...[370,374,378,382].map(edge));
    const fold=Math.max(...[356,359,362].map(edge));
    assert(fold>chin+2,'Crease above chin');
    const upperLip=Math.min(...[315,318,320,322].map(edge));
    const lowerLip=Math.min(...[340,343,346].map(edge));
    // In profile the incisor faces sit behind both rounded lip margins.
    // A too-shallow step makes the teeth stick out when the head turns.
    const incisors=Math.min(...[326,328,330].map(edge));
    assert(incisors-upperLip>=7&&incisors-upperLip<=12,'Upper lip over the incisors');
    assert(incisors-lowerLip>=4&&incisors-lowerLip<=10,'Lower lip in front of the teeth');
    // Follow the descending lip as the mandible opens into a laugh.
    for(const amount of [1.25,1.5,1.75,2]){
        const lip=y=>outline(angle,y,1,amount)[side];
        const enamel=Math.min(...[326,328,330].map(lip));
        const bottom=Math.min(...[341,345,349,353,357,361,365,369].map(lip));
        assert(enamel-bottom>=2&&enamel-bottom<=8,'Lower lip ahead of enamel at '+amount);
    }
    // Screen distances measured in a 400 x 600 view. Require space
    // between the chin and both lip peaks without pushing the lips too far out.
    assert(chin-lowerLip>=6&&chin-lowerLip<=12,'Lower lip projects beyond chin');
    assert(upperLip<lowerLip&&chin-upperLip>=10&&chin-upperLip<=16,'Upper lip relative to chin');
    assert(edge(208)-upperLip>=5,'Upper jaw projects ahead of the brow');
    for(const amount of [0,.6]){
        const contour=y=>outline(angle,y,1,amount)[side];
        const peak=Math.min(...[320,325,330].map(contour));
        const pad=Math.min(...[370,374,378].map(contour));
        assert(pad-peak>=10&&pad-peak<=17,'Lip projection at smile '+amount);
        assert(Math.abs(pad-chin)<=1,'Stable chin across expressions');
    }
    const nose=Math.min(...[284,287,290].map(edge));
    assert(nose+12<upperLip&&edge(303)>nose+9,'Nasal tip turns under above the philtrum');
    assert(edge(401)>chin+35,'Jaw turns back toward throat');
    // Keep the upper lip and nose in frame up to maximum magnification.
    for(const zoom of [3,4,5]){
        if(zoom===5)assert(outline(angle,310,zoom)[side]>12,'Room ahead of nose at 5x');
        const lipMargin=outline(angle,300+34*zoom,zoom)[side];
        assert(lipMargin>40&&lipMargin<150,'Profile smile visible at '+zoom+'x');
    }
}
for(const y of [206,210,230,250,265,282]){
    const [a,b]=outline(front,y);
    assert(Math.abs(a-b)<=2,'Ears align at row '+y);
    assert(a>=68&&b>=68,'Ear flare at row '+y);
}
for(const y of [294,340,360,374,385,392,401]){
    const left=outline(profile,y)[0],right=outline(opposite,y)[1];
    assert(Math.abs(left-right)<=2,'Mirrored profiles at row '+y);
}
// At a three-quarter angle the outline clears the ears. Sample a band
// around the cheek pad and check both its width and its relief.
for(const [angle,side] of [[front+.763,0],[front-.763,1]]){
    const edge=y=>outline(angle,y)[side];
    const cheek=Math.min(...[260,265,270,275].map(edge));
    const projection=edge(222)-cheek;
    assert(cheek>=79&&cheek<=85,'Cheek width at three-quarter angle');
    assert(projection>3&&projection<9,'Cheek projects beyond the temple without flaring');
    assert(edge(302)>cheek+6,'Cheek tapers toward jaw');
}
console.log('Cheek width, ear alignment and both facial profiles OK');

// The pupils shift toward the camera as the head turns. Compare with
// the sclera at the same elevation, sampling around small reflections.
const portraitRow=(angle,y)=>renderSegment(instance.exports,400,600,400*y,400,
                         {mode:0,yaw:front+angle,pitch:0,zoom:1},false);
for(const [angle,left,right] of [[-.48,197,282],[0,149,248],[.48,118,203]]){
    const row=portraitRow(angle,243);
    const green=x=>(row[4*x-3]+row[4*x+1]+row[4*x+5])/3;
    for(const [center,offset] of [[left,-13],[right,13]]){
        const pupil=green(center);
        assert(pupil<25&&green(center+offset)>pupil+21,'Pupil and sclera at '+center+' for yaw '+angle);
    }
}
const teeth=portraitRow(0,330);
for(const x of [185,194,206,215]){
    assert(teeth[x*4+1]>155,'Visible upper tooth at '+x);
}
// Follow the cutting edges rather than just checking for bright enamel.
// The central pair extends below the shorter lateral incisors.
// The tilted incisal plane puts the two transitions on adjacent rows.
const edges=[336,337].map(y=>portraitRow(0,y));
for(const [central,lateral] of [[195,186],[205,215]]){
    assert(edges.some(row=>row[central*4+1]>row[lateral*4+1]+65),'Natural step between incisors');
}
const corners=portraitRow(0,322);
assert(corners[158*4+1]<45&&corners[242*4+1]<45,'Upturned mouth corners');
const lip=portraitRow(0,348);
assert(lip[800]-lip[801]>34,'Lower lip below the teeth');
// The temple stays clear of the brow and the roots stop before the ear.
const templeProfiles=[];
for(const side of [-1,1]){
    const row=portraitRow(side*Math.PI/2,211);
    assert(row[4*(200-67*side)]>95&&row[4*(200-23*side)]<65,'Temporal hairline in profile');
    // Find the skin beyond the dark roots in each profile. The hairline
    // recedes, comes forward at the temple and arcs back above the ear.
    function hairDepth(y){
        const line=portraitRow(side*Math.PI/2,y);
        for(let z=23;z<93;z++){
            const i=4*(200-z*side);
            if(line[i-4]+line[i]+line[i+4]>270)return z;
        }
        assert.fail('Missing hairline at row '+y);
    }
    const recess=Math.min(...[150,154,158].map(hairDepth));
    const point=Math.max(...[162,166,170].map(hairDepth));
    assert(hairDepth(134)>recess+10,'Rounded transition from forehead to temple');
    assert(point>=recess+2&&point<=recess+9,'Shallow temporal point');
    assert(point>hairDepth(198)+15,'Hair sweeps back toward the ear');
    templeProfiles.push([recess,point,hairDepth(198)]);
}
assert(templeProfiles[0].every((v,i)=>Math.abs(v-templeProfiles[1][i])<=3),
       'Comparable hairline curvature on the two sides');
console.log('Camera gaze, smile and both temples OK');

// Test several expressions in the actual Wasm renderer. The same
// cross-section should open progressively while the cheek rises.
function expressionRow(y,smile,time=0,mode=0,brows=0){
    return renderSegment(instance.exports,400,600,400*y,400,
                         {mode,yaw:front,pitch:0,zoom:1,smile,time,brows},false);
}
let lastHeight=-1,lastNormal=256;
for(const smile of [0,.5,.75,1]){
    let height=0;
    for(let y=324;y<=337;y++){
        const row=expressionRow(y,smile);
        // The warm lip shadow on emerging enamel is darker than a full smile.
        if(row[194*4+1]>132&&row[194*4+2]>100)height++;
    }
    assert(height>lastHeight,'More enamel visible at '+smile);
    if(smile===0)assert.equal(height,0,'Neutral lips closed');
    if(smile===1)assert(height>=9&&height<=12,'Upper teeth stay within the lifted lips');
    lastHeight=height;
    // Vertical component of the normal below the lower lid.
    const normal=expressionRow(260,smile,0,2)[142*4+1];
    assert(normal<lastNormal-6,'Cheek pad rises at '+smile);
    lastNormal=normal;
}
assert(expressionRow(246,0)[150*4+1]+30<expressionRow(246,1)[150*4+1],
       'Lower lid overlaps more of the iris in a smile');
assert.deepEqual(draft(0,0,1,0,1,0),initial,'Opening smile at rest');
assert(difference(initial,draft(0,0,1,0,1,1.5))>2,'Head moves');
// Count the cool, bright whites. A dark-pixel count confuses the lashes
// of the closed lid with a pupil, especially after adding lower lashes.
function exposedSclera(time){
    let total=0;
    for(let y=226;y<259;y++){
        const row=expressionRow(y,.75,time);
        // Exclude the moonlit temples, which can be as cool as the sclera.
        for(let x=132;x<274;x++)if(row[x*4+1]>90&&row[x*4]-row[x*4+2]<44)total++;
    }
    return total;
}
const shut=exposedSclera(2.24);
assert(shut<8&&exposedSclera(2.08)>115&&exposedSclera(2.52)>115,'Blink closes and reopens');
console.log('Smile range, cheek and eyelid coupling, head motion and blink OK');

// Measure hair position and visible iris separately, so moving only the
// painted brow cannot pass. Changing the brow must leave the lips alone.
let lastBrow=Infinity,lastIris=0;
for(const brows of [-1,0,1]){
    let top=Infinity,iris=0;
    for(let y=185;y<=252;y++){
        const row=expressionRow(y,.4,0,0,brows);
        if(y<224&&row[161*4+1]<56)top=Math.min(y,top);
        if(y>224&&row[150*4+1]<33)iris++;
    }
    assert(top<lastBrow-5,'Brow moves up at '+brows);
    assert(iris>lastIris,'Lids open with the brow at '+brows);
    lastBrow=top;lastIris=iris;
    assert.deepEqual(expressionRow(330,1,0,0,brows),teeth,'Independent expression controls');
}
console.log('Brow shape, lid response and independent smile OK');

// The skin between the brows stays smooth across the midline. A
// frown should gather on both sides, without splitting down the nose.
for(const brows of [0,-1]){
    const row=expressionRow(209,0,0,2,brows);
    assert(Math.abs(row[199*4]-row[200*4])<7,'Continuous forehead midline');
    for(const side of [-1,1]){
        const slope=Math.abs(row[(200+side*10)*4]-row[(200+side*6)*4]);
        assert(brows===0?slope<12:slope>32,'Inner brow response on side '+side);
    }
}
// Track each alar rim by its steepest lateral normal during a smile.
for(const side of [-1,1]){
    const rim=[0,1,2].map(smile=>{
        const row=expressionRow(290,smile,0,2);
        let best=22;
        for(let x=23;x<=33;x++)
            if(side*(row[(200+side*x)*4]-row[(200+side*best)*4])>0)best=x;
        return best;
    });
    assert(rim[0]<rim[1]&&rim[1]<rim[2]&&rim[2]-rim[0]<=4,'Nasal flare on side '+side);
}
console.log('Forehead continuity, frown and smile-driven nostril motion OK');

// In profile the chest moves toward the front edge of the image.
// Measure the silhouette, independently of pore detail and moving shadows.
for(const [angle,side] of [[profile,0],[opposite,1]]){
    const chest=time=>outline(angle,588,1,.75,time)[side];
    const rest=chest(0),inhaling=chest(.85),full=chest(1.92),exhaling=chest(3.15);
    assert(rest-full>=3&&rest-full<=6,'Subtle chest expansion');
    assert(rest>inhaling&&inhaling>full&&full<exhaling&&exhaling<rest,'Inhale and release');
    assert(Math.abs(rest-chest(4.58))<=1,'Chest returns to rest');
    assert(rest-chest(6.59)>=3,'Next breath');
}
// Find each shoulder against the warm background in the hairless view.
function shoulderHeights(time){
    const columns=[40,361];
    const top=[0,0];
    for(let y=450;y<=470&&top.includes(0);y++){
        const row=expressionRow(y,.75,time,3);
        columns.forEach((x,i)=>{
            if(!top[i]&&row[x*4]-row[x*4+2]<9)top[i]=y;
        });
    }
    assert(top.every(Boolean),'Both shoulders visible');
    return top;
}
const resting=shoulderHeights(0),raised=shoulderHeights(1.92);
resting.forEach((y,i)=>assert(y-raised[i]>=1&&y-raised[i]<=3,'Small shoulder lift'));
assert.deepEqual(shoulderHeights(4.58),resting,'Shoulders settle after exhaling');
console.log('Chest expansion and shoulder movement OK');

// The warm background separates cleanly from the neutral sculpt. Follow
// the rear silhouette down through the level of the clavicle on both sides.
for(const [angle,side] of [[profile,1],[opposite,-1]]){
    let previous=0;
    for(let y=438;y<=534;y+=4){
        const row=renderSegment(instance.exports,400,600,400*y,400,
                                {mode:3,yaw:angle,pitch:0,zoom:1},false);
        let radius=199;
        while(radius>0){
            const i=4*(200+side*radius);
            if(row[i]-row[i+2]<9)break;
            radius--;
        }
        assert(radius>90&&radius<158,'Back silhouette missing at row '+y);
        assert(radius>=previous-1,'Unexpected ridge on the back near row '+y);
        previous=radius;
    }
}
console.log('Neck-to-shoulder contour OK');

// In profile a separate, spherical deltoid left a nearly horizontal
// shelf above the joint. Read the vertical normal on both shoulders.
for(const time of [0,1.92]){
    for(const yaw of [profile,opposite]){
        const pose={mode:2,yaw,pitch:0,zoom:1,time};
        for(let y=444;y<=470;y+=2){
            const row=renderSegment(instance.exports,400,600,400*y+200,1,pose,false);
            assert(row[1]>6,'Shoulder shelf in profile at '+y);
        }
    }
    // From behind, check the space between the dress and each arm
    // and measure the taper without relying on skin highlights.
    const pose={mode:3,yaw:Math.PI,pitch:0,zoom:1,panY:-120,time};
    // The shoulder slopes gently out to the acromion, then turns
    // more sharply down the outer deltoid. Check both silhouettes.
    function topAt(x){
        for(let y=432;y<=510;y++){
            const p=renderSegment(instance.exports,600,600,600*(y-120)+300+x,1,pose,false);
            if(p[0]-p[2]<9)return y;
        }
        assert.fail('No shoulder at '+x);
    }
    for(const side of [-1,1]){
        const crest=topAt(side*180);
        const slope=crest-topAt(side*134);
        const drop=topAt(side*220)-crest;
        assert(slope>=4&&slope<=12&&drop>2*slope&&drop<40,'Shoulder contour on side '+side);
    }
    // Sample clear of the hair. The raised binding must turn the
    // surface normal at both edges, even with no fabric shader.
    for(const yaw of [0,Math.PI]){
        const normals=[];
        for(let y=551;y<=577;y++){
            const p=renderSegment(instance.exports,600,600,600*(y-120)+427,1,{...pose,mode:2,yaw},false);
            normals.push(p[1]);
        }
        const top=normals.indexOf(Math.min(...normals));
        const bottom=normals.indexOf(Math.max(...normals));
        assert(bottom>top&&bottom-top<=9&&normals[bottom]-normals[top]>100,'Raised neckline at '+yaw);
    }
    const shoulderEdge=[0,0];
    for(const y of [560,640,680,700]){
        const row=renderSegment(instance.exports,600,600,600*(y-120),600,pose,false);
        const surface=x=>row[x*4]-row[x*4+2]<9;
        for(const side of [-1,1]){
            let outer=299;
            while(outer>0&&!surface(300+side*outer))outer--;
            const i=side===1?1:0;
            if(y===560){
                shoulderEdge[i]=outer;
                continue;
            }
            // A widening axis used to cancel the narrowing muscle
            // radii, leaving parallel sides even below the deltoid.
            const taper=shoulderEdge[i]-outer;
            assert(taper>=(y===640?4:8)&&taper<24,'Upper arm taper at '+y);
            let inner=outer;
            while(inner>0&&surface(300+side*inner))inner--;
            assert(outer-inner>70&&outer-inner<90,'Upper arm blends into dress at '+y);
            assert(surface(300+side*130),'Missing rib cage at '+y);
        }
    }
}
console.log('Shoulder slope and upper arm separation OK');

const scan=(y,opts,live=false)=>renderSegment(instance.exports,400,600,400*y,400,
    {mode:0,yaw:front,pitch:0,zoom:1,smile:1,...opts},live);
// Look for exposed scalp behind either temple when the skull tilts.
// Hair catches cool highlights, so test for warm skin instead of brightness.
for(const pitch of [-.42,0,.36])for(const yaw of [Math.PI,2.6,-2.6]){
    for(const y of [124,150,180]){
        const row=scan(y,{yaw,pitch,smile:.6});
        for(let x=116;x<=284;x++){
            const i=4*x;
            assert(row[i]-row[i+2]<=27,'Scalp visible at '+[yaw,pitch,x,y]);
        }
    }
}
console.log('Hair coverage above the ears and across the back of the head OK');

// Reframing moves the entire subject, preserving the environment.
for(const zoom of [1,2,4,5]){
    for(const [dx,dy] of [[26,-18],[-26,18]]){
        const y=zoom===1?245:277;
        const offset={zoom,panX:dx/zoom,panY:dy/zoom};
        const base=scan(y,{mode:2,zoom}).slice(108*4,292*4);
        const moved=scan(y+dy,{mode:2,...offset}).slice((108+dx)*4,(292+dx)*4);
        assert(difference(moved,base)<1.6,'Model follows pan at zoom '+zoom);
    }
}
for(const backdrop of [0,1,2]){
    assert.deepEqual(scan(87,{backdrop}).slice(0,116),scan(87,{backdrop,panX:75,panY:61}).slice(0,116),
        'Panning leaves background '+backdrop+' fixed');
}
console.log('Position controls and stationary background OK');
const relief=b=>Math.max(...[168,169,170,171].map(y=>expressionRow(y,.4,0,2,b)[202*4+1]
                                                        -expressionRow(y+2,.4,0,2,b)[202*4+1]));
const midLift=relief(.6);
assert(relief(0)<4&&midLift>8&&relief(1)>midLift+11,'Forehead folds increase with brow elevation');

for(const smile of [0,.5,1]){
    function opening(mouth){
        let crowns=0,gap=0;
        for(let y=322;y<354;y++){
            const [r,g,b]=scan(y,{smile,mouth}).subarray(194*4,194*4+3);
            if(g>132&&b>100&&r-b<55)crowns++;
            if(g<33)gap++;
        }
        return {crowns,gap};
    }
    const closed=opening(0),parted=opening(.55),open=opening(1);
    assert.equal(closed.crowns,0,'Closed lips cover the teeth');
    assert(parted.crowns>=4&&open.gap>parted.gap+5,'Jaw opens below the fixed incisors at smile '+smile);
    assert(difference(scan(243,{smile,mouth:0}),scan(243,{smile,mouth:1}))<.02,'Mouth keeps the same eye expression');
}
assert.deepEqual(scan(330,{mouth:.55}),teeth,'Opening pose matches Auto');
console.log('Forehead relief, closed smiles and jaw travel OK');

const gazeRow=(y,aimX,aimY)=>scan(y,{manual:true,aimX,aimY,smile:.1});
for(const [x1,x2] of [[139,161],[238,261]]){
    const left=gazeRow(242,-1,0),right=gazeRow(242,1,0);
    assert(left[4*x1+1]<16&&right[4*x2+1]<16,'Pupil moves horizontally');
    assert(left[4*x2+1]>102&&right[4*x1+1]>102,'Visible bright sclera on the opposite side');
}
assert(gazeRow(234,0,-1)[597]<25&&gazeRow(249,0,1)[597]<25,'Pupil and lids follow vertical gaze');
console.log('Manual gaze and eye lighting OK');

// Check the experiment independently of the portrait regression tests.
assert(page.includes('id="eyeSize" type="range" min="0" max="100" step="1" value="0"'));
assert(page.includes('id="eyeSizeValue" for="eyeSize">0%</output>'));
assert(src.includes('#define BIG_EYES 0.'));
function whites(options){
    let count=0;
    for(let y=211;y<261;y+=2){
        // Measure exposed sclera in neutral light. Moonlit skin at the
        // outer canthus can also be bright blue when the eye is closed.
        const row=scan(y,{backdrop:2,eyeSize:1,...options});
        for(let i=125*4;i<275*4;i+=4){
            if(row[i+1]>105&&Math.abs(row[i]-row[i+2])<30)count++;
        }
    }
    return count;
}
// Sampling the eye whites catches a rounded or boolean uniform in the
// actual compiled renderer. Each stop must expose more of the eye.
let previousArea=0;
for(const eyeSize of [0,.25,.5,.75,1]){
    const area=whites({eyeSize});
    assert(area>previousArea+10,'Distinct eye aperture at '+eyeSize);
    assert(whites({eyeSize,time:2.24})<5,'Complete blink at '+eyeSize);
    previousArea=area;
}
const smiling=previousArea;
assert(smiling>2*whites({eyeSize:0}),'Larger eye openings');
assert(whites({smile:0})>smiling,'Cheeks lift in a smile');
assert(whites({brows:-1})<smiling&&whites({brows:1})>smiling,'Brows drive the large lids');
assert(whites({time:2.52})>100,'Large eyes reopen');
for(const aimX of [-1,1]){
    const line=scan(239,{eyeSize:1,manual:true,aimX,aimY:0,smile:.1});
    for(const x of [152,248]){
        assert(line[4*(x+16*aimX)+1]<38&&line[4*(x-16*aimX)+1]>120,'Both large pupils track gaze');
    }
}
for(const yaw of [-1.2,-.48,0,.48,1.2]){
    const pose={yaw,smile:.62,brows:.3};
    const large=scan(239,{...pose,eyeSize:1});
    assert(difference(large,scan(239,pose))>3,'Eye style visible from yaw '+yaw);
    for(const eyeSize of [.5,1]){
        const sized={...pose,eyeSize};
        assert.deepEqual(scan(239,sized),scan(239,sized,true),'Matching live and still eyes');
    }
    assert.deepEqual(scan(330,{...pose,eyeSize:1}),scan(330,pose),'Mouth unaffected by style');
}
console.log('Eye size range, blinking, gaze and angled views OK');

assert(page.includes('id="smile" type="range" min="0" max="200" step="1" value="100"'));
const linkedOpening=new Function('clamp',js.slice(js.indexOf('function opening(face)'),js.indexOf('function startExpressions()'))
    +';return opening')((n,lo,hi)=>Math.min(hi,Math.max(lo,n)));
assert.equal(linkedOpening({smile:1,mouth:-1}),.55);
assert.equal(linkedOpening({smile:2,mouth:-1}),1);
assert.equal(linkedOpening({smile:2,mouth:0}),0);
let lastGap=-1,lastCheek=256,lastWhites=[Infinity,Infinity];
for(const smile of [1,1.25,1.5,1.75,2]){
    let gap=0;
    for(let y=334;y<361;y++)if(scan(y,{smile})[194*4+1]<33)gap++;
    const cheek=scan(260,{smile,mode:2})[142*4+1];
    assert(gap>lastGap && cheek<lastCheek,'Laugh opens the jaw and raises the cheeks at '+smile);
    lastCheek=cheek;
    lastGap=gap;
    for(const eyeSize of [0,1]){
        const area=whites({eyeSize,smile});
        assert(area>0&&area<lastWhites[eyeSize],'Lids narrow progressively at '+smile);
        lastWhites[eyeSize]=area;
    }
    const mouth=linkedOpening({smile,mouth:-1});
    for(const y of [330,345,360])
        assert(difference(scan(y,{smile}),scan(y,{smile,mouth}))<.05,'Viewer and shader agree at '+smile);
}
assert(lastGap>15,'Full laugh separates dental arches');
assert(scan(330,{smile:2,mouth:0})[194*4+1]<110,'Manual mouth can still close');
for(const eyeSize of [0,1])assert(whites({eyeSize,smile:2,time:2.24})<5,'Blink during a laugh');
console.log('Smile through full laugh, linked jaw and manual override OK');

const Inertia=new Function(js.slice(js.indexOf('class Inertia'),js.indexOf('const inertia='))+';return Inertia')();
const sim=new Inertia();
const initialSwing=sim.sample(0,.22,.1);
assert(initialSwing[2]>initialSwing[0]&&initialSwing[3]>initialSwing[1],'Long hair trails the nape');
assert(initialSwing[4]>initialSwing[6]&&initialSwing[5]>0,'Hoops respond to both axes');
const rebound=sim.sample(143);
assert(rebound[4]<0&&rebound[2]>0,'Hoop reverses before the hair tips');
assert(sim.sample(3500).every(x=>x===0)&&!sim.active,'Inertia settles to rest');
const swing=sim.sample(3600,.42,0);
const moving={yaw:Math.PI+front,swing};
assert.deepEqual(scan(146,moving),scan(146,{yaw:moving.yaw}),'Roots stay fixed');
assert(difference(scan(498,moving),scan(498,{yaw:moving.yaw}))>3,'Hair tips move');
// Hold the head rigid to isolate motion of the fine hairs from the
// facial shadows and long locks. Check the temple and ear on both sides.
for(const side of [-1,1]){
    const yaw=side*Math.PI/2;
    for(const [start,near,far] of [[182,43,69],[224,24,52]]){
        let changed=0;
        for(let y=start;y<start+24;y+=3){
            const a=scan(y,{yaw},true),b=scan(y,{yaw,swing},true);
            for(let z=near;z<far;z++){
                const i=4*(200-z*side);
                if(Math.abs(a[i]-b[i])>12)changed++;
            }
        }
        assert(changed>5,'Loose strands swing on side '+side+' near row '+start);
    }
}
const ring={yaw:profile,swing};
assert(difference(scan(304,ring),scan(304,{yaw:profile}))>.5,'Earrings swing');
for(const [y,opts] of [[241,{}],[248,{}],[303,ring],[431,{}],[515,moving]])
    assert.deepEqual(scan(y,opts,true),scan(y,opts),'Live shading matches still at '+y);
console.log('Rotation response, attachment and full shading in motion OK');

// Look down into the open mouth from three quarters. There must be a
// continuous transition from lower enamel into the warm inner lip.
const above={yaw:.67,pitch:-.18,smile:.85,mouth:1};
const rows=Array.from({length:13},(_,j)=>scan(357+j,above));
for(const x of [127,131,135]){
    const red=rows.map(row=>row[4*x]),green=rows.map(row=>row[4*x+1]);
    assert(green[0]<25&&green[5]>85,'Lower enamel visible against the mouth cavity');
    assert(Math.min(...red.slice(5))>75,'No dark gap below the lower teeth');
    assert(red[11]>green[11]+42,'Lower teeth meet the lip');
}
const silverCount=[0,0];
for(let y=296;y<=313;y++){
    const row=scan(y,{});
    for(const center of [93,307])for(let x=center-13;x<=center+13;x++){
        const [r,g,b]=row.subarray(x*4,x*4+3);
        if(r>169&&g>164&&b>154&&Math.abs(r-b)<35)silverCount[center<200?0:1]++;
    }
}
assert(silverCount.every(n=>n>=10),'Silver highlights under both lobes');
console.log('Lower tooth contact and silver hoops OK');

// Check the new materials in the same view used on first load. The gem
// follows the chest through the breathing cycle and clears the neckline.
function pendantCenter(time,swing){
    let total=0,weightedY=0,weightedX=0;
    for(let y=516;y<550;y++){
        const row=scan(y,{time,swing});
        for(let x=181;x<=218;x++){
            const i=x*4;
            if(row[i+2]>130&&row[i+2]>row[i]+33){
                weightedY+=y;
                weightedX+=x;
                total++;
            }
        }
    }
    assert(total>=90,'Blue stone visible inside the silver rim');
    return {x:weightedX/total,y:weightedY/total};
}
const drop=pendantCenter(0);
assert(drop.y>533&&drop.y<537&&Math.abs(drop.y-pendantCenter(1.92).y-3)<1,'Pendant follows the chest');
for(const side of [-1,1]){
    const motion=new Inertia();
    const impulse=motion.sample(0,side*.42,side*.12);
    const travel=(pendantCenter(0,impulse).x-drop.x)*side;
    assert(travel>5&&travel<9,'Pendant lags behind a turn with bounded travel');
    assert(travel>Math.abs(impulse[8])+1,'Pendant swings farther than its chain');
    const shift=motion.sample(220);
    assert(shift[8]*side>0&&shift[10]*side<0,'Pendant swings back independently');
    assert.deepEqual(pendantCenter(0,motion.sample(3200)),drop,'Necklace settles');
}
let sparks=0,dark=0;
for(let y=570;y<600;y++){
    const row=scan(y,{});
    for(let x=58;x<342;x++){
        const i=x*4;
        if(row[i+2]>150&&row[i+1]>100)sparks++;
        if(row[i+2]>row[i]&&row[i]<85)dark++;
    }
}
assert(dark>7300&&sparks>70&&sparks<500,'Sparse highlights over dark fabric');
assert.deepEqual(scan(108,{}).slice(-52),scan(108,{yaw:1.24}).slice(-52),'Sky stays fixed on orbit');
// Compare identical skin patches at the temple, cheek and shoulder.
// The reflection is cool and directional, confined to the ocean scene.
for(const [x,y] of [[129,172],[129,280],[104,483]]){
    const sample=backdrop=>scan(y,{backdrop});
    const moon=sample(0),city=sample(1),studio=sample(2);
    for(const i of [4*x,4*(400-x)]){
        assert.deepEqual(city.slice(i,i+3),studio.slice(i,i+3),'No moon reflection in other settings');
    }
    const gain=(x,c)=>moon[4*x+c]-studio[4*x+c];
    assert(gain(x,2)>gain(x,0)+20&&gain(x,1)>8,'Cool reflection at '+y);
    assert(gain(400-x,2)<5,'Unlit side stays warm at '+y);
}
const lights=scan(108,{backdrop:1});
assert(lights[372*4]>lights[372*4+1]+26,'City lights remain available');
assert.notDeepEqual(scan(314,{backdrop:0}).slice(0,164),scan(314,{backdrop:2}).slice(0,164));
assert.deepEqual(scan(395,{backdrop:2}).slice(-100),scan(395,{backdrop:2,time:1.54}).slice(-100),'Still studio background');
for(const [y,feature] of [[307,'Clouds'],[395,'Waves']]){
    const sky=time=>scan(y,{time}).slice(-256);
    assert(difference(sky(0),sky(3.15))>2,feature+' move with the clock');
    assert.deepEqual(sky(3.15),sky(3.15),feature+' stay fixed during pause');
}
// Follow a strip directly below the moon at the viewer's 30 fps target.
// Glints should change within a tenth of a second, with enough continuity
// between adjacent frames to distinguish moving water from random noise.
let adjacent=0,tenth=0;
for(const y of [365,391,410,428,448]){
    const samples=Array.from({length:15},(_,i)=>scan(y,{time:i/30},true).subarray(28*4,80*4));
    for(let i=0;i<12;i++){
        adjacent+=difference(samples[i],samples[i+1]);
        tenth+=difference(samples[i],samples[i+3]);
    }
}
assert(tenth/60>14,'Visible shimmer over 100 ms');
assert(tenth>2*adjacent,'Continuous reflection between frames');
console.log('Pendant, sequins and moonlight motion OK');
