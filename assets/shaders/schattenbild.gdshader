shader_type spatial;
// Umriss eines Naturobjekts aus Sicht der Sonne. Zeichnet nur den Schatten: zwei Dreiecke statt aller Blaetter
// (view/nature_batch.gd). Beim Schattenzeichnen ist VIEW_MATRIX die Sicht der Sonne, die Flaeche steht also quer zum Licht.
render_mode unshaded, cull_disabled, skip_vertex_transform;

uniform sampler2D outline : filter_linear_mipmap, repeat_disable;
uniform float middle = 1.0;
uniform float reach = 1.0;
// So weit hinter der Mitte steht die Flaeche, als Anteil der Groesse: was davor liegt, bleibt hell
uniform float back = 0.0;

void vertex() {
	vec3 center = (MODEL_MATRIX * vec4(0.0, middle, 0.0, 1.0)).xyz;
	float size = length(MODEL_MATRIX[1].xyz) * reach;
	VERTEX = (VIEW_MATRIX * vec4(center, 1.0)).xyz + vec3(VERTEX.xy * size, -back * size);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	if (texture(outline, UV).a < 0.4) {
		discard;
	}
	ALBEDO = vec3(0.0);
}
