shader_type canvas_item;
render_mode unshaded;

uniform vec4 arrow_color : source_color = vec4(0.3, 0.7, 1.0, 1.0);

void fragment() {
	float arrow_alpha = texture(TEXTURE, UV).a;
	COLOR = vec4(arrow_color.rgb, arrow_color.a * arrow_alpha);
}
