shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D source : hint_screen_texture, repeat_disable, filter_linear;
uniform float strength;
uniform float softness;
uniform float blending;
uniform float sharpness;
uniform float scanlines;
uniform float density;
uniform float mask;
uniform float curvature;
uniform float bleed;
uniform float bloom;
uniform float glow;
uniform float brightness;
uniform float contrast;
uniform float saturation;
uniform float gamma_value;
uniform float vignette;
uniform float noise_amount;
uniform float aberration;
uniform float pixel_step;
vec3 read_screen(vec2 uv){
 return textureLod(source,uv,0.0).rgb;
}
void fragment(){
 vec2 uv=SCREEN_UV;
 vec3 original=read_screen(uv);
 vec2 p=uv*2.0-1.0;
 vec2 q=uv+p*dot(p,p)*curvature*0.035;
 vec2 d=SCREEN_PIXEL_SIZE*pixel_step;
 vec2 x=vec2(d.x,0.0);
 vec2 y=vec2(0.0,d.y);
 vec3 c=read_screen(q);
 vec3 h=(read_screen(q-x)+read_screen(q+x))*0.5;
 vec3 avg=h*0.5+(read_screen(q-y)+read_screen(q+y))*0.25;
 vec3 col=mix(c,avg,softness);
 col=mix(col,h,blending)+sharpness*(c-avg);
 vec3 w=vec3(0.299,0.587,0.114);
 col+=bleed*((h-vec3(dot(h,w)))-(c-vec3(dot(c,w))));
 if(aberration>0.0){
  col.r+=read_screen(q+x*aberration).r-c.r;
  col.b+=read_screen(q-x*aberration).b-c.b;
 }
 if(bloom+glow>0.0){
  vec3 wide=(read_screen(q+2.0*(x+y))+read_screen(q-2.0*(x+y))+read_screen(q+2.0*(x-y))+read_screen(q-2.0*(x-y)))*0.25;
  col+=bloom*max(wide-0.46,vec3(0.0))+glow*avg*avg;
 }
 col=mix(vec3(dot(w,col)),col,saturation);
 col=pow(max(((col-0.5)*contrast+0.5)*brightness,vec3(0.0)),vec3(1.0/gamma_value));
 float line=0.5+0.5*cos(6.2831853*(FRAGCOORD.y-0.5)*density);
 col*=1.0-scanlines*line;
 float idx=mod(floor(FRAGCOORD.x),3.0);
 col*=1.0-mask*step(vec3(0.5),abs(vec3(0.0,1.0,2.0)-idx));
 col*=1.0-vignette*0.5*dot(p,p);
 if(noise_amount>0.0){
  vec3 seed=fract(vec3(floor(FRAGCOORD.xy),floor(TIME*30.0))*0.1031);
  seed+=dot(seed,seed.yzx+33.33);
  col+=(fract((seed.x+seed.y)*seed.z)-0.5)*noise_amount;
 }
 if(any(lessThan(q,vec2(0.0)))||any(greaterThan(q,vec2(1.0))))col=vec3(0.0);
 COLOR=vec4(mix(original,clamp(col,vec3(0.0),vec3(1.0)),strength),1.0);
}
