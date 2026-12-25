shader_type spatial;
// An outline: the mesh again, a little bigger, showing only its far side. Use it as a material's
// next pass.
render_mode unshaded, cull_front, shadows_disabled;

#include "res://look/dither_fade.gdshaderinc"

uniform vec3 outline_color : source_color = vec3(0.06, 0.05, 0.09);
// Line width in pixels in a 900-pixel-high window. It covers the same share of any window.
uniform float thickness : hint_range(0.0, 10.0) = 2.5;
// The widest the line gets in the world, in metres, so distant things don't turn into blobs.
uniform float max_width : hint_range(0.0, 0.5) = 0.02;
// Moves the outline away from the camera by this many line widths, so small hollows like the mouth
// and nostrils don't fill with line at a distance. The line around the shape stays.
uniform float push_back : hint_range(0.0, 5.0) = 0.0;
// For box meshes centred on their own origin. Pushing a box out along its normals pulls its faces
// apart at the corners. This pushes each corner straight out from the centre instead.
uniform bool box = false;

void vertex() {
	float distance_away = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
	// abs() because Godot's projection is upside down on Vulkan.
	float metres_per_pixel = 2.0 * max(distance_away, 0.0) / (abs(PROJECTION_MATRIX[1][1]) * 900.0);
	float width = min(thickness * metres_per_pixel, max_width);
	VERTEX += (box ? sign(VERTEX) : NORMAL) * width;
	vec3 camera = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	VERTEX += normalize(VERTEX - camera) * push_back * width;
}

void fragment() {
	// The line is part of the drawing, not the object: it casts no shadow.
	if (IN_SHADOW_PASS) {
		discard;
	}
	apply_fade(FRAGCOORD.xy, false);
	ALBEDO = outline_color;
}
