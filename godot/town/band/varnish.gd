# The school's windows and ceiling lights reflected along curved bells.
# Use room-space highlights, so they move when the listener leans in.
# The grain stays in the timber's own coordinates as it swings.
extends RefCounted
static var _finish: ShaderMaterial
const CODE := """
shader_type spatial;
render_mode unshaded;
varying vec3 local;
varying vec3 surface;

void vertex() {
	local = VERTEX;
	vec3 c = COLOR.rgb;
	float nickel = step(.36,c.g)*step(c.r,c.b)*step(c.b-c.r,.13);
	float brass = step(.85,c.r)*step(.56,c.g)*step(c.b,.55);
	float lacquer = step(.33,c.g)*step(c.r+.12,c.g)*step(.36,c.b);
	float timber = step(c.g+.115,c.r)*step(.51,c.r)*step(c.r,.777)*step(c.b,.32);
	surface = vec3(max(brass, nickel), lacquer, timber);
}

void fragment() {
	vec3 n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 eye = normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	vec3 r = reflect(-eye,n);
	float facing = clamp(dot(n,eye),0.,1.);
	float fresnel = pow(1.-facing,3.);
	vec3 base = pow(COLOR.rgb, vec3(2.15));
	float key = dot(n,normalize(vec3(-.43,.78,.46)));
	float light = .64 + .29*smoothstep(-.65,.54,key) + .14*smoothstep(.54,.6,key);
	vec3 diff = base * light;
	float spec = max(surface.x,surface.y*.78);
	// Satin metals pick up a dark belt along the wood paneling and
	// coloured bounce light from the rug under the instruments.
	float stripe = smoothstep(-.10,.05,r.y)-smoothstep(.10,.28,r.y);
	float lantern = smoothstep(.72,.86,r.y);
	float bar = smoothstep(.91,.985,abs(dot(r,normalize(vec3(.74,.19,.65)))));
	float rail = smoothstep(.95,.99,abs(dot(r,normalize(vec3(.02,.51,-.86)))));
	vec3 ceiling = mix(vec3(1.,.65,.47),vec3(.79,.93,1.),smoothstep(-.22,.74,r.y));
	float belt = smoothstep(.16,.23,-r.y)-smoothstep(.26,.48,-r.y);
	vec3 metal = base*(.61+.27*n.y+.256*r.y-.36*stripe-.18*belt);
	metal += mix(base,ceiling,.43)*(.69*bar+.72*rail+.50*lantern+.27*fresnel);
	metal += vec3(.042,.012,.021)*max(-r.y,0.);
	// Narrow window mullions break up broad highlights without
	// aliasing into moving lines on the small keys.
	float frame = abs(dot(r,normalize(vec3(-.72,.12,.68))));
	float window = smoothstep(.966,.995,frame) * (1.-smoothstep(.01,.09,fwidth(frame)));
	metal += (vec3(.17,.21,.26) + .16*base)*window;
	vec3 result = mix(diff,metal,spec);
	float growth = local.x*1140.+2.2*sin(local.z*30.+local.y*15.)+sin(local.x*154.);
	float grain = (sin(growth)*.064 + .035*sin(growth*2.19))* (1.-smoothstep(1.1,3.,fwidth(growth)));
	float flame = sin(local.y*248.+1.8*sin(local.x*62.))*.042;
	float bands = (1.-smoothstep(.5,2.5,fwidth(local.y*248.)))*flame;
	vec3 maple = diff*(1.+grain+bands+.051*sin(local.x*213.+2.0*sin(local.y*34.))) * vec3(1.20,1.04,.91);
	maple += vec3(1.,.69,.42)*(.21*bar+.092*lantern+.111*fresnel+.088*window);
	result = mix(result,maple,surface.z);
	result *= mix(.30,1.,smoothstep(.025,.26,facing));
	ALBEDO = result;
}
"""


static func finish() -> ShaderMaterial:
	if not _finish:
		_finish = ShaderMaterial.new()
		_finish.shader = Shader.new()
		_finish.shader.code = CODE
	return _finish
