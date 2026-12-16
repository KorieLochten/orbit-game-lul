shader_type canvas_item;

uniform vec3[5] mask: source_color;

uniform sampler2D color_ramp: source_color, repeat_disable;

uniform float threshold: hint_range(0.001, 0.2) = 0.01;
void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 result = tex.rgb;
	
	for (int i = 0; i < 5; ++i){
		float dist = distance(tex.rgb, mask[i]);
		float is_match = step(dist, threshold);
		float grad_u = (float(i) + 0.5)/5.0;
		vec3 target_color = texture(color_ramp, vec2(grad_u, 0.5)).rgb;
		
		result = mix(result, target_color, is_match);
	}
	
	COLOR = vec4(result, tex.a);
	// Called for every pixel the material is visible on.
}
