shader_type canvas_item;
uniform vec4 ink : source_color;
uniform vec4 source_color_key : source_color;
uniform vec4 bounds;
uniform vec2 center;
uniform float pad;
uniform float tone;
uniform float replace_amount;
uniform float tolerance;
uniform float angle;
uniform float edge;
uniform float light;
uniform float pulse;
uniform float rate;
uniform float aura;
uniform float radius;
varying vec4 modulation;
void vertex(){
 modulation=COLOR;
 vec2 expansion=sign(VERTEX-center)*pad;
 VERTEX+=expansion;
 UV+=sign(UV-(bounds.xy+bounds.zw)*0.5)*pad*TEXTURE_PIXEL_SIZE;
}
void fragment(){
 vec4 base=vec4(0.);
 if(all(greaterThanEqual(UV,bounds.xy))&&all(lessThan(UV,bounds.zw))) base=texture(TEXTURE,UV);
 float wave=pulse*(0.5+0.5*sin(TIME*rate*6.2831853));
 if(base.a>0.){
  vec3 rgb=base.rgb;
  if(distance(rgb,source_color_key.rgb)<=tolerance){
   rgb=mix(rgb,ink.rgb*clamp(length(rgb)/max(length(source_color_key.rgb),0.01),0.,2.),replace_amount);
  }
  vec3 axis=vec3(0.57735027);
  rgb=rgb*cos(angle)+cross(axis,rgb)*sin(angle)+axis*dot(axis,rgb)*(1.-cos(angle));
  base.rgb=clamp(mix(rgb,ink.rgb,tone)+ink.rgb*(light*0.35+wave),vec3(0.),vec3(1.));
 }else if(pad>0.){
  float alpha=0.;
  for(int k=1;k<=12;k++){
   float d=float(k);
   if(d>pad)break;
   float coverage=0.;
   for(int i=0;i<8;i++){
    float t=float(i)*0.78539816;
    vec2 p=UV+round(vec2(cos(t),sin(t))*d)*TEXTURE_PIXEL_SIZE;
    if(all(greaterThanEqual(p,bounds.xy))&&all(lessThan(p,bounds.zw))) coverage=max(coverage,texture(TEXTURE,p).a);
   }
   float value=d<=edge?1.:max(light*max(0.,1.-d/4.),aura*max(0.,1.-d/(radius+1.)));
   alpha=max(alpha,coverage*value);
   if(alpha>=1.)break;
  }
  base=vec4(ink.rgb,alpha);
 }
 COLOR=base*modulation;
}
