// wallfx.frag: the wallpaper transition WallpaperFx.qml plays.
//
// `t` runs 0..1, linear in time. At t = 0 this renders exactly the old
// wallpaper and at t = 1 exactly the new one, as awww crops them, so the
// overlay can appear and vanish over awww without a seam.
//
// mode 1, OUTLINE (the new wallpaper has a subject; mapTex from wallfx.py):
//   a thin pen draws the subject's silhouette, two pens per shape from its
//   top; the subject fills in from that line; the rest of the picture spreads
//   outwards from it with a faint rim.
// mode 0, BLOOM (no subject, or no map yet): the new picture grows out of a
//   random point along a noisy front.
//
// Rebuild after editing: qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 \
//   -o wallfx.frag.qsb wallfx.frag
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

// std140: matrix and opacity first (Qt's default vertex shader needs them),
// then the floats, then the vec4s, so no vec2 breaks the packing.
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    float mode;
    float sw;        // screen size, px
    float sh;
    float mw;        // mapTex size, texels
    float lineW;     // outline width, px
    float sdRange;   // mapTex B spans +-sdRange map px
    float seed;
    vec4 cropOld;    // image uv = xy + screen uv * zw (cover fit, centred)
    vec4 cropNew;
    vec4 ink;        // the pen and rim colour
};
layout(binding = 1) uniform sampler2D oldTex;
layout(binding = 2) uniform sampler2D newTex;
layout(binding = 3) uniform sampler2D mapTex;

const float PI = 3.14159265;

float ease(float x) { x = clamp(x, 0.0, 1.0); return x * x * (3.0 - 2.0 * x); }
float phase(float a, float b) { return ease((t - a) / (b - a)); }

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed) * 43758.5453); }
float vnoise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
               mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return 0.55 * vnoise(p) + 0.30 * vnoise(p * 2.03) + 0.15 * vnoise(p * 4.1); }

vec3 oldAt(vec2 uv) { return texture(oldTex, cropOld.xy + uv * cropOld.zw).rgb; }
vec3 newAt(vec2 uv) { return texture(newTex, cropNew.xy + uv * cropNew.zw).rgb; }

// How much of the new picture shows where it is due at `due`, with the front
// at `front`: a front two pixels soft, plus a rim riding just ahead of it.
vec2 arrive(float due, float front, float rimW) {
    float w = max(fwidth(due), 1e-4) * 1.5;
    float shown = smoothstep(due - w, due + w, front);
    float rim = exp(-abs(front - due) / rimW) * (1.0 - shown);
    return vec2(shown, rim);
}

vec3 outline(vec2 uv) {
    vec4 m = texture(mapTex, cropNew.xy + uv * cropNew.zw);
    float pen = m.r;
    float order = m.g;
    float sdPx = (m.b * 2.0 - 1.0) * sdRange * sw / (mw * cropNew.z);
    float aa = max(fwidth(sdPx), 1e-3);

    // The old picture steps back a little while the pen works.
    float back = phase(0.0, 0.15);
    vec3 c = oldAt(uv);
    c = mix(c, vec3(dot(c, vec3(0.299, 0.587, 0.114))), 0.3 * back) * (1.0 - 0.25 * back);

    vec3 nw = newAt(uv);
    float inside = clamp(0.5 - sdPx / aa, 0.0, 1.0);

    // The subject fills from its outline inwards; the world from it outwards.
    vec2 fill = arrive(order * 2.0, phase(0.30, 0.62) * 1.04 - 0.02, 0.02);
    vec2 spread = arrive((order - 0.5) * 2.0, phase(0.52, 0.97) * 1.04 - 0.02, 0.015);
    float shown = mix(spread.x, fill.x, inside);
    float rim = (1.0 - inside) * spread.y * sin(PI * t);
    c = mix(c, nw, shown);
    c = mix(c, ink.rgb, rim * 0.35);

    // The pen: the stroke so far, with a brighter tip.
    float drawn = phase(0.02, 0.40) * 1.02;
    float onLine = 1.0 - smoothstep(0.5 * lineW, 0.5 * lineW + aa, abs(sdPx));
    float done = step(pen, drawn - 0.002);
    // (faded in from t = 0, so the first frame is exactly the old picture)
    float tip = exp(-abs(drawn - pen) / 0.012) * phase(0.0, 0.04) * (1.0 - phase(0.36, 0.42));
    float lineA = onLine * max(done, tip) * (1.0 - phase(0.62, 0.92));
    vec3 inkC = mix(ink.rgb, vec3(1.0), 0.5 * tip);
    // A soft halo just outside the line, so it reads on any background.
    float halo = exp(-max(abs(sdPx) - 0.5 * lineW, 0.0) / (2.5 * lineW)) * done * 0.25
                 * (1.0 - phase(0.45, 0.85));
    c = mix(c, inkC, clamp(lineA + halo * (1.0 - lineA), 0.0, 1.0));
    return c;
}

vec3 bloom(vec2 uv) {
    float aspect = sw / sh;
    vec2 origin = vec2(0.25 + 0.5 * hash(vec2(seed, 1.0)), 0.25 + 0.5 * hash(vec2(2.0, seed)));
    float d = length((uv - origin) * vec2(aspect, 1.0)) / length(vec2(aspect, 1.0) * 0.75);
    float due = clamp(0.78 * d + 0.22 * (fbm(uv * vec2(aspect, 1.0) * 5.0) - 0.25), 0.0, 1.0);
    vec2 a = arrive(due, phase(0.0, 1.0) * 1.06 - 0.03, 0.02);
    vec3 c = mix(oldAt(uv), newAt(uv), a.x);
    return mix(c, ink.rgb, a.y * sin(PI * t) * 0.45);
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec3 c = mode > 0.5 ? outline(uv) : bloom(uv);
    fragColor = vec4(c, 1.0) * qt_Opacity;
}
