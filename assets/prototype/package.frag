#version 460 core
#include <flutter/runtime_effect.glsl>

// Analytic instance renderer for the box primitives in ryzen.glb.
// World Y is up. The camera basis matches OrbitCamera.project.
uniform vec4 view;    // viewport center, focal length, eye distance
uniform vec4 basis;   // cos yaw, sin yaw, cos pitch, sin pitch
uniform vec4 pose;    // lid, board and silicon offsets, light azimuth
uniform vec4 lid;     // plate radius, tab half-width, corner inset, outer edge
uniform vec4 heights; // lid height, underside of plate, board radius, board depth
uniform vec4 ccd1;
uniform vec4 ccd2;
uniform vec4 ioDie;
uniform vec4 caps;    // radius, first, spacing, height
uniform vec4 sizes;   // cap half-sizes, silicon height, antialias radius
uniform vec4 nickel;
uniform vec4 maskInk;
uniform vec4 silicon;
uniform vec4 ceramic;
uniform float refined; // 0 keeps the original 9.5 comparison and 9.6 fallback
uniform float pixelSize; // logical units per physical pixel
uniform sampler2D atlas;
out vec4 fragColor;

const float farAway = 100.0;
float slab(vec3 ro, vec3 inv, vec3 center, vec3 halfSize) {
  vec3 t = (center - ro) * inv;
  vec3 r = halfSize * abs(inv);
  vec3 a = t-r, b = t+r;
  float front = max(max(a.x,a.y),a.z);
  return front < min(min(b.x,b.y),b.z) ? front : farAway;
}
float plate(vec3 ro,vec3 inv,vec4 box,float bottom,float top) {
  return slab(ro,inv,vec3(box.x,(bottom+top)*.5,box.y),
    vec3(box.z,(top-bottom)*.5,box.w));
}
float rectangle(vec2 p,vec2 halfSize) {
  vec2 d=abs(p)-halfSize;
  return max(d.x,d.y);
}
float outline(vec2 p) {
  vec2 a=abs(p);
  float center = max(a.x,a.y)-lid.x;
  float outside = max(a.x,a.y)-lid.w;
  float tabs = min(a.x,a.y)-lid.y;
  float corners = lid.z-min(a.x,a.y);
  return min(center,max(outside,min(tabs,corners)));
}
float surface(vec3 p) {
  float edge=outline(p.xz);
  float floorY=max(abs(p.x),abs(p.z))<lid.x-.0002 ? heights.y : 0.0;
  return max(edge,max(p.y-heights.x,floorY-p.y));
}
vec3 metalNormal(vec3 p){
  float e=refined>.5 ? .046 : .035;
  vec3 h=vec3(e,0,0);
  vec3 n=vec3(surface(p+h.xyy)-surface(p-h.xyy),
    surface(p+h.yxy)-surface(p-h.yxy),surface(p+h.yyx)-surface(p-h.yyx));
  // Roll the normal into the flat face without a hard shoulder at the bevel.
  if(refined>.5) n=sign(n)*smoothstep(vec3(0),vec3(2.*e),abs(n))*(2.*e);
  return normalize(n + vec3(0,0.00001,0));
}
vec3 boxNormal(vec3 p, vec3 halfSize,float bevel) {
  vec3 d=abs(p)-halfSize;
  return normalize(sign(p)*max(vec3(0), d+bevel)+vec3(0,.00001,0));
}
float noise2(vec2 p){
  vec3 v=fract(p.xyx*vec3(.1031,.103,.0973));
  v+=dot(v,v.yzx+33.33);
  return fract((v.x+v.y)*v.z);
}
// Two broad studio lights reflected in a cool environment. Roughness
// widens the highlights. The narrow strip picks up the machined edges.
vec3 studio(vec3 n, vec3 eye, vec3 p, float roughness) {
  vec3 r=reflect(-eye,n);
  float u=dot(vec2(cos(pose.w),sin(pose.w)),r.xz+.27*p.xz);
  float a=.17+roughness*.61;
  float key=1.0-smoothstep(.025,a,abs(u-.24));
  float rim=1.0-smoothstep(.012,a*.55,abs(u+.65));
  float sky=.32+.31*smoothstep(-.35,.55,r.y)+.08*n.y;
  float fresnel=pow(1.0-clamp(dot(n,eye),0.0,1.0),4.0);
  return vec3(sky)+key*vec3(.36,.35,.32)+rim*vec3(.23,.27,.32)
    +vec3(.15,.18,.24)*fresnel+vec3(.12,.15,.20)*r.x;
}

// Interpolate neighboring tool marks in object space. Fade the finer pass
// as it falls below a screen pixel or the plate turns edge-on.
float brush(vec2 uv){
  vec2 cell=floor(uv);
  vec2 f=fract(uv);
  f=f*f*(3.-2.*f);
  return mix(mix(noise2(cell),noise2(cell+vec2(1,0)),f.x),
             mix(noise2(cell+vec2(0,1)),noise2(cell+vec2(1,1)),f.x),f.y)-.5;
}
vec3 brushedNickel(vec3 q,vec3 n,vec3 eye,vec3 reflection,float feather){
  float facing=clamp(dot(n,eye),0.,1.);
  float footprint=feather/max(.12,facing);
  float coarse=brush(q.xz*vec2(3.,44.));
  float fine=brush(q.xz*vec2(9.,126.));
  float grain=coarse*.047*(1.-smoothstep(.01,.035,footprint))
             +fine*.054*(1.-smoothstep(.003,.011,footprint));
  // An elongated softbox and its dark border give the nickel a machined rim.
  vec3 r=reflect(-eye,n);
  vec2 axis=vec2(cos(pose.w),sin(pose.w));
  float band=dot(axis,r.xz+.27*q.xz);
  float falloff=1.-smoothstep(.02,.23,abs(band+.19));
  float edge=1.-smoothstep(.0,.09,abs(band-.42));
  vec3 color=sqrt(nickel.rgb)*reflection+.093;
  color+=grain-.091*falloff+edge*vec3(.066,.071,.077);
  color+=vec3(.06,.075,.10)*(1.-abs(n.y))*(1.-facing);
  // Preserve gradients at the bright end of the existing studio lights.
  vec3 high=max(color-.84,vec3(0));
  return min(color,vec3(.84))+high/(1.+high*5.6);
}

// Every bay has the same three capacitors. Fold the board into a single
// quadrant to find a nearby footprint without tracing extra shadow rays.
vec2 bay(vec2 p){
  vec2 a=abs(p);
  float along=min(a.x,a.y);
  float i=clamp(floor((along-caps.y)/caps.z+.5),0.,2.);
  return vec2(max(a.x,a.y)-caps.x,along-caps.y-i*caps.z);
}
vec3 carrier(vec3 base,vec2 p,float feather){
  vec2 axis=vec2(cos(pose.w),sin(pose.w));
  float gap=max(pose.x-pose.y,0.);
  float contact=1.-smoothstep(-.018,.10,outline(p));
  float blur=.065+.25*gap;
  float shade=1.-smoothstep(-blur,blur,outline(p+axis*(.065+.2*gap)));
  vec2 local=bay(p);
  float distanceToCap=rectangle(local,sizes.xy);
  float joint=rectangle(vec2(abs(local.x)-.134,local.y),vec2(.047,.098));
  float solder=1.-smoothstep(-feather,feather,joint);
  // Two fine, staggered routing rings inside the outer row of board vias.
  // Keep clearance around the orientation marker and fade at grazing angles.
  vec2 edge=vec2(max(abs(p.x),abs(p.y)),min(abs(p.x),abs(p.y)));
  float inset=heights.z-edge.x;
  float jog=clamp(.055-abs(fract(edge.y/.448)*.448-.224),0.,.017);
  float trace=abs(abs(inset-.166-jog)-.018);
  float route=1.-smoothstep(.002,.007+feather,trace);
  route*=1.-smoothstep(1.94,2.02,edge.y);
  route*=smoothstep(.12,.65,abs(basis.w));
  base+=vec3(.025,.116,.081)*route;
  base=mix(base,vec3(.69,.69,.63),solder);
  float capShadow=1.-smoothstep(-.018,.073,rectangle(bay(p+.026*axis),sizes.xy));
  base*=1.-.31*capShadow-.24*(1.-smoothstep(.0,.042,distanceToCap));
  base*=1.-.29*contact*(1.-smoothstep(.0,.22,gap));
  base*=1.-.38*shade*(1.-smoothstep(.0,1.45,gap));
  float dieGap=max(0.,pose.z-pose.y);
  vec2 shadowPoint=p+axis*(.043+.19*dieGap);
  float dieEdge=min(rectangle(shadowPoint-ccd1.xy,ccd1.zw),
                min(rectangle(shadowPoint-ccd2.xy,ccd2.zw),rectangle(shadowPoint-ioDie.xy,ioDie.zw)));
  float penumbra=.05+.24*dieGap;
  base*=1.-.33*(1.-smoothstep(-penumbra,penumbra,dieEdge))*
                   (1.-smoothstep(0.,1.3,dieGap));
  return base;
}

// Illustrative floorplans. The two CCDs have eight site regions flanking
// a shared cache band. Wider I/O blocks use a different pattern.
vec3 etchedDie(vec3 q,vec3 eye,vec4 die,vec3 base,float feather){
  vec2 uv=.5+.5*q.xz/die.zw;
  bool io=die.z>ccd1.z;
  float middle=abs(uv.y-.5);
  bool spine=middle<(io ? .105 : .13);
  vec2 grid=io ? vec2(5.,2.) : vec2(4.,2.);
  if(spine) grid=io ? vec2(10.,1.) : vec2(16.,1.);
  vec2 cell=fract(uv*grid);
  vec2 border=min(cell,1.-cell)*die.zw*2./grid;
  float width=feather/max(.2,abs(eye.y));
  float lane=1.-smoothstep(.004,.012+width,min(border.x,border.y));
  float corner=1.-smoothstep(.005,.013+width,abs(middle-(io ? .105 : .13))*die.w*2.);
  vec2 block=floor(uv*grid);
  float details=1.-smoothstep(.008,.032,width);
  // Fade the smallest metal tracks before their pitch falls below a pixel.
  vec2 aa=clamp(width*grid/(2.*die.zw),vec2(.001),vec2(.23));
  float banks=smoothstep(.5-aa.x,.5+aa.x,cell.x)*.048+
              smoothstep(.67-aa.y,.67+aa.y,cell.y)*.039;
  vec2 trackCoord=spine ? q.xz : q.zx;
  float traces=.032*cos(trackCoord.x*152.)*details;
  float crossed=cos(trackCoord.y*97.+block.x)*.015;
  traces+=crossed*details*smoothstep(.02,.06,min(border.x,border.y));
  vec3 film=.5+.5*cos(vec3(.4,2.25,4.45)+eye.y*7.+2.3*uv.x+1.6*uv.y+
                      dot(eye.xz,vec2(2.,-1.2))+.45*sin(pose.w));
  vec3 color=base*.73+film*vec3(.30,.28,.32)+banks+traces;
  float contrast=1.-smoothstep(.055,.22,max(aa.x,aa.y));
  color*=mix(.945,.82+.25*noise2(block),contrast);
  if(spine) color=mix(color,vec3(.09,.56,.55),.33);
  color=mix(color,vec3(.07,.13,.20),.79*lane*contrast);
  color=mix(color,vec3(.92,.73,.39),.68*corner);
  float rim=min(die.z-abs(q.x),die.w-abs(q.z));
  // A narrow reflected strip rolls across the passivation layer. Grazing
  // views strengthen the reflection without obscuring the cache band.
  vec2 axis=vec2(cos(pose.w),sin(pose.w));
  float facing=clamp(eye.y,0.,1.);
  float grazing=(1.-facing)*(1.-facing);
  float sweep=dot(axis,q.xz*.59+eye.xz);
  float strip=1.-smoothstep(.018,.15+width,abs(sweep-.22));
  color=mix(color,vec3(.82,.93,1.),.09*grazing+strip*(.085+.10*grazing));
  float edge=1.-smoothstep(.004,.018+feather,rim);
  float oxide=1.-smoothstep(.016,.045+width,rim);
  color*=1.-.18*oxide;
  return mix(color,vec3(.64,.76,.83)+strip*.18,.66*edge);
}

vec4 shade(vec2 pixel) {
  vec2 screen=(pixel-view.xy)/view.z;
  vec3 forward=vec3(basis.y*basis.z,basis.w,basis.x*basis.z);
  vec3 right=vec3(basis.x,0,-basis.y);
  vec3 down=vec3(basis.y*basis.w,-basis.z,basis.x*basis.w);
  vec3 rd=right*screen.x+down*screen.y-forward;
  vec3 ro=forward*view.w;
  vec3 inv=mix(vec3(-1),vec3(1),step(vec3(0),rd))/max(abs(rd),vec3(.000001));
  vec3 a=ro-vec3(0,pose.x,0);
  float t=plate(ro,inv,vec4(0,0,heights.zz),pose.y-heights.w,pose.y);
  float id=1.0;
  float top=heights.x;
  if (plate(a,inv,vec4(0,0,lid.ww),0.0,top)<t) {
    float hit=plate(a,inv,vec4(0,0,lid.xx),heights.y,top);
    float center=(lid.x+lid.w)*.5;
    float width=(lid.w-lid.x)*.5;
    float ext=(lid.w-lid.z)*.5;
    float mid=lid.w-ext;
    // The corner and its return together with the plate fill a square.
    // Exclude the inner overlap below the plate.
    for(int i=0;i<2;i++){
      float s=i==0 ? -1.0 : 1.0;
      hit=min(hit,plate(a,inv,vec4(center*s,0,width,lid.y),0.0,top));
      hit=min(hit,plate(a,inv,vec4(0,center*s,lid.y,width),0.0,top));
      for(int j=0;j<2;j++){
        float k=j==0 ? -1.0 : 1.0;
        hit=min(hit,plate(a,inv,vec4(mid*s,center*k,ext,width),0.0,top));
        hit=min(hit,plate(a,inv,vec4(center*s,(lid.x+lid.z)*.5*k,width,(lid.x-lid.z)*.5),0.0,top));
      }
    }
    if(hit<t){t=hit;id=0.0;}
  }

  vec4 die=ccd1;
  float depth=plate(ro,inv,ccd1,pose.z,pose.z+sizes.z);
  float d=plate(ro,inv,ccd2,pose.z,pose.z+sizes.z);
  if(d<depth){depth=d;die=ccd2;}
  d=plate(ro,inv,ioDie,pose.z,pose.z+sizes.z);
  if(d<depth){depth=d;die=ioDie;}
  if(depth<t){id=2.0;t=depth;}

  // Bound the capacitor search to the quadrant crossed by the ray.
  vec3 board=ro-vec3(0,pose.y,0);
  float yCap=caps.w*.5;
  vec3 capCenter=vec3(0), capSize=vec3(0);
  float nearCap=plate(board,inv,vec4(0,0,heights.zz),0.0,caps.w);
  if(nearCap<t){
    vec2 s=sign((board+rd*nearCap).xz);
    for(int i=0;i<3;i++){
      float along=caps.y+float(i)*caps.z;
      vec3 center=vec3(s.x*caps.x,yCap,s.y*along);
      vec3 radius=vec3(sizes.x,yCap,sizes.y);
      float k=slab(board,inv,center,radius);
      if(k<t){id=3.0;t=k;capCenter=center;capSize=radius;}
      center=vec3(s.x*along,yCap,s.y*caps.x);
      radius=radius.zyx;
      k=slab(board,inv,center,radius);
      if(k<t){id=3.0;t=k;capCenter=center;capSize=radius;}
    }
  }
  if(t>=farAway) return vec4(0);
  vec3 p=ro+rd*t;
  vec3 eye=normalize(-rd);
  vec3 rgb=vec3(0);
  float feather=sizes.w;
  if(id<.5){
    vec3 q=p-vec3(0,pose.x,0);
    vec3 n=metalNormal(q);
    vec3 reflection=studio(n,eye,q,nickel.a);
    if(refined>.5){
      rgb=brushedNickel(q,n,eye,reflection,feather);
    }else{
      float grain=noise2(floor(q.xz*vec2(5,325)))-.5;
      rgb=sqrt(nickel.rgb)*reflection+grain*.035+.095;
    }
    if(n.y>.9){
      vec2 uv=q.xz/4.5+.5;
      vec2 center=vec2(uv.x,uv.y*.5);
      vec2 dx=vec2(.12*feather,0);
      vec2 dy=vec2(0,.086*feather);
      float mark=.25*(texture(atlas,center+dx+dy).a+texture(atlas,center+dx-dy).a+
        texture(atlas,center-dx+dy).a+texture(atlas,center-dx-dy).a);
      if(refined>.5){
        // Keep the etch dark even when the reflected light crosses the type.
        mark=smoothstep(.08,.86,mark);
        rgb=mix(rgb,vec3(.10,.135,.175)+.075*reflection,mark);
      }else{
        rgb=mix(rgb,vec3(.12,.16,.21)+.10*reflection,mark);
      }
    }
  } else if(id<1.5){
    vec3 q=p-vec3(0,pose.y-heights.w*.5,0);
    vec3 n=boxNormal(q,vec3(heights.z,heights.w*.5,heights.z),.022);
    rgb=sqrt(maskInk.rgb)*(.74+.23*abs(n.y)+.12*n.x);
    vec2 uv=q.xz/(2.0*heights.z)+.5;
    if(n.y>.8){
      vec4 layer=texture(atlas,vec2(uv.x,.5+uv.y*.5));
      rgb=mix(rgb,layer.rgb,layer.a);
      if(refined>.5){
        rgb=carrier(rgb,q.xz,feather);
      }else{
        float ao=1.0-smoothstep(-.05,.16,outline(q.xz));
        rgb*=1.0-.5*ao*(1.0-smoothstep(0.0,.68,pose.x-pose.y));
      }
    }else if(n.y<-.8){
      vec2 cell=abs(fract(q.xz/.183+.5)-.5)*.183;
      float dist=length(max(vec2(0),cell-.045))-.025;
      float pad=1.0-smoothstep(-feather,feather,dist);
      float extent=max(abs(q.x),abs(q.z));
      if(refined>.5){
        // Round, separately seated lands with a clear center. Schematic pitch.
        vec2 land=fract(q.xz/.10+.5)-.5;
        float radius=length(land);
        float aa=min(.15,feather*10.);
        vec2 index=abs(floor(q.xz/.10+.5));
        if(max(index.x,index.y)<=21. && (index.x>=6. || index.y>=5.)){
          float field=1.-smoothstep(.37-aa,.37+aa,radius);
          vec3 gold=vec3(1.,.73,.30)*(.47+.67*studio(n,eye,q,.32));
          gold+=.11*dot(land,vec2(cos(pose.w),sin(pose.w)));
          rgb=mix(rgb,gold,field);
        }
      }else if(extent>.47 && extent<2.1){
        rgb=mix(rgb,vec3(1.0,.77,.34)*(.51+.83*studio(n,eye,q,.29)),pad);
      }
    }else{
      if(refined>.5){
        float seam=abs(abs(q.y)-.064);
        rgb=mix(rgb*.6,vec3(.43,.32,.19),.62*(1.-smoothstep(.003,.009+feather,seam)));
      }else{
        rgb*=.72+.09*sin(q.y*190.0);
      }
    }
  }else if(id<2.5){
    vec3 q=p-vec3(die.x,pose.z+sizes.z*.5,die.y);
    vec3 n=boxNormal(q,vec3(die.z,sizes.z*.5,die.w),.018);
    rgb=sqrt(silicon.rgb)*studio(n,eye,q,silicon.a);
    if(n.y>.7 && refined>.5){
      rgb=etchedDie(q,eye,die,rgb,feather);
    }else if(n.y>.7){
      vec2 uv=q.xz/die.zw;
      vec2 lines=abs(fract(uv*vec2(6,4))-.5);
      float track=smoothstep(.43,.5,max(lines.x,lines.y));
      rgb+=.13+.11*cos(vec3(.5,2,4)+3.*uv.x+pose.w)+track*vec3(.28,.24,.13);
      rgb+=.022*sin(140.*uv.y);
    }
  }else{
    vec3 q=board+rd*t-capCenter;
    vec3 n=boxNormal(q,capSize,.014);
    if(refined>.5){
      float along=abs(capSize.x>capSize.z ? q.x : q.z);
      float contact=smoothstep(.094-feather,.094+feather,along);
      float foot=1.-smoothstep(-yCap,yCap*.25,q.y);
      vec3 terminal=mix(vec3(.99,.87,.64),vec3(.79,.8,.8),foot)*studio(n,eye,p,.29);
      vec3 body=sqrt(ceramic.rgb)*(.69+.27*n.y);
      rgb=mix(body,terminal,contact)*(1.-.25*foot);
    }else{
      float end=max(abs(q.x),abs(q.z));
      float contact=smoothstep(.082,.096,end);
      rgb=mix(sqrt(ceramic.rgb)*.85,vec3(1.0,.87,.6)*studio(n,eye,q,.32),contact);
    }
  }
  return vec4(clamp(rgb,0.0,1.0),1.0);
}

void main(){
  // Two subpixel rays soften the stepped silhouette at browser scale.
  vec2 pixel=FlutterFragCoord().xy;
  vec2 offset=vec2(.24,-.24)*pixelSize;
  fragColor=(shade(pixel-offset)+shade(pixel+offset))*.5;
}
