// The solid model lies in the union of these conservative boxes.
// The loose strands and lashes still run on rays missing all the solids.
bool probeBox(vec3 p,vec3 inv,vec3 halfSize){
    vec3 c=-p*inv,r=abs(inv)*halfSize;
    vec3 lo=c-r,hi=c+r;
    return max(max(lo.x,lo.y),lo.z)<=min(min(hi.x,hi.y),hi.z);
}
bool candidates(vec3 origin){
    vec3 oh=localPoint(origin),ih=1./(headEye+vec3(1.e-15));
    if(probeBox(oh-vec3(0,233,0),ih,vec3(137,204,158)))return true;
    if(probeBox(oh-vec3(0,506,-95),ih,vec3(132.+200.*abs(bendEnds.x)+520.*abs(bendEnds.z)+90.*length(bendNeck),293.,164.)))return true;
    vec3 q=origin-vec3(pivot.x,0.,0.),ir=1./(eyeAxis+vec3(1.e-15));
    if(probeBox(q-vec3(0,352,-30),ir,vec3(112,167,112)))return true;
    if(probeBox(q-vec3(0,1100,0),ir,vec3(186,701,182)))return true;
    return probeBox(q-vec3(0,1100,0),ir,vec3(272,646,148));
}
