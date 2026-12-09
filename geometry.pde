// [Anggota 1 - Geometri]: Pure Processing tanpa import library tambahan
class Geometry {
  PShape carBody;
  PShape carModel;
  PShape carBodyModel;
  PShape[] wheelModels = new PShape[4];
  PVector[] wheelPivots = new PVector[4];
  PShape wheel;
  PShape roadSegment;
  PShape roadModel;

  PShape treeTrunk;
  PShape treeCrown;
  PShape celestialBody;
  PShape halteModel;
  PShape penandaModel;
  PShape skylineBackdrop;
  PShape waterPlane;
  PImage[] penandaSignTex;

  String[] JURUSAN_PNJ = {
    "TEKNIK INFORMATIKA\n& KOMPUTER",
    "TEKNIK ELEKTRO",
    "TEKNIK MESIN",
    "TEKNIK SIPIL",
    "AKUNTANSI",
    "ADMINISTRASI NIAGA",
    "TEKNIK GRAFIKA\n& PENERBITAN"
  };
  String[] SINGKATAN_PNJ = {
    "TIK", "TE", "TM", "TS", "AK", "AN", "TGP"
  };

  final float UNITS_PER_METER = 20.0;
  final float ROAD_OFFSET_X = 5.05 * UNITS_PER_METER;
  final float ROAD_OFFSET_Y = 0.025 * UNITS_PER_METER;
  final float CAR_SCALE = 26.0;
  final float WATER_Y = 24.0;

  final int HALTE_MIN_SEG_GAP = 10;
  final int HALTE_MAX_SEG_GAP = 20;
  final int PENANDA_MIN_SEG_GAP = 6;
  final int PENANDA_MAX_SEG_GAP = 12;
  final int VIEW_BEHIND_ORBIT = 10;
  final int VIEW_AHEAD_SEGS = 14;

  boolean scrollInitialized = false;
  float prevScrollZ = 0;
  long passedSegments = 0;

  final int MAX_SPAWN_SLOTS = 8;
  long[] halteSegs = new long[MAX_SPAWN_SLOTS];
  long nextHalteSeg = 0;

  long[] penandaSegs = new long[MAX_SPAWN_SLOTS];
  int[] penandaJurusan = new int[MAX_SPAWN_SLOTS];
  long nextPenandaSeg = 0;

  Geometry() {
    carBody = createShape(BOX, 1, 1, 1);
    wheel = createShape(BOX, 1, 1, 1);
    roadSegment = createShape(BOX, 1, 1, 1);
    treeTrunk = createShape(BOX, 1, 1, 1);
    treeCrown = createShape(BOX, 1, 1, 1);
    celestialBody = createShape(SPHERE, 28);
    celestialBody.setStroke(false);

    PShape rawCar = loadShape("Terrain/mobil_AE68.obj");
    if (rawCar != null) {
      PShape bodyPart = rawCar.getChild("Cube");
      if (bodyPart != null) {
        carBodyModel = bakeObjColors(bodyPart, true); // Smooth normals untuk bodi mobil
      } else {
        carBodyModel = bakeObjColors(rawCar, true);
      }
      String[] wheelNames = {"Circle.001", "Circle.002", "Circle.003", "Circle.004"};
      for (int i = 0; i < wheelNames.length; i++) {
        PShape wheelPart = rawCar.getChild(wheelNames[i]);
        if (wheelPart != null) {
          wheelModels[i] = bakeObjColors(wheelPart, false);
          wheelPivots[i] = computeShapeCenter(wheelModels[i]);
        }
      }
    }

    roadModel = loadShape("Terrain/Jalan_Warna.obj");
    if (roadModel == null) {
      roadModel = createShape(BOX, 240, 4, 200);
    } else {
      roadModel = bakeObjColors(roadModel, false);
    }

    halteModel = loadShape("Terrain/Halte_jalan.obj");
    if (halteModel == null) {
      halteModel = roadModel;
    } else {
      halteModel = bakeObjColors(halteModel, false);
    }

    penandaModel = loadShape("Terrain/Penanda_fakulsas.obj");
    if (penandaModel == null) {
      penandaModel = roadModel;
    } else {
      penandaModel = bakeObjColors(penandaModel, false);
    }

    skylineBackdrop = createSkylineBackdrop();
    waterPlane = createWaterPlane();

    PImage logoPnj = loadImage("Terrain/Humasin_LOGO_PNJ.png");
    penandaSignTex = new PImage[JURUSAN_PNJ.length];
    for (int i = 0; i < JURUSAN_PNJ.length; i++) {
      penandaSignTex[i] = createPenandaSignTex(i, logoPnj);
    }

    for (int i = 0; i < MAX_SPAWN_SLOTS; i++) {
      halteSegs[i] = -9999;
      penandaSegs[i] = -9999;
    }

    nextHalteSeg = (long) random(HALTE_MIN_SEG_GAP, HALTE_MAX_SEG_GAP + 1);
    nextPenandaSeg = (long) random(PENANDA_MIN_SEG_GAP, PENANDA_MAX_SEG_GAP + 1);
    ensureUpcomingHaltes();
  }

  PShape createWaterPlane() {
    PShape w = createShape();
    w.beginShape(QUADS);
    w.noStroke();
    w.fill(40, 80, 120);
    w.vertex(-2500, WATER_Y, -3100);
    w.vertex( 2500, WATER_Y, -3100);
    w.vertex( 2500, WATER_Y,  2500);
    w.vertex(-2500, WATER_Y,  2500);
    w.endShape();
    return w;
  }

  void renderWater() {
    if (waterPlane != null) {
      shape(waterPlane);
    }
  }

  PShape createSkylineBackdrop() {
    PImage raw = loadImage("Terrain/city_skyline.png");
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

    PShape grp = createShape(GROUP);
    float yTop = -560;
    float yBot = 90;
    float xLim = 2400;
    float zLim = 3000;

    addTiledWall(grp, tex, -xLim, xLim, yTop, yBot, -zLim, -zLim, 3);
    addTiledWall(grp, tex,  xLim, -xLim, yTop, yBot, zLim,  zLim, 3);
    addTiledWall(grp, tex, -xLim, -xLim, yTop, yBot,  zLim, -zLim, 3);
    addTiledWall(grp, tex,  xLim,  xLim, yTop, yBot, -zLim,  zLim, 3);
    return grp;
  }

  PShape bakeObjColors(PShape src, boolean smoothNormals) {
    if (src.getChildCount() == 0) {
      src.setStroke(false);
      return src;
    }

    HashMap<String, PVector> normalMap = smoothNormals ? new HashMap<String, PVector>() : null;
    if (smoothNormals) {
      collectSmoothNormals(src, normalMap);
    }

    PShape merged = createShape();
    merged.beginShape(TRIANGLES);
    merged.noStroke();
    appendChildrenTriangles(src, merged, normalMap);
    merged.endShape();
    return merged;
  }

  String vertexKey(PVector v) {
    return round(v.x * 1000.0) + "_" + round(v.y * 1000.0) + "_" + round(v.z * 1000.0);
  }

  void collectSmoothNormals(PShape node, HashMap<String, PVector> normalMap) {
    int count = node.getChildCount();
    if (count > 0) {
      for (int i = 0; i < count; i++) {
        collectSmoothNormals(node.getChild(i), normalMap);
      }
      return;
    }
    int n = node.getVertexCount();
    for (int i = 0; i < n; i++) {
      PVector v = node.getVertex(i);
      PVector nrm = node.getNormal(i);
      String key = vertexKey(v);
      PVector acc = normalMap.get(key);
      if (acc == null) {
        normalMap.put(key, nrm.copy());
      } else {
        acc.add(nrm);
      }
    }
  }

  void appendChildrenTriangles(PShape node, PShape merged, HashMap<String, PVector> normalMap) {
    int count = node.getChildCount();
    if (count > 0) {
      for (int i = 0; i < count; i++) {
        appendChildrenTriangles(node.getChild(i), merged, normalMap);
      }
      return;
    }
    int n = node.getVertexCount();
    if (n < 3) return;
    for (int t = 1; t < n - 1; t++) {
      emitVertex(node, merged, 0, normalMap);
      emitVertex(node, merged, t, normalMap);
      emitVertex(node, merged, t + 1, normalMap);
    }
  }

  PVector computeShapeCenter(PShape s) {
    if (s == null || s.getVertexCount() == 0) {
      return new PVector(0, 0, 0);
    }

    float minX = Float.MAX_VALUE, maxX = -Float.MAX_VALUE;
    float minY = Float.MAX_VALUE, maxY = -Float.MAX_VALUE;
    float minZ = Float.MAX_VALUE, maxZ = -Float.MAX_VALUE;

    for (int i = 0; i < s.getVertexCount(); i++) {
      PVector v = s.getVertex(i);
      if (v.x < minX) minX = v.x;
      if (v.x > maxX) maxX = v.x;
      if (v.y < minY) minY = v.y;
      if (v.y > maxY) maxY = v.y;
      if (v.z < minZ) minZ = v.z;
      if (v.z > maxZ) maxZ = v.z;
    }

    return new PVector(
      (minX + maxX) * 0.5,
      (minY + maxY) * 0.5,
      (minZ + maxZ) * 0.5
    );
  }

  void emitVertex(PShape src, PShape dst, int idx, HashMap<String, PVector> normalMap) {
    PVector v = src.getVertex(idx);
    PVector nrm = src.getNormal(idx).copy();
    if (normalMap != null) {
      PVector smooth = normalMap.get(vertexKey(v));
      if (smooth != null && smooth.magSq() > 0.0001) {
        PVector sNorm = smooth.copy().normalize();
        nrm.lerp(sNorm, 0.75);
        nrm.normalize();
      }
    }
    dst.fill(src.getFill(idx));
    dst.normal(nrm.x, nrm.y, nrm.z);
    dst.vertex(v.x, v.y, v.z);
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

  void updateSegments(State s) {
    updatePassedSegments(s);
    ensureUpcomingHaltes();
  }

  void renderSkyline() {
    if (skylineBackdrop != null) {
      skylineBackdrop.setTint(color(255));
      shape(skylineBackdrop);
    }
  }

  void drawFPS(State s) {
    pushMatrix();
    pushStyle();
    camera();
    hint(DISABLE_DEPTH_TEST);
    fill(s.timeMode == 0 ? 20 : 255);
    textAlign(RIGHT, TOP);
    textSize(14);
    text("FPS: " + int(frameRate), width - 20, 20);
    hint(ENABLE_DEPTH_TEST);
    popStyle();
    popMatrix();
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

  boolean isHalteSegment(long seg) {
    for (int i = 0; i < MAX_SPAWN_SLOTS; i++) {
      if (halteSegs[i] == seg) return true;
    }
    return false;
  }

  int getPenandaJurusan(long seg) {
    for (int i = 0; i < MAX_SPAWN_SLOTS; i++) {
      if (penandaSegs[i] == seg) return penandaJurusan[i];
    }
    return -1;
  }

  void ensureUpcomingHaltes() {
    while (nextHalteSeg <= passedSegments + VIEW_AHEAD_SEGS) {
      for (int i = 0; i < MAX_SPAWN_SLOTS - 1; i++) {
        halteSegs[i] = halteSegs[i + 1];
      }
      halteSegs[MAX_SPAWN_SLOTS - 1] = nextHalteSeg;
      println("[Geometry] Halte_jalan spawn di " + (nextHalteSeg * 10) + " m (segmen " + nextHalteSeg + ")");
      nextHalteSeg += (long) random(HALTE_MIN_SEG_GAP, HALTE_MAX_SEG_GAP + 1);
    }

    while (nextPenandaSeg <= passedSegments + VIEW_AHEAD_SEGS) {
      if (isHalteSegment(nextPenandaSeg)) {
        nextPenandaSeg++;
      }
      int idx = (int) random(JURUSAN_PNJ.length);
      for (int i = 0; i < MAX_SPAWN_SLOTS - 1; i++) {
        penandaSegs[i] = penandaSegs[i + 1];
        penandaJurusan[i] = penandaJurusan[i + 1];
      }
      penandaSegs[MAX_SPAWN_SLOTS - 1] = nextPenandaSeg;
      penandaJurusan[MAX_SPAWN_SLOTS - 1] = idx;
      println("[Geometry] Penanda PNJ [" + SINGKATAN_PNJ[idx] + "] spawn di " + (nextPenandaSeg * 10) + " m");
      nextPenandaSeg += (long) random(PENANDA_MIN_SEG_GAP, PENANDA_MAX_SEG_GAP + 1);
    }
  }

  void renderEnvironment(State s) {
    renderEnvironmentTo(g, s);
  }

  void renderEnvironmentTo(PGraphics pg, State s) {
    int behindSegs = (s.camMode == 0) ? 2 : VIEW_BEHIND_ORBIT;
    for (int i = -behindSegs; i <= VIEW_AHEAD_SEGS; i++) {
      float zPos = -i * s.SEGMENT_LEN + s.terrainScrollZ;
      long worldSegIndex = passedSegments + i;

      boolean isHalte = isHalteSegment(worldSegIndex);
      boolean isPenanda = !isHalte && getPenandaJurusan(worldSegIndex) >= 0;
      PShape segShape = isHalte ? halteModel : (isPenanda ? penandaModel : roadModel);

      pg.pushMatrix();
      pg.translate(ROAD_OFFSET_X, ROAD_OFFSET_Y, zPos);
      pg.rotateZ(PI);
      pg.rotateY(HALF_PI);
      pg.scale(UNITS_PER_METER);
      pg.shape(segShape);
      pg.popMatrix();
    }
  }

  void renderVisiblePenandaSigns(State s) {
    noLights();
    int behindSegs = (s.camMode == 0) ? 2 : VIEW_BEHIND_ORBIT;
    for (int i = -behindSegs; i <= VIEW_AHEAD_SEGS; i++) {
      long worldSegIndex = passedSegments + i;
      if (!isHalteSegment(worldSegIndex)) {
        int jurusanIdx = getPenandaJurusan(worldSegIndex);
        if (jurusanIdx >= 0) {
          float zPos = -i * s.SEGMENT_LEN + s.terrainScrollZ;
          drawPenandaText(zPos, jurusanIdx);
        }
      }
    }
  }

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

  void drawPenandaText(float zPos, int idx) {
    if (penandaSignTex == null || idx < 0 || idx >= penandaSignTex.length) return;
    float xL = ROAD_OFFSET_X - 23.8;
    float xR = ROAD_OFFSET_X + 23.8;
    float yT = -114.0;
    float yB = -31.8;
    float zF = zPos + 23.2;

    pushStyle();
    noStroke();
    tint(255);
    beginShape(QUADS);
    textureMode(NORMAL);
    texture(penandaSignTex[idx]);
    vertex(xL, yT, zF, 0, 0);
    vertex(xR, yT, zF, 1, 0);
    vertex(xR, yB, zF, 1, 1);
    vertex(xL, yB, zF, 0, 1);
    endShape();
    popStyle();
  }

  void renderCar(State s) {
    renderCarTo(g, s);
  }

  void renderCarTo(PGraphics pg) {
    renderCarTo(pg, null);
  }

  void renderCarTo(PGraphics pg, State s) {
    if (carBodyModel == null) return;

    pg.pushMatrix();
    pg.translate(-2.9174 * CAR_SCALE, 1.5014 * CAR_SCALE, -0.0955 * CAR_SCALE);
    pg.rotateZ(PI);
    pg.scale(CAR_SCALE);

    // 1. Gambar bodi mobil
    pg.shape(carBodyModel);

    // 2. Gambar dan putar ke-4 roda pada porosnya masing-masing
    float angle = (s != null) ? s.wheelAngle : 0;
    for (int i = 0; i < wheelModels.length; i++) {
      if (wheelModels[i] == null || wheelPivots[i] == null) continue;
      PVector pivot = wheelPivots[i];

      pg.pushMatrix();
      pg.translate(pivot.x, pivot.y, pivot.z);
      pg.rotateX(angle);
      pg.translate(-pivot.x, -pivot.y, -pivot.z);
      pg.shape(wheelModels[i]);
      pg.popMatrix();
    }

    pg.popMatrix();
  }
}