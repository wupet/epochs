shader_type spatial;
// Cel shading for the character and the arena. The light bands are in toon_light.gdshaderinc.
render_mode specular_disabled;

#include "res://look/toon_light.gdshaderinc"
#include "res://look/dither_fade.gdshaderinc"

uniform vec3 base_color : source_color = vec3(1.0);
uniform sampler2D albedo_texture : source_color, hint_default_white, filter_linear_mipmap_anisotropic;

group_uniforms flatten;
// Pulls texture colours that are close to `flat_color` into that one colour. Colours further away,
// like dark cloth, lips and eye sockets, stay as they are.
uniform float flatten : hint_range(0.0, 1.0) = 0.0;
uniform vec3 flat_color : source_color = vec3(0.7, 0.5, 0.35);
uniform float flat_reach : hint_range(0.0, 1.0) = 0.2;
group_uniforms;

void fragment() {
	apply_fade(FRAGCOORD.xy, IN_SHADOW_PASS);
	vec3 colour = texture(albedo_texture, UV).rgb;
	float near_flat = 1.0 - smoothstep(flat_reach * 0.6, flat_reach, distance(colour, flat_color));
	colour = mix(colour, flat_color, near_flat * flatten);
	ALBEDO = colour * base_color;
	ROUGHNESS = 1.0;
}
