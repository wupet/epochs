shader_type spatial;
// Plain floor with a 1 m grid (and a stronger line every 5 m) to help judge speed and distance.
// Lit in the same three bands as everything else.
render_mode specular_disabled;

#include "res://look/toon_light.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.46, 0.47, 0.49);
uniform vec3 line_color : source_color = vec3(0.34, 0.35, 0.37);
uniform vec3 major_line_color : source_color = vec3(0.27, 0.28, 0.30);
uniform float line_width : hint_range(0.005, 0.2) = 0.03;
uniform float major_every : hint_range(2.0, 20.0) = 5.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// 1.0 on a grid line, 0.0 between lines, softened by the pixel footprint.
float grid_line(vec2 coord, float width) {
	vec2 cell = coord - floor(coord) ;
	vec2 distance_to_line = min(cell, 1.0 - cell);
	vec2 footprint = fwidth(coord);
	vec2 line = 1.0 - smoothstep(vec2(width), vec2(width) + footprint, distance_to_line);
	return max(line.x, line.y);
}

void fragment() {
	vec2 xz = world_pos.xz;
	float minor = grid_line(xz, line_width);
	float major = grid_line(xz / major_every, line_width / major_every * 1.8);
	vec3 colour = mix(base_color, line_color, minor);
	colour = mix(colour, major_line_color, major);
	ALBEDO = colour;
	ROUGHNESS = 1.0;
}
