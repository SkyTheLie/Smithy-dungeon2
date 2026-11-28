// The fire glow of the hoard dragon (DragonHoard): the glowing line of its belly and throat as
// its own picture, added on top of the dragon. `reveal` (0..1) lets it climb from `bottom` to `top`
// (UV.y, 1 = bottom of the picture): belly first, then chest, throat, mouth. `strength` = how
// bright; a wave runs up the line. Billboard around Y like the enemy pictures.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

uniform sampler2D glow_texture : source_color, filter_nearest;
uniform float reveal : hint_range(0.0, 1.0) = 1.0;
uniform float strength = 1.0;
uniform float bottom = 0.75;
uniform float top = 0.33;
uniform float time_offset = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
		vec4(0.0, 1.0, 0.0, 0.0),
		vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
		MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec4 glow = texture(glow_texture, UV);
	// How far up the line this pixel is (0 = belly, 1 = mouth).
	float along = clamp((bottom - UV.y) / max(0.001, bottom - top), 0.0, 1.0);
	float shown = smoothstep(along - 0.08, along, reveal * 1.08);
	float wave = 0.75 + 0.25 * sin((TIME + time_offset) * 6.0 - along * 9.0);
	ALBEDO = glow.rgb * strength * wave;
	ALPHA = glow.a * shown;
}
