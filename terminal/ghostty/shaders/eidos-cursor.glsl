// Eidos cursor: a glowing tail that follows the cursor, and a soft ring as you type.

const float HEAD_TIME = 0.08;    // seconds for the front of the tail to arrive
const float TAIL_TIME = 0.24;    // seconds for the end of the tail to arrive
const float RING_TIME = 0.32;

float boxDistance(vec2 p, vec2 half_size) {
    vec2 d = abs(p) - half_size;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

float easeOut(float x) {
    x = clamp(x, 0.0, 1.0);
    return 1.0 - pow(1.0 - x, 3.0);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec4 screen = texture(iChannel0, fragCoord / iResolution.xy);
    fragColor = screen;

    float since = iTime - iTimeCursorChange;
    if (since > max(TAIL_TIME, RING_TIME)) return;

    // A cursor is given by its top left corner and its size.
    vec2 size = iCurrentCursor.zw;
    vec2 now = iCurrentCursor.xy + vec2(size.x, -size.y) * 0.5;
    vec2 before = iPreviousCursor.xy + vec2(iPreviousCursor.z, -iPreviousCursor.w) * 0.5;
    float moved = distance(now, before);
    if (moved < 1.0) return;

    vec3 tint = iCurrentCursorColor.rgb;
    float cursor = boxDistance(fragCoord - now, size * 0.5);

    // Tail: the cursor's shape swept from where it was to where it is.
    vec2 head = mix(before, now, easeOut(since / HEAD_TIME));
    vec2 tail = mix(before, now, easeOut(since / TAIL_TIME));
    vec2 way = head - tail;
    float along = clamp(dot(fragCoord - tail, way) / max(dot(way, way), 0.001), 0.0, 1.0);
    vec2 half_size = vec2(max(size.x, 3.0), size.y * mix(0.35, 1.0, along)) * 0.5;
    float d = boxDistance(fragCoord - mix(tail, head, along), half_size);
    float fade = (1.0 - clamp(since / TAIL_TIME, 0.0, 1.0)) * mix(0.15, 1.0, along);
    float body = (1.0 - smoothstep(-0.5, 1.0, d)) * 0.75;
    float glow = exp(-max(d, 0.0) / (size.y * 0.28)) * 0.35;
    float amount = max(body, glow) * fade * step(0.0, cursor);

    // Ring: only for small steps, which is what typing and deleting make.
    if (moved < size.y * 1.5 && since < RING_TIME) {
        float t = since / RING_TIME;
        float radius = size.y * mix(0.4, 1.3, easeOut(t));
        float ring = exp(-abs(distance(fragCoord, now) - radius) / 1.6);
        amount = max(amount, ring * (1.0 - t) * 0.4);
    }

    fragColor.rgb = mix(screen.rgb, tint, clamp(amount, 0.0, 1.0));
    fragColor.a = max(screen.a, amount);
}
