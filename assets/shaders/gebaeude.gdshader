shader_type spatial;
// Gebaeude mit den Farbtoenen ihres Volkes (data/civ_tones.json, model_visual.gd). Die Texturtafel hat 4 x 6 Felder;
// jedes Dreieck liegt ganz in einem Feld, deshalb reicht die Rechnung je Eckpunkt.
render_mode specular_disabled;

uniform sampler2D board : source_color, filter_linear_mipmap, repeat_enable;
// Je Feld: Farbe geteilt durch die Bezugshelligkeit, Staerke
uniform vec4 tones[24];

varying flat vec4 tone;
varying flat vec3 paint;

void vertex() {
	int field = clamp(int(floor(UV.y * 6.0)), 0, 5) * 4 + clamp(int(floor(UV.x * 4.0)), 0, 3);
	tone = tones[field];
	paint = COLOR.rgb;
	if (field == 3) {
		// Putz: Wasser und Leuchtstreifen (blau) sowie Erdboden (dunkel) behalten ihre Farbe
		float top = max(paint.r, max(paint.g, paint.b));
		tone.a *= (1.0 - smoothstep(0.03, 0.12, paint.b - paint.r)) * smoothstep(0.35, 0.5, top);
		// Helle Waende folgen dem Volk staerker als der Grundfarbe des Modells
		paint = mix(paint, vec3(dot(paint, vec3(0.2126, 0.7152, 0.0722))), tone.a * 0.6);
	}
}

void fragment() {
	vec3 plain = texture(board, UV).rgb;
	float light = dot(plain, vec3(0.2126, 0.7152, 0.0722));
	ALBEDO = mix(plain, tone.rgb * light, tone.a) * paint;
	ROUGHNESS = 0.92;
}
