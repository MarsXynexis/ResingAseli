#ifdef GL_ES
precision mediump float;
#endif

uniform sampler2D uReflectionTex;
uniform vec2 uResolution;
uniform int uTimeMode;      // 0 = Daylight, 1 = Sunset, 2 = Night
uniform float uTime;
uniform float uScrollZ;
uniform vec3 uSunDirView;
uniform vec3 uUpDirView;

varying vec3 vWorldPos;
varying vec3 vViewPos;

float hash(vec2 p) {
  return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  return mix(
    mix(hash(i + vec2(0.0, 0.0)), hash(i + vec2(1.0, 0.0)), u.x),
    mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
    u.y
  );
}

void main() {
  // Koordinat riak air (ikut bergerak pelan dengan waktu)
  vec2 wp = vWorldPos.xz + vec2(0.0, -uScrollZ * 0.25);
  float w1 = noise(wp * 0.045 + vec2(uTime * 0.35, uTime * 0.22));
  float w2 = noise(wp * 0.110 + vec2(-uTime * 0.28, uTime * 0.40));
  float wave = (w1 * 0.65 + w2 * 0.35) - 0.5;

  // Normal air bergelombang halus (view space)
  vec3 UP = normalize(uUpDirView);
  vec3 N = normalize(UP + vec3(wave * 0.14, 0.0, (w2 - 0.5) * 0.16));
  vec3 V = normalize(-vViewPos);
  vec3 L = normalize(uSunDirView);

  // Sampling Planar Reflection dengan distorsi riak air
  vec2 screenUV = gl_FragCoord.xy / uResolution;
  vec2 distort = vec2(wave * 0.025, abs(wave) * 0.012);
  vec2 reflUV = clamp(screenUV + distort, vec2(0.002), vec2(0.998));
  vec3 reflCol = texture2D(uReflectionTex, reflUV).rgb;

  // Warna dasar air dalam & warna kabut per suasana
  vec3 deepCol;
  vec3 sunCol;
  vec3 fogCol;

  if (uTimeMode == 0) {
    deepCol = vec3(0.10, 0.24, 0.42);
    sunCol  = vec3(1.00, 0.94, 0.78);
    fogCol  = vec3(0.70, 0.85, 0.98);
  } else if (uTimeMode == 1) {
    deepCol = vec3(0.16, 0.14, 0.22);
    sunCol  = vec3(1.00, 0.60, 0.20);
    fogCol  = vec3(0.98, 0.48, 0.18);
  } else {
    deepCol = vec3(0.03, 0.06, 0.14);
    sunCol  = vec3(0.80, 0.88, 1.00);
    fogCol  = vec3(0.08, 0.15, 0.30);
  }

  // Fresnel: sudut rendah ke horizon memantulkan lebih kuat
  float fresnel = pow(1.0 - max(dot(N, V), 0.0), 3.0);
  fresnel = clamp(0.28 + fresnel * 0.72, 0.0, 0.96);

  vec3 col = mix(deepCol, reflCol, fresnel);

  // Kilau matahari / bulan memanjang di permukaan air
  vec3 H = normalize(L + V);
  float specTight = pow(max(dot(N, H), 0.0), 180.0);
  float specWide  = pow(max(dot(N, H), 0.0), 28.0);
  float sunBoost  = (uTimeMode == 2) ? 0.45 : 1.15;
  col += sunCol * (specTight * 1.4 + specWide * 0.35) * sunBoost;

  // Distance Fog agar air di kejauhan menyatu dengan horizon
  float dist = length(vViewPos);
  float fogFactor = clamp(1.0 - exp(-max(dist - 500.0, 0.0) * 0.00045), 0.0, 0.88);
  col = mix(col, fogCol, fogFactor);

  gl_FragColor = vec4(col, 1.0);
}