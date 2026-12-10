// Fragment shader Scene Utama: pencahayaan Blinn-Phong + Hemisphere, PCF soft shadow, Contact AO, dan lampu mobil
#ifdef GL_ES
precision mediump float;
#endif

uniform sampler2D uShadowMap; // Peta kedalaman bayangan 16-bit RG
uniform int uTimeMode;        // 0 = Daylight, 1 = Sunset, 2 = Night
uniform int uObjectType;      // 0 = Jalan/Rumput/Halte, 1 = Mobil AE86
uniform int uHeadlightOn;     // Status lampu depan (0 = OFF, 1 = ON)
uniform int uBraking;         // Status pengereman (0 = tidak, 1 = mengerem)
uniform vec3 uSunDirView;     // Arah matahari/bulan (view space)
uniform vec3 uUpDirView;      // Arah atas dunia (view space)
uniform vec3 uHeadPosView;    // Posisi titik tengah lampu depan mobil (view space)
uniform vec3 uHeadDirView;    // Arah sorot lampu depan mobil (view space)
uniform vec3 uTailPosView;    // Posisi titik tengah lampu belakang mobil (view space)

varying vec4 vertColor;
varying vec3 vViewPos;
varying vec3 vViewNormal;
varying vec3 vLocalPos;
varying vec3 vWorldPos;
varying vec4 vShadowCoord;

// Menghasilkan nilai acak deterministik (0..1) untuk tekstur prosedural aspal dan rumput
float hash(vec2 p) {
  return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

// Value noise 2D untuk detail permukaan aspal dan rumput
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

// Mengurai nilai kedalaman 16-bit dari kanal R dan G pada shadowMap
float unpackDepth(vec2 rg) {
  return rg.x + rg.y / 255.0;
}

// Menghitung faktor bayangan halus menggunakan Percentage-Closer Filtering (PCF 3x3)
float computeSoftShadow(vec3 N, vec3 L) {
  vec3 proj = vShadowCoord.xyz / vShadowCoord.w;
  proj = proj * 0.5 + 0.5; // Konversi NDC (-1..1) ke koordinat UV (0..1)

  if (proj.x < 0.0 || proj.x > 1.0 || proj.y < 0.0 || proj.y > 1.0 || proj.z > 1.0) {
    return 1.0;
  }

  float NdotL = max(dot(N, L), 0.0);
  // Bias adaptif terhadap sudut permukaan untuk mencegah shadow acne
  float bias = max(0.0040 * (1.0 - NdotL), 0.0014);
  float texelSize = 1.0 / 1024.0;

  float shadow = 0.0;
  for (int x = -1; x <= 1; x++) {
    for (int y = -1; y <= 1; y++) {
      vec2 uv = proj.xy + vec2(float(x), float(y)) * texelSize * 1.6;
      float closestDepth = unpackDepth(texture2D(uShadowMap, uv).rg);
      shadow += (proj.z - bias > closestDepth) ? 0.0 : 1.0;
    }
  }
  return shadow / 9.0;
}

// Menghitung kontribusi sorot lampu depan (spotlight cone + atenuasi jarak + specular)
vec3 calcHeadlight(vec3 lightPos, vec3 lightDir, vec3 N, vec3 V, vec3 albedo, float specStrength, float lightBoost) {
  vec3 toFrag = vViewPos - lightPos;
  float distH = length(toFrag);
  vec3 dirH = toFrag / max(distH, 0.001);
  float spot = dot(dirH, lightDir);
  float cone = smoothstep(0.90, 0.985, spot);
  float atten = clamp(1.0 - distH / 750.0, 0.0, 1.0);
  atten = atten * atten;

  vec3 headCol = vec3(1.0, 0.95, 0.80);
  vec3 diff = albedo * headCol * cone * atten * lightBoost;
  vec3 Hh = normalize(-dirH + V);
  vec3 spec = headCol * pow(max(dot(N, Hh), 0.0), 42.0) * cone * atten * specStrength * lightBoost;
  return diff + spec;
}

void main() {
  vec3 N = normalize(vViewNormal);
  vec3 V = normalize(-vViewPos);
  vec3 L = normalize(uSunDirView);
  vec3 UP = normalize(uUpDirView);

  vec3 albedo = vertColor.rgb;

  vec3 sunCol;
  vec3 skyAmb;
  vec3 groundAmb;
  vec3 fogCol;

  // Menentukan palet cahaya matahari, ambient langit/tanah, dan kabut sesuai mode waktu
  if (uTimeMode == 0) {
    sunCol    = vec3(1.00, 0.96, 0.88);
    skyAmb    = vec3(0.50, 0.62, 0.80);
    groundAmb = vec3(0.24, 0.26, 0.22);
    fogCol    = vec3(0.68, 0.84, 0.96);
  } else if (uTimeMode == 1) {
    sunCol    = vec3(1.00, 0.58, 0.24);
    skyAmb    = vec3(0.46, 0.28, 0.28);
    groundAmb = vec3(0.22, 0.16, 0.14);
    fogCol    = vec3(0.92, 0.44, 0.18);
  } else {
    sunCol    = vec3(0.32, 0.45, 0.72);
    skyAmb    = vec3(0.11, 0.17, 0.32);
    groundAmb = vec3(0.05, 0.06, 0.09);
    fogCol    = vec3(0.07, 0.13, 0.26);
  }

  float roughness = 0.75;
  float specStrength = 0.20;
  float fresnelStrength = 0.15;
  vec3 emissive = vec3(0.0);

  // Pengaturan parameter material berdasarkan jenis objek (mobil vs lingkungan)
 if (uObjectType == 1) {
    float maxA = max(albedo.r, max(albedo.g, albedo.b));
    bool isTireRubber = (maxA < 0.14); // Deteksi material karet ban berwarna gelap

    if (isTireRubber) {
      roughness = 0.88;
      specStrength = 0.08;
      fresnelStrength = 0.04;
    } else {
      roughness = 0.22;
      specStrength = 0.85;
      fresnelStrength = 0.55;
    }

    // Lensa lampu depan menyala (emissive) saat headlight aktif
    bool isHeadlightLens = (albedo.r > 0.98 && albedo.g > 0.96 && albedo.b > 0.85 && albedo.b < 0.92);
    if (isHeadlightLens && uHeadlightOn == 1) {
      emissive = vec3(1.0, 0.95, 0.82) * 2.4;
    }

    bool isRedMat = (albedo.r > 0.45 && albedo.g < 0.28 && albedo.b < 0.28);

    // Ubah material merah di bagian depan (vLocalPos.z < -0.50) agar tidak merah seperti taillight
    if (isRedMat && vLocalPos.z < -0.50) {
      if (vLocalPos.y > 1.82) {
        albedo = vec3(0.08, 0.09, 0.11); // Bingkai pop-up headlight jadi hitam doff
      } else {
        albedo = vec3(0.75, 0.28, 0.04); // Sein bumper depan jadi oranye redup
      }
    }

    // Taillight hanya menyala di bagian belakang mobil (vLocalPos.z > -0.20)
    bool isTailRed = (isRedMat && vLocalPos.z > -0.20);
    if (isTailRed && (uTimeMode == 2 || uBraking == 1)) {
      float intensity = (uBraking == 1) ? 1.8 : 1.35;
      emissive = vec3(1.0, 0.12, 0.08) * intensity;
    }
  } else {
    // Klasifikasi material lingkungan dari warna vertex: aspal vs rumput
    float maxC = max(albedo.r, max(albedo.g, albedo.b));
    float minC = min(albedo.r, min(albedo.g, albedo.b));
    bool isAsphalt = (maxC < 0.46 && (maxC - minC) < 0.09);
    bool isGrass   = (albedo.g > albedo.r * 1.12 && albedo.g > albedo.b * 1.12);

    if (isAsphalt) {
      // Angkat base aspal ke abu-abu gelap agar tekstur & bayangan terlihat jelas
      albedo = max(albedo, vec3(0.18, 0.19, 0.21));
      float grain = noise(vLocalPos.xz * 18.0) * 0.65 + noise(vLocalPos.xz * 55.0) * 0.35;
      albedo *= mix(0.84, 1.16, grain);

      roughness = (uTimeMode == 2) ? 0.18 : ((uTimeMode == 1) ? 0.26 : 0.45);
      specStrength = (uTimeMode == 2) ? 0.95 : ((uTimeMode == 1) ? 0.75 : 0.35);
      fresnelStrength = (uTimeMode == 0) ? 0.18 : 0.42;
    } else if (isGrass) {
      // Buat warna rumput lebih natural (olive) tidak terlalu hijau neon
      float luma = dot(albedo, vec3(0.333));
      albedo = mix(albedo, vec3(luma * 1.05, luma * 1.15, luma * 0.70), 0.38);
      float grassNoise = noise(vLocalPos.xz * 10.0);
      albedo *= mix(0.86, 1.12, grassNoise);
      roughness = 0.92;
      specStrength = 0.05;
      fresnelStrength = 0.04;
    }
  }

  // Perhitungan bayangan halus (soft shadow)
  float shadowFactor = computeSoftShadow(N, L);
  float shadowMin = (uTimeMode == 2) ? 0.55 : 0.22;
  float litFactor = mix(shadowMin, 1.0, shadowFactor);

  // Ambient Occlusion analitik (contact shadow) di aspal tepat di bawah kolong mobil
  float ao = 1.0;
  if (uObjectType == 0 && abs(vWorldPos.y) < 3.0) {
    vec2 dCar = vec2(vWorldPos.x / 27.0, vWorldPos.z / 58.0);
    float softCarAO = smoothstep(0.60, 1.32, length(dCar * vec2(1.0, 0.85)));
    ao = mix(0.25, 1.0, softCarAO);
  }

  // Komponen pencahayaan: Hemisphere Ambient + Diffuse + Blinn-Phong Specular + Fresnel + Emissive
  float hemi = dot(N, UP) * 0.5 + 0.5;
  vec3 ambient = mix(groundAmb, skyAmb, hemi) * albedo * ao;

  float NdotL = max(dot(N, L), 0.0);
  vec3 diffuse = albedo * sunCol * NdotL * litFactor;

  vec3 H = normalize(L + V);
  float shininess = mix(140.0, 8.0, roughness);
  float specPow = pow(max(dot(N, H), 0.0), shininess);
  vec3 specular = sunCol * specPow * specStrength * litFactor;

  float fresnel = pow(1.0 - max(dot(N, V), 0.0), 4.0);
  vec3 fresnelCol = skyAmb * fresnel * fresnelStrength * ao;

  vec3 col = ambient + diffuse + specular + fresnelCol + emissive;

  // Sorot dua lampu depan (kiri & kanan) ke permukaan jalan
  if (uHeadlightOn == 1 && uObjectType == 0) {
    vec3 headDir = normalize(uHeadDirView);
    vec3 rightDir = normalize(cross(headDir, UP));
    float halfSpacing = 13.1;
    float lightBoost = (uTimeMode == 2) ? 0.85 : ((uTimeMode == 1) ? 0.35 : 0.10);

    vec3 leftHeadPos  = uHeadPosView - rightDir * halfSpacing;
    vec3 rightHeadPos = uHeadPosView + rightDir * halfSpacing;

    col += calcHeadlight(leftHeadPos,  headDir, N, V, albedo, specStrength, lightBoost);
    col += calcHeadlight(rightHeadPos, headDir, N, V, albedo, specStrength, lightBoost);
  }

  // Pantulan cahaya merah lampu belakang ke permukaan aspal saat malam atau pengereman
  if (uObjectType == 0 && (uTimeMode == 2 || uBraking == 1)) {
    vec3 toTail = uTailPosView - vViewPos;
    float distT = length(toTail);
    float attenT = clamp(1.0 - distT / 190.0, 0.0, 1.0);
    attenT = attenT * attenT;
    vec3 tailDir = toTail / max(distT, 0.001);
    vec3 Ht = normalize(tailDir + V);
    float tailSpec = pow(max(dot(N, Ht), 0.0), 28.0);
    float tailMult = (uBraking == 1) ? 1.15 : 0.85;
    vec3 tailRed = vec3(1.0, 0.12, 0.08);
    col += (albedo * 0.45 + tailRed * tailSpec * specStrength) * tailRed * attenT * tailMult;
  }

  // Kabut jalan lebih ringan agar ujung jalan & penanda tetap tajam
  float dist = length(vViewPos);
  float fogFactor = clamp(1.0 - exp(-max(dist - 800.0, 0.0) * 0.00028), 0.0, 0.45);
  col = mix(col, fogCol, fogFactor);

  gl_FragColor = vec4(col, vertColor.a);
}