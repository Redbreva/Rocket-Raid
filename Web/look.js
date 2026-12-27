// What Rocket Raid looks like: its own Metal shaders (Shaders.swift), translated. BBCGameKit/Web/page/render.js has the rest.
export const bloom = { threshold: 0.9, knee: 0.5, gain: 0.85 };

export const backdrop = `
// The course at w: distance from the rock (less than 0 is inside it), depth below the floor, material, and how enclosed it is.
vec2 place(vec2 w) { return vec2(w.x / level.x, (w.y - level.z) / level.y); }
vec4 course(vec2 w) {
  vec2 p = place(w), half1 = 0.5 / vec2(textureSize(field, 0));
  return textureLod(field, clamp(p, half1, 1.0 - half1), 0.0);      // the page's sampler joins the ends, and a course has two
}
float ground(vec2 w) { return course(w).r; }
// 0 rock, 1 city, 2 fortress, 3 craters: from the nearest pixel, as a blend of two would be a third.
int materialAt(vec2 w) {
  ivec2 size = textureSize(field, 0);
  return int(texelFetch(field, clamp(ivec2(place(w) * vec2(size)), ivec2(0), size - 1), 0).b + 0.5);
}
float ridge(vec2 p) {
  float n = vnoise(p) * 0.6 + vnoise(p * 2.1 + 3.7) * 0.4;
  return 1.0 - abs(n * 2.0 - 1.0);
}
float stars(vec2 p, float density, float t) {
  vec2 cell = floor(p), f = fract(p);
  float h = hash21(cell);
  if (h > density) return 0.0;
  vec2 c = vec2(hash21(cell + 7.1), hash21(cell + 3.3)) * 0.8 + 0.1;
  float tw = 0.65 + 0.35 * sin(t * (1.0 + h * 4.0) + h * 40.0);
  return mstep(0.09, 0.0, length(f - c)) * tw * (0.6 + 1.6 * h / density);
}

vec3 behind(vec2 w, float t, int material, float enclosed) {
  float sy = clamp(w.y / 760.0, 0.0, 1.0);
  vec3 col = mix(skyBottom.rgb, skyTop.rgb, pow(sy, 0.7));
  // Stars, fading towards the glow at the horizon.
  col += vec3(0.9, 0.92, 1.0) * stars(vec2(w.x - cam.x * 0.92, w.y) / 22.0, 0.06, t) * smoothstep(0.25, 0.8, sy) * 1.4;
  // The moon.
  vec2 mp = w - (cam.xy + vec2(cam.z * 0.3, cam.w * 0.28));
  float mr = cam.w * 0.07, md = length(mp);
  if (md < mr * 3.0) {
    vec2 q = mp / mr;
    float moon = mstep(mr + 1.0, mr - 1.0, md), craters = fbm(q * 3.0 + 4.0);
    vec3 n = vec3(q, sqrt(max(0.0, 1.0 - dot(q, q))));
    float lit = clamp(dot(n, normalize(vec3(-0.5, 0.4, 0.75))), 0.0, 1.0);
    col = mix(col, planet.rgb * (0.55 + 0.45 * craters) * (0.05 + lit), moon);
    col += planet.rgb * 0.12 * exp(-max(md - mr, 0.0) / (mr * 0.6)) * (1.0 - moon);
  }
  // The far range and the near hills, or a skyline behind the city.
  float x1 = w.x - cam.x * 0.75, x2 = w.x - cam.x * 0.5;
  vec3 haze = mix(skyBottom.rgb, skyTop.rgb, 0.2);
  if (material == 1) {
    float block = floor(x1 / 46.0);
    if (w.y < 160.0 + 260.0 * hash21(vec2(block, 3.0))) {
      vec2 at = vec2(x1 / 9.0, w.y / 13.0), wc = fract(at);
      float lit = step(0.62, hash21(floor(at) + block));
      col = mix(haze, vec3(0.02, 0.03, 0.06), 0.75);
      col += vec3(1.0, 0.75, 0.4) * lit * step(0.3, wc.x) * step(wc.x, 0.7) * step(0.3, wc.y) * step(wc.y, 0.75) * 0.6;
    }
  } else {
    float h1 = 150.0 + 260.0 * fbm(vec2(x1 * 0.0016, 1.3 + params.w));
    if (w.y < h1) {
      col = mix(haze, rockA.rgb * 0.5, 0.45) * (0.8 + 0.2 * fbm(vec2(x1, w.y) * 0.01));
      col += edge.rgb * 0.04 * smoothstep(h1 - 6.0, h1, w.y);
    }
    float h2 = 80.0 + 170.0 * fbm(vec2(x2 * 0.0028, 7.7 + params.w));
    if (w.y < h2) {
      col = mix(haze * 0.6, rockA.rgb * 0.35, 0.7) * (0.75 + 0.25 * fbm(vec2(x2, w.y) * 0.02));
      col += edge.rgb * 0.05 * smoothstep(h2 - 4.0, h2, w.y);
    }
  }
  // Inside the caverns and the fortress: a dark back wall.
  vec2 bp = vec2(w.x - cam.x * 0.4, w.y);
  vec3 wall = cave.rgb * (0.4 + 0.9 * (fbm(bp * 0.006) * 0.7 + ridge(bp * 0.014) * 0.3));
  if (material == 2) {
    vec2 g = fract(bp / vec2(64.0, 40.0));
    wall *= 0.85 + 0.15 * step(0.04, g.x) * step(0.05, g.y);
  }
  return mix(col, wall, enclosed);
}

// The BBC picture: black sky, a few stars, and a bright outline round simple fills.
vec3 bbc(vec2 w, float t) {
  vec2 wq = floor(w / 3.0) * 3.0 + 1.5;
  vec4 f = course(wq);
  float inside = -f.r;
  if (inside < 0.0) {
    float h = hash21(floor(vec2(wq.x - cam.x * 0.9, wq.y) / 6.0) + 5.7);
    if (f.a >= 0.5 || h >= 0.008) return vec3(0.0);
    return (h < 0.0025 ? vec3(0.15, 0.96, 1.0) : h < 0.0055 ? vec3(1.0, 0.92, 0.15) : vec3(1.0))
      * step(0.15, sin(t * (2.0 + h * 20.0) + h * 35.0) * 0.5 + 0.65);
  }
  if (inside < 5.0) return edge.rgb;
  int material = materialAt(wq);
  if (material == 1) {
    vec2 at = wq / vec2(18.0, 21.0), wc = fract(at);
    float win = step(0.28, wc.x) * step(wc.x, 0.72) * step(0.28, wc.y) * step(wc.y, 0.72);
    return mix(vec3(0.04, 0.08, 0.28), vec3(1.0, 0.88, 0.18), win * step(0.66, hash21(floor(at) + 17.0)));
  }
  if (material == 2) {
    float band = step(5.0, inside) * step(inside, 12.0), stripe = step(0.5, fract((wq.x + wq.y) / 15.0));
    return mix(vec3(0.22, 0.03, 0.04), mix(vec3(1.0, 0.82, 0.12), vec3(0.04), stripe), band);
  }
  return edge.rgb * 0.18 * (1.0 - mod(floor(wq.x / 3.0) + floor(wq.y / 3.0), 2.0) * 0.45);
}

void main() {
  vec2 w = vec2(cam.x + (uv.x - 0.5) * cam.z, cam.y + (0.5 - uv.y) * cam.w);
  float t = params.x, px = params.z;
  if (level.w > 0.5) { colour = vec4(bbc(w, t), 1.0); return; }

  vec4 f = course(w);
  int material = materialAt(w);
  vec3 bg = behind(w, t, material, f.a);
  float d = f.r, inside = -d, e = 2.0;
  vec2 g = vec2(ground(w + vec2(e, 0)) - ground(w - vec2(e, 0)), ground(w + vec2(0, e)) - ground(w - vec2(0, e)));
  float gl = length(g);
  vec2 nrm = gl > 1e-4 ? g / gl : vec2(0, 1);

  vec3 base, emissive = vec3(0.0);
  if (material == 1) {
    // Concrete and glass towers with lit windows.
    vec2 at = w / vec2(16.0, 20.0), wc = fract(at), wi = floor(at);
    float win = step(0.22, wc.x) * step(wc.x, 0.78) * step(0.25, wc.y) * step(wc.y, 0.8);
    float on = step(0.68, hash21(wi + 17.0)), warm = hash21(wi + 3.0);
    base = mix(vec3(0.025, 0.03, 0.045), vec3(0.05, 0.06, 0.08), fbm(w * 0.02)) * (0.85 + 0.15 * step(0.08, fract(w.x / 48.0)));
    emissive = mix(vec3(1.0, 0.72, 0.38), vec3(0.45, 0.85, 1.0), step(0.7, warm)) * win * on * (0.85 + 0.15 * sin(t * 3.0 + warm * 50.0))
      * smoothstep(6.0, 12.0, inside) * (1.0 - 0.6 * smoothstep(60.0, 220.0, inside));
    base = mix(base, vec3(0.02, 0.03, 0.05), win * (1.0 - on));
  } else if (material == 2) {
    // Riveted armour plate, with hazard stripes near the edge.
    vec2 pl = fract(w / vec2(48.0, 32.0)), rv = fract(w / vec2(12.0, 32.0)) - vec2(0.5, 0.15);
    float seam = step(0.03, pl.x) * step(0.05, pl.y);
    base = mix(vec3(0.035, 0.04, 0.05), vec3(0.075, 0.08, 0.095), fbm(w * 0.015)) * (0.6 + 0.4 * seam);
    base += 0.05 * mstep(0.12, 0.0, length(rv * vec2(1.0, 2.5)));
    float band = step(4.0, inside) * step(inside, 11.0), stripe = step(0.5, fract((w.x + w.y) / 14.0));
    base = mix(base, mix(vec3(0.7, 0.4, 0.03), vec3(0.01), stripe), band);
  } else {
    // Rock in layers, with cracks, and soil along the tops. Craters are pitted too.
    float warp = fbm(w * 0.003 + params.w), strata = sin(w.y * 0.05 + warp * 5.0) * 0.5 + 0.5;
    float broad = fbm(w * 0.012), fine = fbm(w * 0.09);
    base = mix(rockA.rgb, rockB.rgb, smoothstep(0.2, 0.8, strata));
    base = mix(base, rockC.rgb, smoothstep(0.62, 0.82, broad) * 0.35);
    base *= 0.72 + 0.42 * broad + 0.14 * (fine - 0.5);
    base *= 1.0 - smoothstep(0.982, 0.998, ridge(w * 0.01 + warp * 1.5)) * 0.3;
    if (material == 3) base *= 0.85 + 0.25 * smoothstep(0.6, 0.85, vnoise(w * 0.12));
    float top = smoothstep(0.3, 0.9, nrm.y) * (1.0 - smoothstep(3.0, 12.0, inside));
    base = mix(base, rockC.rgb * 1.1, top * 0.55);
  }

  float bevel = 1.0 - smoothstep(0.0, 10.0, inside);
  vec3 N = normalize(vec3(nrm * bevel * 1.6, 1.0));
  float diffuse = clamp(dot(N, normalize(vec3(-0.4, 0.8, 0.5))), 0.0, 1.0), deep = smoothstep(10.0, 140.0, inside);
  vec3 lit = base * (0.35 + 0.85 * diffuse) * (1.0 - 0.55 * deep) * params.y;

  // Lights. The first two, from the ship, cast shadows.
  vec3 dyn = vec3(0.0);
  for (int i = 0; i < 6; i++) {
    vec4 lp = lightPos(i);
    if (lp.w <= 0.0) continue;
    vec2 toL = lp.xy - w;
    float dist = length(toL);
    if (dist > lp.z) continue;
    float att = 1.0 - dist / lp.z;
    att *= att;
    float nl = clamp(dot(N, normalize(vec3(toL, 40.0))), 0.0, 1.0), shadow = 1.0;
    if (i < 2) {
      vec2 dir = toL / max(dist, 1e-3);
      float along = 12.0;
      for (int k = 0; k < 8; k++) {
        if (along >= dist - 6.0) break;
        float there = ground(w + dir * along);
        shadow = min(shadow, clamp((there + 3.0) / 8.0, 0.0, 1.0));
        along += max(6.0, abs(there) * 0.8);
      }
    }
    dyn += lp.w * lightCol(i).rgb * att * (0.3 + nl) * exp(-inside / 40.0) * shadow;
  }
  lit += base * dyn * 1.6 + emissive;

  float rim = smoothstep(-3.0, -0.8, d) * mstep(0.6, -0.6, d), cover = mstep(px, -px, d);
  vec3 col = mix(bg, lit, cover) + edge.rgb * rim * 2.0 * (1.0 + length(dyn) * 0.6);
  col += edge.rgb * exp(-max(d, 0.0) / 9.0) * (1.0 - cover) * 0.14;
  colour = vec4(col, 1.0);
}`;

export const composite = `void main() {
  if (int(a.x + 0.5) == 2) {          // BBC Micro
    colour = vec4(aces((drawn(scene, uv).rgb + flash.rgb) * 1.05) * a.w, 1.0);
    return;
  }
  vec2 dir = uv - 0.5;
  float ca = 0.0005 * dot(dir, dir) * 4.0;
  vec3 col = vec3(drawn(scene, uv - dir * ca).r, drawn(scene, uv).g, drawn(scene, uv + dir * ca).b);
  col += drawn(bloom, uv).rgb * a.y + flash.rgb;
  col = aces(col * 1.05);
  col *= 1.0 - dot(dir, dir) * 0.55;
  col += (hash21(gl_FragCoord.xy + fract(a.z) * 91.0) - 0.5) * 0.018;
  colour = vec4(col * a.w, 1.0);
}`;
