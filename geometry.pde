// [Anggota 1 - Geometri]: Load Jalan_Warna.obj & Halte_jalan.obj (no texture) + endless spawner 100m-200m
import java.util.HashSet;

class Geometry {
  PShape carBody;
  PShape carModel;
  PShape wheel;
  PShape roadSegment;
  PShape roadModel;
  PShape treeTrunk;
  PShape treeCrown;
  PShape celestialBody;
  PShape halteModel;
  PShape skylineBackdrop;

  // Skala 1 meter = 20 unit Processing (panjang segmen 10m -> 200 = State.SEGMENT_LEN)
  final float UNITS_PER_METER = 20.0;
  final float ROAD_OFFSET_X = 5.05 * UNITS_PER_METER; // Geser jalur kiri tepat di X = 0 (bawah mobil)
  final float ROAD_OFFSET_Y = 0.025 * UNITS_PER_METER; // Permukaan aspal tepat di Y = 0
  final float CAR_SCALE = 26.0; // Skala AE86 (~4.4m panjang x 1.85m lebar) sesuai proporsi jalan & halte

  final int HALTE_MIN_SEG_GAP = 10; // 10 segmen = 100 m
  final int HALTE_MAX_SEG_GAP = 20; // 20 segmen = 200 m
  final int VIEW_BEHIND_SEGS = 20;  // 200 m ke belakang agar tidak blank saat orbit/melihat belakang
  final int VIEW_AHEAD_SEGS = 24;   // 240 m ke depan mendekati far clip plane (~5196 unit)

  // Pelacakan segmen endless dari s.terrainScrollZ (tanpa mengubah State/Animation)
  boolean scrollInitialized = false;
  float prevScrollZ = 0;
  long passedSegments = 0;

  HashSet<Long> halteSegIndices = new HashSet<Long>();
  long nextHalteSeg = 0;

  Geometry() {
    // Dummy placeholder agar shading.pde (setFill/setTexture) tidak error & tidak menimpa warna .mtl AE86/jalan
    carBody = createShape(BOX, 1, 1, 1);
    wheel = createShape(BOX, 1, 1, 1);
    roadSegment = createShape(BOX, 1, 1, 1);
    treeTrunk = createShape(BOX, 1, 1, 1);
    treeCrown = createShape(BOX, 1, 1, 1);
    celestialBody = createShape(SPHERE, 28);

    carModel = loadShape("Terrain/mobil_AE68.obj");
    if (carModel == null) {
      carModel = createShape(BOX, 46, 20, 92);
    }
    carModel.setStroke(false);

    roadModel = loadShape("Terrain/Jalan_Warna.obj");
    if (roadModel == null) {
      roadModel = createShape(BOX, 240, 4, 200);
    }
    roadModel.setStroke(false);

    halteModel = loadShape("Terrain/Halte_jalan.obj");
    if (halteModel == null) {
      halteModel = roadModel;
    }
    halteModel.setStroke(false);

    skylineBackdrop = createSkylineBackdrop();

    // Jadwalkan segmen halte pertama acak antara 100m - 200m (10 - 20 segmen)
    nextHalteSeg = (long) random(HALTE_MIN_SEG_GAP, HALTE_MAX_SEG_GAP + 1);
    ensureUpcomingHaltes();
  }

  PShape createSkylineBackdrop() {
    PImage raw = loadImage("Terrain/city_skyline.png");
    if (raw == null) return null;

    // Ubah latar putih menjadi transparan agar warna langit siang/malam dari shading.pde terlihat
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

    PShape grp = createShape(GROUP);
    float yTop = -720;
    float yBot = 100;
    float xLim = 3200;
    float zLim = 4200;

    // 4 sisi backdrop: depan, belakang, kiri, kanan (masing-masing di-tile 3x)
    addTiledWall(grp, tex, -xLim, xLim, yTop, yBot, -zLim, -zLim, 3); // Depan (-Z)
    addTiledWall(grp, tex,  xLim, -xLim, yTop, yBot, zLim,  zLim, 3); // Belakang (+Z)
    addTiledWall(grp, tex, -xLim, -xLim, yTop, yBot,  zLim, -zLim, 3); // Kiri (-X)
    addTiledWall(grp, tex,  xLim,  xLim, yTop, yBot, -zLim,  zLim, 3); // Kanan (+X)
    return grp;
  }

  void addTiledWall(PShape grp, PImage tex, float x0, float x1, float yTop, float yBot, float z0, float z1, int tiles) {
    for (int t = 0; t < tiles; t++) {
      float t0 = (float) t / tiles;
      float t1 = (float) (t + 1) / tiles;
      float tx0 = lerp(x0, x1, t0);
      float tx1 = lerp(x0, x1, t1);
      float tz0 = lerp(z0, z1, t0);
      float tz1 = lerp(z0, z1, t1);

      PShape panel = createShape();
      panel.beginShape(QUADS);
      panel.noStroke();
      panel.textureMode(NORMAL);
      panel.texture(tex);
      panel.vertex(tx0, yTop, tz0, 0, 0);
      panel.vertex(tx1, yTop, tz1, 1, 0);
      panel.vertex(tx1, yBot, tz1, 1, 1);
      panel.vertex(tx0, yBot, tz0, 0, 1);
      panel.endShape();
      grp.addChild(panel);
    }
  }

  void render(State s) {
    updatePassedSegments(s);
    ensureUpcomingHaltes();

    renderEnvironment(s);
    renderCar(s);

    if (skylineBackdrop != null) {
      noLights();
      skylineBackdrop.setTint(s.isNightMode ? color(95, 115, 155) : color(255));
      shape(skylineBackdrop);
    }
  }

  void updatePassedSegments(State s) {
    if (!scrollInitialized) {
      prevScrollZ = s.terrainScrollZ;
      scrollInitialized = true;
    }

    float deltaScroll = s.terrainScrollZ - prevScrollZ;
    if (deltaScroll < -s.SEGMENT_LEN * 0.5) {
      passedSegments++;
    } else if (deltaScroll > s.SEGMENT_LEN * 0.5) {
      passedSegments--;
    }
    prevScrollZ = s.terrainScrollZ;
  }

  void ensureUpcomingHaltes() {
    while (nextHalteSeg <= passedSegments + VIEW_AHEAD_SEGS) {
      halteSegIndices.add(nextHalteSeg);
      println("[Geometry] Halte_jalan spawn di " + (nextHalteSeg * 10) + " m (segmen " + nextHalteSeg + ")");
      nextHalteSeg += (long) random(HALTE_MIN_SEG_GAP, HALTE_MAX_SEG_GAP + 1);
    }
    halteSegIndices.removeIf(idx -> idx < passedSegments - VIEW_BEHIND_SEGS - 2);
  }

  void renderEnvironment(State s) {
    // Matahari (Siang) atau Bulan (Malam)
    pushMatrix();
    translate(180, -240, -950);
    celestialBody.setFill(s.isNightMode ? color(220, 230, 255) : color(255, 220, 80));
    shape(celestialBody);
    popMatrix();

    // Looping segmen jalan penuh depan-belakang: ganti dengan Halte_jalan.obj tiap 100m-200m
    for (int i = -VIEW_BEHIND_SEGS; i <= VIEW_AHEAD_SEGS; i++) {
      float zPos = -i * s.SEGMENT_LEN + s.terrainScrollZ;
      long worldSegIndex = passedSegments + i;
      PShape segShape = halteSegIndices.contains(worldSegIndex) ? halteModel : roadModel;

      pushMatrix();
      translate(ROAD_OFFSET_X, ROAD_OFFSET_Y, zPos);
      rotateZ(PI);
      rotateY(HALF_PI);
      scale(UNITS_PER_METER);
      shape(segShape);
      popMatrix();
    }
  }

  void renderCar(State s) {
    // AE86 menghadap -Z (depan), tengah di X = 0, bawah ban menapak aspal Y = 0 (animasi roda oleh Animation)
    pushMatrix();
    translate(-2.9174 * CAR_SCALE, 1.5014 * CAR_SCALE, -0.0955 * CAR_SCALE);
    rotateZ(PI);
    scale(CAR_SCALE);
    shape(carModel);
    popMatrix();
  }
}
