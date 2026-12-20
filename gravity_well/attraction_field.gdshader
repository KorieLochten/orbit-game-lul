shader_type canvas_item;
render_mode unshaded;

uniform vec4 field_color : source_color = vec4(0.3, 0.7, 1.0, 0.18);
uniform bool radial = false;

void fragment() {
	float distance_fraction;
	if (radial) {
		distance_fraction = length(UV * 2.0 - vec2(1.0));
	} else {
		distance_fraction = abs(UV.y * 2.0 - 1.0);
	}
	float weight = clamp(1.0 - distance_fraction, 0.0, 1.0);
	float influence = weight * weight * (3.0 - 2.0 * weight);
	float rim = smoothstep(0.84, 0.94, distance_fraction)
		* (1.0 - smoothstep(0.97, 1.0, distance_fraction));
	COLOR = vec4(field_color.rgb, field_color.a * clamp(influence + 0.35 * rim, 0.0, 1.0));
}
