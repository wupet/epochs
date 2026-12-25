shader_type spatial;
// Dust: the toon light bands without an outline. The blobs are see-through and fade out toward
// their edges, so a puff looks soft and never hides what is behind it.
render_mode specular_disabled, depth_draw_never;

#include "res://look/toon_light.gdshaderinc"

uniform vec3 base_color : source_color = vec3(1.0);
uniform float thickness : hint_range(0.0, 1.0) = 0.6;
// How far in from the edge a blob has its full thickness: 0 is a hard edge, 1 only in the middle.
uniform float edge_softness : hint_range(0.01, 1.0) = 0.8;

void fragment() {
	ALBEDO = base_color;
	ROUGHNESS = 1.0;
	ALPHA = thickness * smoothstep(0.0, edge_softness, dot(NORMAL, VIEW));
}
