shader_type canvas_item;
render_mode unshaded;
uniform vec4 silhouette_color : source_color = vec4(1.0, 0.23, 0.15, 0.82);

void fragment() {
    float coverage = smoothstep(0.08, 0.82, texture(TEXTURE, UV).a);
    COLOR = vec4(silhouette_color.rgb, silhouette_color.a * coverage);
}
