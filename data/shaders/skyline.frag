// Fragment shader Skyline: menerapkan warna atmosferik, lampu jendela kota malam, dan kabut horizon
#ifdef GL_ES
precision mediump float;
#endif

uniform sampler2D texture;
uniform int uTimeMode; // 0 = Daylight, 1 = Sunset, 2 = Night

varying vec4 vertColor;
varying vec4 vertTexCoord;
varying vec3 vViewPos;

// Nilai acak deterministik untuk variasi nyala jendela gedung
float hash(vec2 p) {
  return fract(sin(dot(p, vec2(127.1, 78.233))) * 43758.5453);
}

void main() {
  vec4 texel = texture2D(texture, vertTexCoord.st);
  // Buang piksel transparan agar langit di belakang siluet gedung tetap terlihat
  if (texel.a < 0.15) {
    discard;
  }

  vec3 baseCol;
  vec3 fogCol;

  // Warna dasar siluet gedung dan kabut horizon sesuai mode waktu
  if (uTimeMode == 0) {
    baseCol = mix(vec3(0.30, 0.40, 0.54), texel.rgb * vec3(0.52, 0.62, 0.76), 0.40);
    fogCol  = vec3(0.68, 0.84, 0.96);
  } else if (uTimeMode == 1) {
    baseCol = mix(vec3(0.22, 0.14, 0.20), texel.rgb * vec3(0.38, 0.22, 0.22), 0.35);
    fogCol  = vec3(0.92, 0.44, 0.18);
  } else {
    baseCol = mix(vec3(0.04, 0.07, 0.14), texel.rgb * vec3(0.10, 0.16, 0.28), 0.35);
    fogCol  = vec3(0.07, 0.13, 0.26);
  }

  vec3 col = baseCol;

  // Lampu jendela kota saat Night: lebih besar, rapi, dan halus agar tidak berkedip
  if (uTimeMode == 2) {
    vec2 grid = vec2(46.0, 28.0);
    vec2 cell = floor(vertTexCoord.st * grid);
    vec2 f    = fract(vertTexCoord.st * grid);

    // Tepi jendela pakai smoothstep agar tidak aliasing/gerak
    float wx = smoothstep(0.22, 0.32, f.x) * (1.0 - smoothstep(0.68, 0.78, f.x));
    float wy = smoothstep(0.28, 0.38, f.y) * (1.0 - smoothstep(0.62, 0.72, f.y));
    float winMask = wx * wy;

    float rnd = hash(cell);
    float bldgMask = hash(vec2(floor(cell.x * 0.5), 1.0));
    float heightMask = smoothstep(0.25, 0.48, vertTexCoord.t) * (1.0 - smoothstep(0.80, 0.95, vertTexCoord.t));
    float lit = step(0.76, rnd) * step(0.35, bldgMask) * winMask * heightMask;

    vec3 winCol = mix(vec3(1.0, 0.82, 0.48), vec3(0.75, 0.88, 1.0), fract(rnd * 13.7));
    col += winCol * lit * 0.75;
  }

  // Aerial perspective: memudarkan siluet gedung ke warna kabut sesuai jarak pandang
  float dist = length(vViewPos);
  float fogFactor = clamp(1.0 - exp(-dist * 0.00010), 0.0, 0.38);
  float horizonBlend = smoothstep(0.65, 0.98, vertTexCoord.t) * 0.22;
  col = mix(col, fogCol, clamp(fogFactor + horizonBlend, 0.0, 0.48));

  gl_FragColor = vec4(col, texel.a);
}