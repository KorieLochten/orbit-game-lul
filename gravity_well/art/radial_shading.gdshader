shader_type canvas_item;

// Point of this is to have one parameter that decides the size of the planet
// And one parameter that has the color ramp.
// So that we can have planet colors of any color using a bunch of preset ramps.

// The center and glow origin uniforms are just to help find the right values to get the one on the right

// The final controls that are editable should probably just be color_ramp and planet_size




const vec2 glow_origin = vec2(-0.085, -0.155);


uniform float planet_size = 0.5;

uniform sampler2D color_ramp: source_color, repeat_disable;
const float glow_falloff = 0.475;

void fragment() {
	vec2 pos = UV - vec2(0.5);
	
	float mask = 1.0 - smoothstep(
		planet_size - 0.005, planet_size, length(pos)
	);
	
	vec2 origin = glow_origin * planet_size;
	float offset_dist = length(pos-origin) / planet_size;
	
	float gradient = pow(
		clamp(1.0 - offset_dist, 0.0, 1.0),
		glow_falloff
	);
	

	
	vec4 final_color = texture(color_ramp, vec2(gradient));
	
	COLOR.rgb = final_color.rgb;
	COLOR.a *= mask;
	
	
	// Called for every pixel the material is visible on.
}
