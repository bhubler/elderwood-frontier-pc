shader_type canvas_item;
render_mode unshaded;
uniform sampler2D mist_noise : repeat_enable, filter_linear;
uniform vec2 world_origin;
uniform vec2 region_size;
void fragment() {
    vec2 p = world_origin + UV * region_size;
    float a = texture(mist_noise, (p * vec2(0.65, 1.0) + TIME * vec2(-10.0, 4.0)) / 256.0).r;
    float b = texture(mist_noise, (p * vec2(1.15, 1.65) + TIME * vec2(7.0, -5.0)) / 256.0).r;
    float c = texture(mist_noise, (p * vec2(2.1, 2.8) + TIME * vec2(-4.0, 2.0)) / 256.0).r;
    float wisps = smoothstep(0.40, 0.78, a*0.58+b*0.31+c*0.11);
    float mask = texture(TEXTURE, UV).a;
    COLOR = vec4(0.639, 0.098, 0.165, mask * (0.035 + 0.50 * wisps));
}
