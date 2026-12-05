shader_type canvas_item;
render_mode unshaded;

uniform float elapsed = 0.0;
uniform float strength = 1.0;

void fragment() {
    vec2 uv = SCREEN_UV;
    vec2 offset = uv - vec2(0.5);
    vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
    float radius = length(offset * aspect);
    float edge = smoothstep(0.22, 0.68, length(offset));
    float wave = 1.0 - smoothstep(0.0, 0.07, abs(radius - elapsed * 3.2));
    vec2 split = offset * SCREEN_PIXEL_SIZE * (4.0 * edge + 6.0 * wave);
    vec3 base = texture(SCREEN_TEXTURE, uv).rgb;
    vec3 shifted = vec3(texture(SCREEN_TEXTURE, uv + split).r, base.g,
                        texture(SCREEN_TEXTURE, uv - split).b);
    float light = dot(shifted, vec3(0.299, 0.587, 0.114));
    vec3 grade = light * vec3(0.70, 1.17, 1.04);
    grade += vec3(0.38, 0.08, -0.08) * smoothstep(0.55, 0.95, light);
    float scan = sin(FRAGCOORD.y * 1.57 + elapsed * 3.0);
    grade *= 1.0 - edge * (0.13 + 0.025 * scan);
    grade += wave * vec3(0.025, 0.11, 0.08);
    COLOR = vec4(mix(base, mix(shifted, grade, 0.80), strength), 1.0);
}
