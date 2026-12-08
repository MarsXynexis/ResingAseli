// [Anggota 1 - Geometri]: Load .obj jalan & halte serta endless spawner berbasis State
class Geometry {
  PShape carBody;
  PShape wheel;
  PShape roadSegment;
  PShape roadModel;
  PShape treeTrunk;
  PShape treeCrown;
  PShape celestialBody;
  PShape halteModel;

  // Skala 1 meter = 20 unit Processing (jalan biasa.obj panjang 10m -> 200 = State.SEGMENT_LEN)
  final float UNITS_PER_METER = 20.0;
  final float ROAD_OFFSET_X = 5.25 * UNITS_PER_METER;       // Geser jalur kiri tepat di X = 0 (bawah mobil)
  final float ROAD_OFFSET_Y = 0.336969 * UNITS_PER_METER;   // Permukaan aspal tepat di Y = 0
  final float HALTE_OFFSET_X = -124.0;                      // Sisi trotoar kiri luar kanstin (-83)
  final float HALTE_GROUND_Y = 0.018197 * UNITS_PER_METER;  // Alas halte sejajar level permukaan aspal Y = 0

  final float HALTE_MIN_GAP_M = 100.0;
  final float HALTE_MAX_GAP_M = 200.0;
  final float VIEW_AHEAD_M = 160.0;
  final float REMOVE_BEHIND_M = 25.0;

  // Pelacakan jarak tempuh endless dari s.terrainScrollZ (tanpa mengubah State/Animation)
  boolean scrollInitialized = false;
  float prevScrollZ = 0;
  long passedSegments = 0;

  ArrayList<Double> haltePositionsM = new ArrayList<Double>();
  double nextHalteMeter = 0;

  Geometry() {
    carBody = createShape(BOX, 46, 20, 92);
    wheel = createShape(BOX, 8, 22, 22);

    // Dummy placeholder agar shading.pde (setTexture/setFill) tidak error & tidak menimpa tekstur .mtl dari roadModel
    roadSegment = createShape(BOX, 1, 1, 1);

    roadModel = loadShape("Terrain/jalan_biasa.obj");
    if (roadModel == null) {
      roadModel = createShape(BOX, 240, 4, 200);
    } else {
      // Fallback langsung dari Terrain/ agar tetap tampil meski .mtl tertimpa re-export Blender
      PImage roadTex = loadImage("Terrain/rumput_tes.png");
      if (roadTex == null) {
        roadTex = loadImage("Terrain/rumput tes.png");
      }
      if (roadTex != null) {
        roadModel.setTexture(roadTex);
        roadModel.setTint(color(255));
      }
    }

    halteModel = loadShape("Terrain/halte.obj");

    // Dummy placeholder agar shading.pde (setFill) tidak error/NPE sebelum diupdate; tidak dirender
    treeTrunk = createShape(BOX, 1, 1, 1);
    treeCrown = createShape(BOX, 1, 1, 1);
    celestialBody = createShape(SPHERE, 28);

    // Jadwalkan halte pertama di antara 100m - 200m di depan mobil
    nextHalteMeter = random(HALTE_MIN_GAP_M, HALTE_MAX_GAP_M);
    ensureUpcomingHaltes(0.0);
  }

  void render(State s) {
    double totalMeters = updateDistanceMeters(s);
    ensureUpcomingHaltes(totalMeters);

    renderEnvironment(s, totalMeters);
    renderCar(s);
  }

  double updateDistanceMeters(State s) {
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

    double totalUnits = passedSegments * (double) s.SEGMENT_LEN + s.terrainScrollZ;
    return totalUnits / UNITS_PER_METER;
  }

  void ensureUpcomingHaltes(double currentMeters) {
    while (nextHalteMeter <= currentMeters + VIEW_AHEAD_M) {
      haltePositionsM.add(nextHalteMeter);
      println("[Geometry] Halte spawn di " + nf((float) nextHalteMeter, 0, 1) + " m");
      nextHalteMeter += random(HALTE_MIN_GAP_M, HALTE_MAX_GAP_M);
    }
    while (haltePositionsM.size() > 0 && haltePositionsM.get(0) < currentMeters - REMOVE_BEHIND_M) {
      haltePositionsM.remove(0);
    }
  }

  void renderEnvironment(State s, double totalMeters) {
    // Matahari (Siang) atau Bulan (Malam)
    pushMatrix();
    translate(180, -240, -950);
    celestialBody.setFill(s.isNightMode ? color(220, 230, 255) : color(255, 220, 80));
    shape(celestialBody);
    popMatrix();

    // Looping segmen jalan .obj
    for (int i = -2; i <= 16; i++) {
      float zPos = -i * s.SEGMENT_LEN + s.terrainScrollZ;

      // Segmen jalan_biasa.obj (Blender X=10m -> Z=200 unit, +Y up -> -Y up)
      pushMatrix();
      translate(ROAD_OFFSET_X, ROAD_OFFSET_Y, zPos);
      rotateZ(PI);
      rotateY(HALF_PI);
      scale(UNITS_PER_METER);
      shape(roadModel);
      popMatrix();
    }

    // Render semua halte yang masuk jarak pandang kamera
    if (halteModel != null) {
      for (int i = 0; i < haltePositionsM.size(); i++) {
        double hMeter = haltePositionsM.get(i);
        float zPos = (float) ((totalMeters - hMeter) * UNITS_PER_METER);
        if (zPos > -3400 && zPos < 500) {
          pushMatrix();
          translate(HALTE_OFFSET_X, HALTE_GROUND_Y, zPos);
          rotateZ(PI);
          scale(UNITS_PER_METER);
          shape(halteModel);
          popMatrix();
        }
      }
    }
  }

  void renderCar(State s) {
    pushMatrix();
    translate(0, -18, 0);
    shape(carBody);

    // 4 Roda Berputar Lurus (Tanpa Steering)
    drawWheel(-25, 7, -28, s.wheelAngle);
    drawWheel( 25, 7, -28, s.wheelAngle);
    drawWheel(-25, 7,  28, s.wheelAngle);
    drawWheel( 25, 7,  28, s.wheelAngle);
    popMatrix();
  }

  void drawWheel(float x, float y, float z, float spin) {
    pushMatrix();
    translate(x, y, z);
    rotateX(spin);
    shape(wheel);
    popMatrix();
  }
}
