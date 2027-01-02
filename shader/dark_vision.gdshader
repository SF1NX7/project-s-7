shader_type canvas_item;
render_mode unshaded;
uniform vec4 fog : source_color;
uniform float softness;
uniform int count;
uniform vec4 circles[32];
uniform sampler2D limits : filter_nearest, repeat_disable;
uniform bool walls;
uniform vec4 basis;
uniform vec2 origin;
void fragment(){
 vec2 world=origin+basis.xy*SCREEN_UV.x+basis.zw*SCREEN_UV.y;
 float seen=0.0;
 for(int i=0;i<32;i++){
  if(i>=count) break;
  vec4 c=circles[i];
  vec2 delta=world-c.xy;
  float d=length(delta);
  if(d>=c.z) continue;
  float amount=1.0-smoothstep(c.z*(1.0-softness),c.z,d);
  if(walls && d>0.1){
   float angle=fract(atan(delta.y,delta.x)/6.28318530718+1.0);
   float limit=textureLod(limits,vec2(angle,(float(i)+0.5)/32.0),0.0).r;
   amount*=1.0-smoothstep(limit-4.0,limit,d);
  }
  seen=max(seen,amount*c.w);
  if(seen>=1.0) break;
 }
 COLOR=vec4(fog.rgb,fog.a*(1.0-seen));
}
