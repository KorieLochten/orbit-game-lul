shader_type canvas_item;

// Point of this is to have one parameter that decides the size of the planet
// And one parameter that has the color ramp.
// So that we can have planet colors of any color using a bunch of preset ramps.

// The center and glow origin uniforms are just to help find the right values to get the one on the right

// The final controls that are editable should probably just be color_ramp and planet_size



uniform vec2 center = vec2(0.5);

uniform vec2 glow_origin = vec2(0.5);

uniform float planet_size = 0.5;

uniform sampler2D color_ramp: source_color, repeat_disable;


void fragment() {
	
	
	
	
	float clip_mask = sqrt(pow((center.x - UV.x), 2.0)+pow((center.y-UV.y), 2.0));
	if (clip_mask > planet_size) discard;
	
	float offset_dist = sqrt(pow((((planet_size + glow_origin.x)) - UV.x), 2.0)+pow(((planet_size+glow_origin.y)-UV.y), 2.0));
	
	
	float gradient = 1.0 - offset_dist;
	
	//COLOR = vec4(vec3(gradient), 1.0);
	
	vec4 final_color = texture(color_ramp, vec2(gradient));
	
	COLOR = final_color;
	
	
	
	// Called for every pixel the material is visible on.
}
