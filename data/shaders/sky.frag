// Fragment shader Sky Dome: menggambar gradien langit, awan FBM, bintang, dan matahari/bulan
#ifdef GL_ES
precision mediump float;
#endif

uniform int uTimeMode; // 0 = Daylight, 1 = Sunset, 2 = Night
uniform float uTime;   // Waktu berjalan (detik) untuk animasi awan dan kelip bintang
uniform vec3 uSunDir;  // Vektor arah matahari/bulan

varying vec3 vDir;

// Menghasilkan nilai acak deterministik (0..1) dari koordinat 2D
float hash(vec2 p) {
  return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

// Value noise 2D dengan interpolasi kubik halus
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

// Fractal Brownian Motion (4 oktaf) untuk membentuk tekstur awan berlapis
float fbm(vec2 p) {
  float v = 0.0;
  float a = 0.5;
  for (int i = 0; i < 4; i++) {
    v += a * noise(p);
    p = p * 2.05 + vec2(13.7, 7.3);
    a *= 0.5;
  }
  return v;
}

void main() {
  vec3 dir = normalize(vDir);
  vec3 sunDir = normalize(uSunDir);

  // Di Processing P3D, sumbu Y negatif merepresentasikan arah atas (zenith)
  float up = clamp(-dir.y, 0.0, 1.0);
  float sunDot = max(dot(dir, sunDir), 0.0);

  vec3 zenithCol;
  vec3 horizonCol;
  vec3 sunCol;
  vec3 cloudLit;
  vec3 cloudShadow;

  // Pemilihan palet warna atmosfer berdasarkan mode waktu
  if (uTimeMode == 0) {
    zenithCol   = vec3(0.16, 0.44, 0.86);
    horizonCol  = vec3(0.68, 0.84, 0.96);
    sunCol      = vec3(1.00, 0.96, 0.84);
    cloudLit    = vec3(1.00, 0.99, 0.97);
    cloudShadow = vec3(0.65, 0.76, 0.88);
  } else if (uTimeMode == 1) {
    zenithCol   = vec3(0.16, 0.17, 0.36);
    horizonCol  = vec3(0.95, 0.42, 0.14);
    sunCol      = vec3(1.00, 0.75, 0.28);
    cloudLit    = vec3(1.00, 0.55, 0.22);
    cloudShadow = vec3(0.42, 0.20, 0.28);
  } else {
    zenithCol   = vec3(0.02, 0.05, 0.14);
    horizonCol  = vec3(0.07, 0.13, 0.26);
    sunCol      = vec3(0.90, 0.95, 1.00);
    cloudLit    = vec3(0.12, 0.18, 0.32);
    cloudShadow = vec3(0.04, 0.07, 0.15);
  }

  // Gradien dasar langit dari horizon ke puncak langit (zenith)
  vec3 col = mix(horizonCol, zenithCol, pow(up, 0.52));

  // Pendar cahaya atmosfer lebar di sekitar posisi matahari/bulan
  if (uTimeMode == 0) {
    col += vec3(1.0, 0.90, 0.68) * pow(sunDot, 10.0) * 0.35;
  } else if (uTimeMode == 1) {
    col += vec3(1.0, 0.42, 0.10) * pow(sunDot, 6.0) * 0.50;
  } else {
    col += vec3(0.32, 0.48, 0.82) * pow(sunDot, 12.0) * 0.25;
  }

  // Lapisan awan prosedural di atas garis horizon
  if (-dir.y > 0.01) {
    vec2 cloudUV = dir.xz / (max(-dir.y, 0.05) + 0.18); // Proyeksi perspektif bidang awan
    cloudUV = cloudUV * 0.85 + vec2(uTime * 0.015, uTime * 0.008);
    float n = fbm(cloudUV);
    float cloudMask = smoothstep(0.46, 0.78, n) * smoothstep(0.01, 0.22, -dir.y);
    vec3 cloudCol = mix(cloudShadow, cloudLit, smoothstep(0.35, 0.85, n) + pow(sunDot, 4.0) * 0.35);
    col = mix(col, cloudCol, cloudMask * (uTimeMode == 2 ? 0.30 : 0.82));
  }

  // Bintang berkedip pada langit malam (uTimeMode == 2)
  if (uTimeMode == 2 && -dir.y > 0.05) {
    vec2 starUV = floor(dir.xz / max(-dir.y, 0.1) * 160.0);
    float s = hash(starUV);
    if (s > 0.994) {
      float twinkle = 0.6 + 0.4 * sin(uTime * 2.5 + s * 100.0);
      col += vec3(0.85, 0.92, 1.0) * twinkle * smoothstep(0.05, 0.3, -dir.y);
    }
  }

  // Piringan matahari/bulan beserta cincin pendar (halo)
  float diskSize = (uTimeMode == 2) ? 0.9985 : 0.9978;
  float disk = smoothstep(diskSize, diskSize + 0.0010, sunDot);
  float halo = pow(sunDot, 110.0) * (uTimeMode == 2 ? 0.45 : 0.85);
  col += sunCol * (disk * 1.5 + halo);

  gl_FragColor = vec4(col, 1.0);
}