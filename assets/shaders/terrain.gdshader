shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grass_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D patch_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform float uv_scale = 0.20;
uniform float sea_level = 0.0;

varying vec3 world_position;
varying vec3 world_normal;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

// Weiches Rauschen ohne sichtbare Kaestchen
float soft_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

float cloud(vec2 p) {
	return soft_noise(p) * 0.55 + soft_noise(p * 2.13 + 17.0) * 0.3 + soft_noise(p * 4.7 + 41.0) * 0.15;
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Vertexdaten: R = Festlandanteil, G = Hangneigung, B = Feuchte
	float inland = COLOR.r;
	float slope = COLOR.g;
	float moisture = COLOR.b;
	float height = world_position.y - sea_level;

	vec2 uv = world_position.xz * uv_scale;
	vec2 turned_uv = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * uv * 0.37;

	// Jede Textur in zwei Groessen mischen, damit sich nichts sichtbar wiederholt
	vec3 grass = mix(texture(grass_texture, uv).rgb, texture(grass_texture, turned_uv).rgb, 0.4);
	vec3 meadow = mix(texture(detail_texture, uv * 1.2).rgb, texture(detail_texture, turned_uv * 1.3).rgb, 0.4);
	vec3 earth = texture(patch_texture, uv * 0.8).rgb;
	// Halme und Steinchen deutlicher zeichnen: Abstand zur mittleren Farbe verstaerken
	grass += (texture(grass_texture, uv).rgb - textureLod(grass_texture, uv, 6.0).rgb) * 0.9;
	meadow += (texture(detail_texture, uv * 1.2).rgb - textureLod(detail_texture, uv * 1.2, 6.0).rgb) * 0.9;
	earth += (earth - textureLod(patch_texture, uv * 0.8, 6.0).rgb) * 0.5;
	vec3 rock = texture(rock_texture, uv * 0.85).rgb;
	vec3 sand = texture(sand_texture, uv * 0.92).rgb;

	// Untergrund: Gras, trockene Wiese und lichte Stellen mit Erde und Steinen in grossen, unregelmaessigen Flecken
	float dry = clamp(1.0 - moisture, 0.0, 1.0);
	float wide = cloud(world_position.xz * 0.045);
	float close_up = cloud(world_position.xz * 0.19 + 7.0);
	vec3 color = mix(grass, meadow, smoothstep(0.38, 0.62, wide + (dry - 0.5) * 0.25));
	float bare = smoothstep(0.50, 0.64, close_up * 0.6 + wide * 0.4 + (dry - 0.5) * 0.16);
	color = mix(color, earth, bare * 0.85);

	// Gedeckte, natuerliche Farben mit sanften Helligkeitsunterschieden
	color = mix(vec3(dot(color, vec3(0.3, 0.59, 0.11))), color, 0.8);
	color *= vec3(0.88, 0.76, 0.64) * (0.68 + 0.62 * cloud(world_position.xz * 0.09 + 23.0));

	// Dunklere Grasbueschel, auf Erde schwaecher
	color *= 1.0 - 0.15 * smoothstep(0.36, 0.78, cloud(world_position.xz * 1.3 + 61.0)) * (1.0 - 0.7 * bare);

	// Fels an steilen Hängen
	float rock_mix = smoothstep(0.22, 0.60, slope);
	color = mix(color, rock, rock_mix);

	// Strand nur unmittelbar an der Küste
	float sand_mix = (1.0 - smoothstep(0.0, 0.16, inland)) * (1.0 - smoothstep(0.25, 0.55, slope));
	color = mix(color, sand, clamp(sand_mix, 0.0, 1.0) * 0.95);

	// Unterwassergrund dunkler
	float underwater = clamp(-inland * 6.0, 0.0, 1.0);
	color = mix(color, color * vec3(0.35, 0.45, 0.55), underwater);

	ALBEDO = color;
	ROUGHNESS = 0.96;
	SPECULAR = 0.03;
}
