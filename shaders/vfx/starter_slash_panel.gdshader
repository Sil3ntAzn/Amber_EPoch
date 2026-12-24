shader_type canvas_item;

// B2W2-Style Diagonal Elemental Spotlight Panel Shader
// Renders a crisp angled parallelogram with:
//  - Deep-to-bright diagonal elemental gradient (Fire Crimson-Amber / Water Navy-Cyan / Grass Emerald-Moss)
//  - Crisp angled pixel halftone / diagonal scanline weave
//  - Rotating elemental crest watermark centered behind the starter sprite
//  - Beveled metallic bronze/gold flanking borders with animated light-sheen sweep!

uniform vec4 col_dark : source_color = vec4(0.22, 0.04, 0.05, 1.0);
uniform vec4 col_mid : source_color = vec4(0.66, 0.16, 0.08, 1.0);
uniform vec4 col_bright : source_color = vec4(0.95, 0.50, 0.14, 1.0);
uniform vec4 col_trim : source_color = vec4(1.0, 0.88, 0.52, 1.0);
uniform vec4 col_bronze : source_color = vec4(0.55, 0.38, 0.22, 1.0);

uniform sampler2D crest_tex : source_color, filter_nearest;
uniform float has_crest = 1.0;

uniform float view_w = 384.0;
uniform float view_h = 240.0;
uniform float top_y = 19.0;
uniform float bot_y = 219.0;
uniform float left_base = 70.0;
uniform float right_base = 314.0;
uniform float slant_px = 44.0;
uniform float shift_px = 0.0;
uniform float time_sec = 0.0;

void fragment() {
	vec2 px = UV * vec2(view_w, view_h);
	if (px.y < top_y || px.y > bot_y) {
		discard;
	}

	float v = (px.y - top_y) / max(1.0, bot_y - top_y); // 0 at top -> 1 at bottom
	float x_off = mix(slant_px, -slant_px, v) + shift_px;
	float x_l = left_base + x_off;
	float x_r = right_base + x_off;

	// Signed pixel distances to left & right beveled borders
	float dl = px.x - x_l;
	float dr = x_r - px.x;

	// Outer dark-basalt framing rim + 5px beveled metallic bronze/gold bar on each diagonal flank
	if (dl < -4.5 || dr < -4.5) {
		discard;
	}

	float edge_d = min(dl, dr);

	// Diagonal beveled gold trim bars with animated specular sheen sweep!
	if (edge_d < 1.8) {
		// Animated bright metallic sheen travelling down the diagonal rails
		float sheen_pos = fract(time_sec * 0.72) * 1.55 - 0.28;
		float sheen = exp(-pow(v - sheen_pos, 2.0) * 58.0);
		vec3 bar_col = col_bronze.rgb * 0.45;
		if (edge_d < -3.4) {
			bar_col = vec3(0.05, 0.04, 0.06); // crisp 1px outer obsidian ink outline
		} else if (edge_d < -1.8) {
			bar_col = col_bronze.rgb * 0.85; // aged bronze bevel outer face
		} else if (edge_d < -0.2) {
			bar_col = mix(col_bronze.rgb * 1.35, col_trim.rgb, 0.65); // gleaming gold crest ridge
		} else if (edge_d < 0.9) {
			bar_col = col_trim.rgb; // razor-sharp bright inner highlight
		} else {
			bar_col = col_bronze.rgb * 0.55; // inner recess shadow groove
		}
		bar_col += vec3(0.45, 0.42, 0.30) * sheen;
		COLOR = vec4(bar_col, 1.0);
	} else {
		// Inside the angled elemental spotlight panel!
		float u_panel = clamp((px.x - x_l) / max(1.0, x_r - x_l), 0.0, 1.0);
		// Diagonal gradient flowing along the panel's dramatic slant + subtle radial center spotlight
		float diag_t = clamp(u_panel * 0.58 + (1.0 - v) * 0.52, 0.0, 1.0);
		vec3 grad_col = mix(col_dark.rgb, col_mid.rgb, smoothstep(0.0, 0.55, diag_t));
		grad_col = mix(grad_col, col_bright.rgb, smoothstep(0.45, 1.0, diag_t));

		// Warm luminous spotlight burst centered right behind the starter sprite
		vec2 center_px = vec2((x_l + x_r) * 0.5, mix(top_y, bot_y, 0.54));
		float cdist = length((px - center_px) / vec2(96.0, 74.0));
		float spot = exp(-cdist * cdist * 2.2);
		grad_col = mix(grad_col, col_bright.rgb * 1.18 + vec3(0.10), spot * 0.36);

		// Crisp angled pixel halftone / diagonal scanline texture (zero blur!)
		float ix = floor(px.x);
		float iy = floor(px.y);
		float diag_stripe = mod(ix + iy * 1.5, 6.0);
		if (diag_stripe < 1.0) {
			grad_col *= 0.90;
		} else if (mod(ix, 4.0) < 1.0 && mod(iy, 4.0) < 1.0 && diag_t < 0.55) {
			// Subtle pixel halftone dot grain in deeper shadow zones
			grad_col *= 1.07;
		}

		// Faint slowly rotating elemental crest watermark centered behind the starter!
		if (has_crest > 0.5) {
			vec2 rel = (px - center_px) / 128.0; // crisp 128x128 (2x integer) rotated crest watermark
			float rot = time_sec * 0.24 * sign(slant_px == 0.0 ? 1.0 : slant_px);
			float cr = cos(rot);
			float sr = sin(rot);
			vec2 ruv = vec2(rel.x * cr - rel.y * sr, rel.x * sr + rel.y * cr) + vec2(0.5, 0.5);
			if (ruv.x >= 0.0 && ruv.x <= 1.0 && ruv.y >= 0.0 && ruv.y <= 1.0) {
				vec4 csample = texture(crest_tex, ruv);
				float wm_alpha = csample.a * (0.16 + 0.04 * sin(time_sec * 2.8));
				grad_col = mix(grad_col, mix(col_trim.rgb, vec3(1.0), 0.45), wm_alpha);
			}
		}

		// Soft edge vignette hugging the inner diagonal rails for deep B2W2 dimensionality
		float rail_shade = smoothstep(0.0, 22.0, edge_d);
		grad_col *= mix(0.76, 1.0, rail_shade);

		COLOR = vec4(grad_col, 0.96);
	}
}
