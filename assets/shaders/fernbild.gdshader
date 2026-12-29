shader_type spatial;
// Fernbild eines Naturobjekts: steht immer zur Kamera, Licht und Schatten sind schon im Bild (view/nature_batch.gd)
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_disable;
uniform float middle = 1.0;
uniform float reach = 1.0;

void vertex() {
	vec3 center = (MODEL_MATRIX * vec4(0.0, middle, 0.0, 1.0)).xyz;
	float size = length(MODEL_MATRIX[1].xyz) * reach;
	vec3 seen = (VIEW_MATRIX * vec4(center, 1.0)).xyz + vec3(VERTEX.xy * size, 0.0);
	POSITION = PROJECTION_MATRIX * vec4(seen, 1.0);
}

void fragment() {
	vec4 color = texture(picture, UV);
	if (color.a < 0.4) {
		discard;
	}
	ALBEDO = color.rgb;
}
