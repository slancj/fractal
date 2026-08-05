shader_type canvas_item;

uniform vec4 vignette_color : source_color = vec4(0.02, 0.01, 0.04, 1.0);
uniform float outer_radius : hint_range(0.0, 2.0) = 0.85;
uniform float inner_radius : hint_range(0.0, 2.0) = 0.35;
uniform float opacity : hint_range(0.0, 1.0) = 0.45;

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float dist = length(uv);
	float vignette = smoothstep(inner_radius, outer_radius, dist);
	COLOR = vec4(vignette_color.rgb, vignette * opacity);
}
