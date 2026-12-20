shader_type canvas_item;
render_mode unshaded;

uniform vec4 ink_color : source_color = vec4(0.3, 0.7, 1.0, 1.0);

void fragment() {
	vec4 source = texture(TEXTURE, UV);
	float ink = 1.0 - max(max(source.r, source.g), source.b);
	COLOR = vec4(ink_color.rgb, ink_color.a * ink * source.a);
}
