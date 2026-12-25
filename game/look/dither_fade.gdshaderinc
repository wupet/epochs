// Fades a mesh out by leaving out pixels in a fixed 4 x 4 screen pattern: 0 is solid, 1 is gone.
// Set it per mesh with set_instance_shader_parameter("fade", ...). Every pass of the mesh reads the
// same value and leaves out the same pixels, so an outline never shows through the holes in its body.

instance uniform float fade : hint_range(0.0, 1.0) = 0.0;

const float DITHER_PATTERN[16] = {
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0
};

// Call it from fragment(). The shadow stays whole: pass IN_SHADOW_PASS as `in_shadow_pass`.
void apply_fade(vec2 pixel, bool in_shadow_pass) {
	ivec2 cell = ivec2(pixel) % 4;
	float threshold = (DITHER_PATTERN[cell.y * 4 + cell.x] + 0.5) / 16.0;
	if (!in_shadow_pass && threshold < fade) {
		discard;
	}
}
