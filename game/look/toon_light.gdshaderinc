// The light for everything in the toon look: three flat bands (lit, mid, shadow) with no highlight.
// A cast shadow drops a surface straight to the shadow band, so it never darkens one twice.
// The scene's ambient light is added on top by Godot, and keeps the shadow band readable.

group_uniforms bands;
// How squarely a surface must face the light (0 is edge-on, 1 is head-on) to leave each band.
uniform float mid_edge : hint_range(-1.0, 1.0) = 0.05;
uniform float lit_edge : hint_range(-1.0, 1.0) = 0.45;
uniform float band_softness : hint_range(0.001, 0.5) = 0.015;
// The same for the edge of a cast shadow. Its blur is speckled, so it needs a little more.
uniform float shadow_softness : hint_range(0.001, 0.5) = 0.25;
// How much of the light the mid band gets. The lit band gets all of it.
uniform float mid_light : hint_range(0.0, 1.0) = 0.5;
// Added in the shadow band only, so shadows lean cool instead of grey.
uniform vec3 shadow_tint : source_color = vec3(0.10, 0.12, 0.30);
group_uniforms;

void light() {
	float facing = dot(NORMAL, LIGHT);
	float reached = smoothstep(0.5 - shadow_softness, 0.5 + shadow_softness, ATTENUATION);
	float mid = smoothstep(mid_edge - band_softness, mid_edge + band_softness, facing) * reached;
	float lit = smoothstep(lit_edge - band_softness, lit_edge + band_softness, facing) * reached;
	vec3 band = vec3(mix(mid * mid_light, 1.0, lit));
	if (LIGHT_IS_DIRECTIONAL) {
		band += shadow_tint * (1.0 - mid);
	}
	DIFFUSE_LIGHT += band * LIGHT_COLOR / PI;
}
