shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, depth_draw_opaque, cull_disabled;

uniform sampler2D water_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform float uv_scale = 0.06;
uniform float wave_speed = 0.035;
uniform float wave_strength = 0.55;
uniform vec3 deep_color : source_color = vec3(0.055, 0.145, 0.255);
uniform vec3 shallow_color : source_color = vec3(0.165, 0.395, 0.520);
uniform float fresnel_strength = 0.42;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float time = TIME * wave_speed;

	// Zwei gegenlaeufig laufende Wellenlagen erzeugen die Brandung
	vec2 uv_a = world_position.xz * uv_scale + vec2(time, time * 0.62);
	vec2 uv_b = world_position.xz * uv_scale * 1.9 - vec2(time * 0.85, time * 0.41);
	vec3 wave_a = texture(water_texture, uv_a).rgb;
	vec3 wave_b = texture(detail_texture, uv_b).rgb;

	float crest = wave_a.r * 0.65 + wave_b.r * 0.35;
	float foam = smoothstep(0.62, 0.98, crest);

	vec3 color = mix(deep_color, shallow_color, clamp(crest * 1.15, 0.0, 1.0));
	color = mix(color, vec3(0.92, 0.96, 0.98), foam * 0.55);

	// Wellennormalen aus den Texturgradienten
	float h_x = dFdx(crest) * 60.0;
	float h_z = dFdy(crest) * 60.0;
	vec3 normal = normalize(vec3(-h_x * wave_strength, 1.0, -h_z * wave_strength));

	float view_dot = clamp(dot(normalize(VIEW), normal), 0.0, 1.0);
	float fresnel = pow(1.0 - view_dot, 3.0) * fresnel_strength;

	ALBEDO = color;
	NORMAL = normal;
	ROUGHNESS = mix(0.06, 0.42, foam);
	METALLIC = 0.15;
	SPECULAR = 0.75;
	RIM = 0.35;
	RIM_TINT = 0.6;
	ALPHA = 0.88;
}
