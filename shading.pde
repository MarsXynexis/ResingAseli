// Modul Shading: mengatur custom GLSL shader, tekstur prosedural, shadow map, dan planar reflection
class Shading {
  // Program shader GLSL untuk masing-masing pass rendering
  PShader skyShader;
  PShader skylineShader;
  PShader sceneShader;
  PShader waterShader;
  PShader shadowShader;

  // Buffer offscreen untuk pantulan air (planar reflection) dan peta bayangan (shadow map)
  PGraphics reflectionBuffer;
  PGraphics shadowMap;
  PImage[] penandaSignTex;

  // Matriks transformasi ruang kamera (view space) dan ruang proyeksi cahaya (light space)
  PMatrix3D viewMat = new PMatrix3D();
  PMatrix3D invViewMat = new PMatrix3D();
  PMatrix3D lightVP = new PMatrix3D();

  // Data teks jurusan Politeknik Negeri Jakarta untuk papan penanda jalan
  final String[] JURUSAN_PNJ = {
    "TEKNIK INFORMATIKA\n& KOMPUTER",
    "TEKNIK ELEKTRO",
    "TEKNIK MESIN",
    "TEKNIK SIPIL",
    "AKUNTANSI",
    "ADMINISTRASI NIAGA",
    "TEKNIK GRAFIKA\n& PENERBITAN"
  };
  final String[] SINGKATAN_PNJ = {
    "TIK", "TE", "TM", "TS", "AK", "AN", "TGP"
  };

  // Memuat seluruh shader GLSL, menyiapkan buffer offscreen, dan membangun tekstur statis satu kali di awal
  void setupMaterials(Geometry geo, State s) {
    skyShader = loadShader("shaders/sky.frag", "shaders/sky.vert");
    skylineShader = loadShader("shaders/skyline.frag", "shaders/skyline.vert");
    sceneShader = loadShader("shaders/scene.frag", "shaders/scene.vert");
    waterShader = loadShader("shaders/water.frag", "shaders/water.vert");
    shadowShader = loadShader("shaders/shadow.frag", "shaders/shadow.vert");

    // Buffer pantulan air memakai setengah resolusi layar untuk menjaga performa 60 FPS
    reflectionBuffer = createGraphics(width / 2, height / 2, P3D);

    // Shadow map 1024x1024 tanpa anti-aliasing agar nilai kedalaman 16-bit (RG) tetap presisi
    shadowMap = createGraphics(1024, 1024, P3D);
    shadowMap.noSmooth();

    // Memproses tekstur siluet kota dan membangun dinding backdrop skyline
    PImage skylineTex = createSkylineTexture("Terrain/city_skyline.png");
    geo.buildSkylineBackdrop(skylineTex);

    // Merender tekstur papan jurusan PNJ sekali saat inisialisasi agar tidak membebani loop draw()
    PImage logoPnj = loadImage("Terrain/Humasin_LOGO_PNJ.png");
    penandaSignTex = new PImage[s.JURUSAN_COUNT];
    for (int i = 0; i < s.JURUSAN_COUNT; i++) {
      penandaSignTex[i] = createPenandaSignTex(i, logoPnj);
    }
  }

  // Menghapus latar belakang putih pada gambar skyline menjadi transparan (alpha = 0)
  PImage createSkylineTexture(String path) {
    PImage raw = loadImage(path);
    if (raw == null) return null;

    PImage tex = createImage(raw.width, raw.height, ARGB);
    raw.loadPixels();
    tex.loadPixels();
    for (int i = 0; i < raw.pixels.length; i++) {
      color c = raw.pixels[i];
      if (red(c) > 240 && green(c) > 240 && blue(c) > 240) {
        tex.pixels[i] = color(255, 255, 255, 0);
      } else {
        tex.pixels[i] = c;
      }
    }
    tex.updatePixels();
    return tex;
  }

  // Merender tekstur papan informasi jurusan PNJ beresolusi 512x1024 pada kanvas offscreen
  PImage createPenandaSignTex(int idx, PImage logoPnj) {
    PGraphics pg = createGraphics(512, 1024);
    pg.beginDraw();
    pg.noStroke();

    pg.fill(26, 28, 32);
    pg.rect(0, 0, 512, 810);

    if (logoPnj != null) {
      pg.imageMode(CENTER);
      float logoW = 280;
      float logoH = logoW * ((float) logoPnj.height / logoPnj.width);
      pg.image(logoPnj, 256, 195, logoW, logoH);
    }

    pg.textAlign(CENTER, CENTER);
    pg.fill(232, 182, 36);
    pg.textSize(34);
    pg.text("JURUSAN", 256, 405);

    pg.fill(248);
    pg.textSize(46);
    pg.textLeading(54);
    pg.text(JURUSAN_PNJ[idx], 256, 535);

    pg.fill(220);
    pg.rect(86, 650, 340, 4);

    pg.fill(232, 182, 36);
    pg.textSize(28);
    pg.text("POLITEKNIK NEGERI JAKARTA", 256, 725);

    pg.fill(232, 180, 28);
    pg.rect(0, 810, 512, 214);
    pg.fill(20);
    pg.textSize(78);
    pg.text(SINGKATAN_PNJ[idx], 150, 915);
    pg.text("->", 365, 915);

    pg.endDraw();
    return pg.get();
  }

  // Menangkap matriks view kamera aktif beserta inversnya untuk konversi koordinat view <-> world space
  void captureViewMatrix() {
    getMatrix(viewMat);
    invViewMat = viewMat.get();
    invViewMat.invert();
  }

  // Mengubah vektor arah dari world space ke view space (tanpa komponen translasi)
  PVector toViewDir(PVector worldDir) {
    float x = viewMat.m00 * worldDir.x + viewMat.m01 * worldDir.y + viewMat.m02 * worldDir.z;
    float y = viewMat.m10 * worldDir.x + viewMat.m11 * worldDir.y + viewMat.m12 * worldDir.z;
    float z = viewMat.m20 * worldDir.x + viewMat.m21 * worldDir.y + viewMat.m22 * worldDir.z;
    return new PVector(x, y, z).normalize();
  }

  // Mengubah koordinat titik posisi dari world space ke view space
  PVector toViewPos(PVector worldPos) {
    return viewMat.mult(worldPos, new PVector());
  }

  // Menentukan vektor arah matahari/bulan (Y negatif = atas) sesuai mode waktu aktif
  PVector getSunDirection(State s) {
    if (s.timeMode == 0) {
      return new PVector(-0.55, -0.32, -0.78).normalize(); // Daylight: posisi tinggi
    } else if (s.timeMode == 1) {
      return new PVector(-0.62, -0.11, -0.78).normalize(); // Sunset: posisi rendah mendekati horizon
    } else {
      return new PVector(-0.48, -0.35, -0.80).normalize(); // Night: posisi bulan
    }
  }

  // Pass 1A: Merender kedalaman objek (jalan, halte, mobil) dari sudut pandang cahaya ke shadowMap
  void renderShadowMap(State s, Geometry geo, Animation anim) {
    PVector sunDir = getSunDirection(s);
    PVector target = new PVector(0, 0, -500);
    PVector lightPos = PVector.add(target, PVector.mult(sunDir, 1200));

    shadowMap.beginDraw();
    shadowMap.background(255, 255, 255);
    shadowMap.noLights();
    // Proyeksi ortografis digunakan karena sinar matahari/bulan bersifat sejajar (directional)
    shadowMap.ortho(-900, 900, -900, 900, 10, 3200);
    shadowMap.camera(lightPos.x, lightPos.y, lightPos.z, target.x, target.y, target.z, 0, 1, 0);

    // Menyimpan matriks projection * modelview kamera cahaya untuk proyeksi bayangan di sceneShader
    lightVP = ((PGraphicsOpenGL) shadowMap).projmodelview.get();

    shadowMap.shader(shadowShader);
    geo.renderEnvironmentTo(shadowMap, s, anim);
    geo.renderCarTo(shadowMap, s); // Parameter s diteruskan agar bayangan roda ikut berputar
    shadowMap.resetShader();
    shadowMap.endDraw();
  }

  // Pass 1B: Merender pantulan langit dan siluet kota secara terbalik ke reflectionBuffer untuk shader air
  void renderReflection(State s, Geometry geo, Interaction ui) {
    PVector sunDir = getSunDirection(s);
    float t = millis() / 1000.0;

    reflectionBuffer.beginDraw();
    reflectionBuffer.background(0);
    reflectionBuffer.perspective(PI / 3.0, float(width) / float(height), 1.0, 6000.0);
    ui.applyCameraTo(reflectionBuffer, s);

    // Merender langit terbalik vertikal (uFlipY = -1.0)
    skyShader.set("uTimeMode", s.timeMode);
    skyShader.set("uTime", t);
    skyShader.set("uSunDir", sunDir.x, sunDir.y, sunDir.z);
    skyShader.set("uFlipY", -1.0);

    reflectionBuffer.noLights();
    reflectionBuffer.hint(DISABLE_DEPTH_MASK);
    reflectionBuffer.shader(skyShader);
    reflectionBuffer.shape(geo.skyDome);
    reflectionBuffer.resetShader();
    reflectionBuffer.hint(ENABLE_DEPTH_MASK);

    // Mencerminkan geometri skyline terhadap bidang permukaan air (Y = WATER_Y)
    if (geo.skylineBackdrop != null) {
      reflectionBuffer.pushMatrix();
      reflectionBuffer.translate(0, geo.WATER_Y, 0);
      reflectionBuffer.scale(1, -1, 1);
      reflectionBuffer.translate(0, -geo.WATER_Y, 0);

      skylineShader.set("uTimeMode", s.timeMode);
      reflectionBuffer.shader(skylineShader);
      geo.skylineBackdrop.setTint(color(255));
      reflectionBuffer.shape(geo.skylineBackdrop);
      reflectionBuffer.resetShader();
      reflectionBuffer.popMatrix();
    }

    reflectionBuffer.endDraw();
  }

  // Merender bola langit (skyDome) pada latar paling belakang tanpa menulis ke depth buffer
  void drawSky(State s) {
    background(0);
    PVector sunDir = getSunDirection(s);

    skyShader.set("uTimeMode", s.timeMode);
    skyShader.set("uTime", millis() / 1000.0);
    skyShader.set("uSunDir", sunDir.x, sunDir.y, sunDir.z);
    skyShader.set("uFlipY", 1.0);

    pushStyle();
    noLights();
    hint(DISABLE_DEPTH_MASK);
    shader(skyShader);
    shape(geo.skyDome);
    resetShader();
    hint(ENABLE_DEPTH_MASK);
    popStyle();
  }

  // Mengirim parameter refleksi, gelombang, dan arah cahaya lalu mengaktifkan shader permukaan air
  void beginWater(State s) {
    PVector sunView = toViewDir(getSunDirection(s));
    PVector upView  = toViewDir(new PVector(0, -1, 0));

    waterShader.set("uReflectionTex", reflectionBuffer);
    waterShader.set("uResolution", float(width), float(height));
    waterShader.set("uTimeMode", s.timeMode);
    waterShader.set("uTime", millis() / 1000.0);
    waterShader.set("uScrollZ", s.terrainScrollZ);
    waterShader.set("uSunDirView", sunView.x, sunView.y, sunView.z);
    waterShader.set("uUpDirView", upView.x, upView.y, upView.z);

    noLights();
    shader(waterShader);
  }

  void endWater() {
    resetShader();
  }

  // Mengaktifkan shader utama untuk objek 3D (objectType: 0 = jalan/lingkungan, 1 = mobil AE86)
  void beginScene(State s, int objectType) {
    PVector sunView  = toViewDir(getSunDirection(s));
    PVector upView   = toViewDir(new PVector(0, -1, 0));
    PVector headPos  = toViewPos(new PVector(25, -14, -48));
    PVector headDir  = toViewDir(new PVector(0, 0.16, -1));
    PVector tailPos  = toViewPos(new PVector(25, -14, 48));

    sceneShader.set("uShadowMap", shadowMap);
    sceneShader.set("uInvView", invViewMat);
    sceneShader.set("uLightVP", lightVP);
    sceneShader.set("uTimeMode", s.timeMode);
    sceneShader.set("uObjectType", objectType);
    sceneShader.set("uHeadlightOn", s.headLightOn ? 1 : 0);
    sceneShader.set("uBraking", s.isBrakePressed ? 1 : 0);
    sceneShader.set("uSunDirView", sunView.x, sunView.y, sunView.z);
    sceneShader.set("uUpDirView", upView.x, upView.y, upView.z);
    sceneShader.set("uHeadPosView", headPos.x, headPos.y, headPos.z);
    sceneShader.set("uHeadDirView", headDir.x, headDir.y, headDir.z);
    sceneShader.set("uTailPosView", tailPos.x, tailPos.y, tailPos.z);

    shader(sceneShader);
  }

  void endScene() {
    resetShader();
  }

  // Merender papan tekstur jurusan PNJ pada segmen penanda yang sedang terlihat oleh kamera
  void renderPenandaSigns(State s, Geometry geo, Animation anim) {
    noLights();
    int behindSegs = (s.camMode == 0) ? 2 : geo.VIEW_BEHIND_ORBIT;
    for (int i = -behindSegs; i <= geo.VIEW_AHEAD_SEGS; i++) {
      long worldSegIndex = s.passedSegments + i;
      if (!anim.isHalteSegment(worldSegIndex)) {
        int jurusanIdx = anim.getPenandaJurusan(worldSegIndex);
        if (jurusanIdx >= 0 && jurusanIdx < penandaSignTex.length) {
          float zPos = -i * s.SEGMENT_LEN + s.terrainScrollZ;
          geo.drawPenandaBoard(zPos, penandaSignTex[jurusanIdx]);
        }
      }
    }
  }

  // Mengaktifkan shader skyline untuk kabut atmosferik dan lampu jendela kota saat malam hari
  void beginSkyline(State s) {
    noLights();
    skylineShader.set("uTimeMode", s.timeMode);
    shader(skylineShader);
  }

  void endSkyline() {
    resetShader();
  }
}
