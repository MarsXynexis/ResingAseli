class Geometry {
  PShape carBodyModel;
  PShape[] wheelModels = new PShape[4];
  PVector[] wheelPivots = new PVector[4];

  PShape roadModel;
  PShape halteModel;
  PShape penandaModel;
  PShape skylineBackdrop;
  PShape waterPlane;
  PShape skyDome;

  final float UNITS_PER_METER = 20.0;
  final float ROAD_OFFSET_X = 5.05 * UNITS_PER_METER;
  final float ROAD_OFFSET_Y = 0.025 * UNITS_PER_METER;
  final float CAR_SCALE = 26.0;
  final float WATER_Y = 24.0;

  final int VIEW_BEHIND_ORBIT = 10;
  final int VIEW_AHEAD_SEGS = 14;

  Geometry() {
    sphereDetail(36);
    skyDome = createShape(SPHERE, 2600);
    skyDome.setStroke(false);
    skyDome.setFill(color(255));

    loadCarModel("Terrain/mobil_AE68.obj");

    roadModel = loadAndBake("Terrain/Bush_jalan.obj", false);
    if (roadModel == null) {
      roadModel = createShape(BOX, 240, 4, 200);
    }

    halteModel = loadAndBake("Terrain/Halte_jalan.obj", false);
    if (halteModel == null) halteModel = roadModel;

    penandaModel = loadAndBake("Terrain/Penanda_fakulsas.obj", false);
    if (penandaModel == null) penandaModel = roadModel;

    waterPlane = createWaterPlane();
  }

  void loadCarModel(String path) {
    PShape rawCar = loadShape(path);
    if (rawCar == null) return;

    // Unwrap jika exporter OBJ membungkus seluruh part dalam 1 group induk
    if (rawCar.getChildCount() == 1 && rawCar.getChild(0).getChildCount() > 1) {
      rawCar = rawCar.getChild(0);
    }

    PShape bodyGroup = createShape(GROUP);
    int wheelIdx = 0;

    for (int i = 0; i < rawCar.getChildCount(); i++) {
      PShape child = rawCar.getChild(i);
      String name = (child.getName() != null) ? child.getName() : "";
      String lower = name.toLowerCase();

      if ((lower.contains("circle") || lower.contains("wheel") || lower.contains("ban") || lower.contains("roda")) && wheelIdx < 4) {
        wheelModels[wheelIdx] = bakeObjColors(child, false);
        wheelPivots[wheelIdx] = computeShapeCenter(wheelModels[wheelIdx]);
        wheelIdx++;
      } else {
        bodyGroup.addChild(child);
      }
    }

    if (bodyGroup.getChildCount() > 0) {
      carBodyModel = bakeObjColors(bodyGroup, true);
    } else {
      carBodyModel = bakeObjColors(rawCar, true);
    }
  }

  PShape loadAndBake(String path, boolean smoothNormals) {
    PShape raw = loadShape(path);
    if (raw == null) return null;
    return bakeObjColors(raw, smoothNormals);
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

  void buildSkylineBackdrop(PImage tex) {
    if (tex == null) return;
    PShape grp = createShape(GROUP);
    float yTop = -560;
    float yBot = 90;
    float xLim = 2400;
    float zLim = 3000;

    addTiledWall(grp, tex, -xLim, xLim, yTop, yBot, -zLim, -zLim, 3);
    addTiledWall(grp, tex,  xLim, -xLim, yTop, yBot, zLim,  zLim, 3);
    addTiledWall(grp, tex, -xLim, -xLim, yTop, yBot,  zLim, -zLim, 3);
    addTiledWall(grp, tex,  xLim,  xLim, yTop, yBot, -zLim,  zLim, 3);
    skylineBackdrop = grp;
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

  void renderWater() {
    if (waterPlane != null) shape(waterPlane);
  }

  void renderSkyline() {
    if (skylineBackdrop != null) {
      skylineBackdrop.setTint(color(255));
      shape(skylineBackdrop);
    }
  }

  void renderEnvironment(State s, Animation anim) {
    renderEnvironmentTo(g, s, anim);
  }

  void renderEnvironmentTo(PGraphics pg, State s, Animation anim) {
    int behindSegs = (s.camMode == 0) ? 2 : VIEW_BEHIND_ORBIT;
    for (int i = -behindSegs; i <= VIEW_AHEAD_SEGS; i++) {
      float zPos = -i * s.SEGMENT_LEN + s.terrainScrollZ;
      long worldSegIndex = s.passedSegments + i;

      boolean isHalte = anim.isHalteSegment(worldSegIndex);
      boolean isPenanda = !isHalte && anim.getPenandaJurusan(worldSegIndex) >= 0;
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

  void drawPenandaBoard(float zPos, PImage tex) {
    if (tex == null) return;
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
    texture(tex);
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

  void renderCarTo(PGraphics pg, State s) {
    if (carBodyModel == null) return;

    pg.pushMatrix();
    pg.translate(-2.9174 * CAR_SCALE, 1.5014 * CAR_SCALE, -0.0955 * CAR_SCALE);
    pg.rotateZ(PI);
    pg.scale(CAR_SCALE);

    pg.shape(carBodyModel);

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
