// PS1-style spatial shader for Godot 4.x
// - vertex snapping to a low-res grid (the "wobble")
// - affine (non-perspective-correct) texture mapping (the "warp")
// - nearest-neighbour texture sampling
// - per-vertex (Gouraud) lighting
// - colour banding
shader_type spatial;
render_mode cull_back, depth_draw_opaque, vertex_lighting, specular_disabled, diffuse_lambert;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);

// Grid the vertices snap to. 320x240 is the classic look; lower = wobblier.
uniform vec2 snap_resolution = vec2(320.0, 240.0);
// 1.0 = full PS1 affine warping, 0.0 = normal perspective-correct textures.
uniform float affine_amount : hint_range(0.0, 1.0) = 1.0;
// Colour levels per channel (32 ~ 15-bit colour). Set to 64 to effectively disable.
uniform float color_levels : hint_range(2.0, 64.0) = 32.0;

varying vec2 affine_uv;
varying float clip_w;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec2 ndc = clip.xy / clip.w;
	vec2 grid = snap_resolution * 0.5;
	ndc = floor(ndc * grid + 0.5) / grid;
	POSITION = vec4(ndc * clip.w, clip.z, clip.w);

	// Trick: interpolate UV*w and w separately, divide in fragment -> affine UVs.
	clip_w = clip.w;
	affine_uv = UV * clip.w;
}

void fragment() {
	vec2 uv = mix(UV, affine_uv / clip_w, affine_amount);
	vec3 c = texture(albedo_tex, uv).rgb * tint.rgb;
	c = floor(c * color_levels + 0.5) / color_levels;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}
