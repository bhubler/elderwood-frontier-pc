shader_type canvas_item;
render_mode unshaded;
// Stationary alpha keeps the pool boundary and coping perfectly still.
uniform float phase = 0.0;
void fragment() {
    vec4 base = texture(TEXTURE, UV);
    vec2 px = TEXTURE_PIXEL_SIZE;
    vec2 p = UV / px;
    vec2 off = vec2(sin(p.y * 0.047 + phase * 1.7) + 0.55 * cos(p.x * 0.038 - phase), sin(p.x * 0.041 - phase * 1.3)) * px * 1.4;
    vec4 shifted = texture(TEXTURE, UV + off);
    vec3 water = mix(base.rgb, shifted.rgb, shifted.a * 0.68);
    water *= 1.0 + 0.045 * sin(p.x * 0.065 + p.y * 0.085 - phase * 2.0);
    COLOR = vec4(water, base.a);
}
