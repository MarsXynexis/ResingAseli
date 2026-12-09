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
  float carFrontZ = -1.28, carCenterX = -2.9174, carPopUpTopY = 2.02;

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

  class ObjFace {
    int[] vIdx;
    int[] nIdx;
    int col;
    ObjFace(int[] vIdx, int[] nIdx, int col) {
      this.vIdx = vIdx;
      this.nIdx = nIdx;
      this.col = col;
    }
  }

  void loadCarModel(String path) {
    String[] lines = loadStrings(path);
    if (lines == null) return;

    int slash = path.lastIndexOf('/');
    String dir = (slash >= 0) ? path.substring(0, slash + 1) : "";

    HashMap<String, Integer> mtlColors = new HashMap<String, Integer>();
    ArrayList<PVector> verts = new ArrayList<PVector>();
    ArrayList<PVector> norms = new ArrayList<PVector>();
    ArrayList<ObjFace> bodyFaces = new ArrayList<ObjFace>();
    HashMap<String, ArrayList<ObjFace>> wheelFaces = new HashMap<String, ArrayList<ObjFace>>();
    ArrayList<String> wheelOrder = new ArrayList<String>();

    String currentObj = "Cube";
    int currentCol = color(210);

    for (String rawLine : lines) {
      String line = rawLine.trim();
      if (line.isEmpty() || line.startsWith("#")) continue;

      if (line.startsWith("mtllib ")) {
        String[] mtlLines = loadStrings(dir + line.substring(7).trim());
        if (mtlLines != null) {
          String curMtl = null;
          for (String mRaw : mtlLines) {
            String mLine = mRaw.trim();
            if (mLine.startsWith("newmtl ")) {
              curMtl = mLine.substring(7).trim();
            } else if (mLine.startsWith("Kd ") && curMtl != null) {
              String[] kd = splitTokens(mLine);
              if (kd.length >= 4) {
                mtlColors.put(curMtl, color(
                  float(kd[1]) * 255.0,
                  float(kd[2]) * 255.0,
                  float(kd[3]) * 255.0
                ));
              }
            }
          }
        }
      } else if (line.startsWith("v ")) {
        String[] tok = splitTokens(line);
        if (tok.length >= 4) {
          verts.add(new PVector(float(tok[1]), float(tok[2]), float(tok[3])));
        }
      } else if (line.startsWith("vn ")) {
        String[] tok = splitTokens(line);
        if (tok.length >= 4) {
          norms.add(new PVector(float(tok[1]), float(tok[2]), float(tok[3])));
        }
      } else if (line.startsWith("o ") || line.startsWith("g ")) {
        currentObj = line.substring(2).trim();
      } else if (line.startsWith("usemtl ")) {
        String mName = line.substring(7).trim();
        if (mtlColors.containsKey(mName)) {
          currentCol = mtlColors.get(mName);
      } } else if (line.startsWith("usemtl ")) {
        String mName = line.substring(7).trim();
        String mLow = mName.toLowerCase();
        if (mLow.contains("lamp") || mLow.contains("light") || mLow.contains("lampu") || mLow.contains("head") || mLow.contains("glass") || mLow.contains("kaca")) {
          currentCol = color(252, 248, 220);
        } else if (mtlColors.containsKey(mName)) {
          currentCol = mtlColors.get(mName);
        } else if (mLow.contains("ban") || mLow.contains("tire") || mLow.contains("rubber") || mLow.contains("black") || mLow.contains("hitam")) {
          currentCol = color(24, 26, 30);
        } else if (mLow.contains("velg") || mLow.contains("rim") || mLow.contains("blue") || mLow.contains("biru")) {
          currentCol = color(45, 95, 195);
        }
      } else if (line.startsWith("f ")) {
        String[] tok = splitTokens(line);
        int n = tok.length - 1;
        if (n < 3) continue;

        int[] vIdx = new int[n];
        int[] nIdx = new int[n];
        for (int k = 0; k < n; k++) {
          String[] p = split(tok[k + 1], '/');
          int vi = Integer.parseInt(p[0]);
          vIdx[k] = (vi < 0) ? verts.size() + vi : vi - 1;
          if (p.length >= 3 && p[2].length() > 0) {
            int ni = Integer.parseInt(p[2]);
            nIdx[k] = (ni < 0) ? norms.size() + ni : ni - 1;
          } else {
            nIdx[k] = -1;
          }
        }

        ObjFace face = new ObjFace(vIdx, nIdx, currentCol);
        String low = currentObj.toLowerCase();
        if (low.contains("circle") || low.contains("wheel") || low.contains("ban") || low.contains("roda")) {
          ArrayList<ObjFace> list = wheelFaces.get(currentObj);
          if (list == null) {
            list = new ArrayList<ObjFace>();
            wheelFaces.put(currentObj, list);
            wheelOrder.add(currentObj);
          }
          list.add(face);
        } else {
          bodyFaces.add(face);
        }
      }
    }

    carBodyModel = buildObjShape(bodyFaces, verts, norms, true, null, 0);

    float minBodyZ = Float.MAX_VALUE;
    float sumX = 0, maxNoseY = -Float.MAX_VALUE;
    int noseCount = 0;
    for (int i = 0; i < carBodyModel.getVertexCount(); i++) {
      PVector v = carBodyModel.getVertex(i);
      if (v.z < minBodyZ) minBodyZ = v.z;
    }
    for (int i = 0; i < carBodyModel.getVertexCount(); i++) {
      PVector v = carBodyModel.getVertex(i);
      if (v.z < minBodyZ + 0.35) {
        sumX += v.x;
        if (v.y > maxNoseY) maxNoseY = v.y;
        noseCount++;
      }
    }
    if (minBodyZ < Float.MAX_VALUE) carFrontZ = minBodyZ;
    if (noseCount > 0) carCenterX = sumX / noseCount;
    if (maxNoseY > -Float.MAX_VALUE) carPopUpTopY = maxNoseY;

    int count = min(4, wheelOrder.size());
    for (int i = 0; i < count; i++) {
      ArrayList<ObjFace> wf = wheelFaces.get(wheelOrder.get(i));
      float minX = Float.MAX_VALUE, maxX = -Float.MAX_VALUE;
      float minWheelY = Float.MAX_VALUE, maxWheelY = -Float.MAX_VALUE;
      float minZ = Float.MAX_VALUE, maxZ = -Float.MAX_VALUE;

      for (ObjFace f : wf) {
        for (int vi : f.vIdx) {
          PVector v = verts.get(vi);
          if (v.x < minX) minX = v.x;
          if (v.x > maxX) maxX = v.x;
          if (v.y < minWheelY) minWheelY = v.y;
          if (v.y > maxWheelY) maxWheelY = v.y;
          if (v.z < minZ) minZ = v.z;
          if (v.z > maxZ) maxZ = v.z;
        }
      }

      PVector pivot = new PVector((minX + maxX) * 0.5, (minWheelY + maxWheelY) * 0.5, (minZ + maxZ) * 0.5);
      float radius = max((maxWheelY - minWheelY) * 0.5, (maxZ - minZ) * 0.5);
      wheelPivots[i] = pivot;
      wheelModels[i] = buildObjShape(wf, verts, norms, false, pivot, radius);
    }
    println("Body faces: " + bodyFaces.size() + " | Wheel objects: " + wheelOrder);
    for (int i = 0; i < count; i++) {
      println("Wheel[" + i + "] faces: " + wheelFaces.get(wheelOrder.get(i)).size() + " pivot: " + wheelPivots[i]);
    }
  }

    PShape buildObjShape(ArrayList<ObjFace> faces, ArrayList<PVector> verts, ArrayList<PVector> norms, boolean smooth, PVector pivot, float radius) {
    HashMap<String, PVector> normalMap = smooth ? new HashMap<String, PVector>() : null;
    pushStyle(); colorMode(RGB, 255);
    if (smooth) {
      for (ObjFace f : faces) {
        for (int k = 0; k < f.vIdx.length; k++) {
          if (f.nIdx[k] < 0 || f.nIdx[k] >= norms.size()) continue;
          PVector v = verts.get(f.vIdx[k]);
          PVector nrm = norms.get(f.nIdx[k]);
          String key = vertexKey(v);
          PVector acc = normalMap.get(key);
          if (acc == null) normalMap.put(key, nrm.copy());
          else acc.add(nrm);
        }
      }
    }

    int widthAxis = 0;
    float trueRadius = radius;
    if (pivot != null) {
      float minX = Float.MAX_VALUE, maxX = -Float.MAX_VALUE;
      float minY = Float.MAX_VALUE, maxY = -Float.MAX_VALUE;
      float minZ = Float.MAX_VALUE, maxZ = -Float.MAX_VALUE;
      for (ObjFace f : faces) {
        for (int vi : f.vIdx) {
          PVector v = verts.get(vi);
          if (v.x < minX) minX = v.x; if (v.x > maxX) maxX = v.x;
          if (v.y < minY) minY = v.y; if (v.y > maxY) maxY = v.y;
          if (v.z < minZ) minZ = v.z; if (v.z > maxZ) maxZ = v.z;
        }
      }
      float sx = maxX - minX, sy = maxY - minY, sz = maxZ - minZ;
      if (sx <= sy && sx <= sz) {
        widthAxis = 0;
        trueRadius = max(sy, sz) * 0.5;
      } else if (sy <= sx && sy <= sz) {
        widthAxis = 1;
        trueRadius = max(sx, sz) * 0.5;
      } else {
        widthAxis = 2;
        trueRadius = max(sx, sy) * 0.5;
      }
    }

    ArrayList<Integer> vertexColors = new ArrayList<Integer>();

    PShape shp = createShape();
    shp.beginShape(TRIANGLES);
    shp.noStroke();

    for (ObjFace f : faces) {
      for (int t = 1; t < f.vIdx.length - 1; t++) {
        int[] tri = { 0, t, t + 1 };
        for (int idx : tri) {
          PVector v = verts.get(f.vIdx[idx]);
          PVector nrm = (f.nIdx[idx] >= 0 && f.nIdx[idx] < norms.size())
            ? norms.get(f.nIdx[idx]).copy()
            : new PVector(0, 1, 0);

          if (normalMap != null) {
            PVector sNorm = normalMap.get(vertexKey(v));
            if (sNorm != null && sNorm.magSq() > 0.0001) {
              nrm.lerp(sNorm.copy().normalize(), 0.75);
              nrm.normalize();
            }
          }

          int c = f.col;
          if (pivot != null && trueRadius > 0.0001) {
            float d1, d2;
            if (widthAxis == 0) {
              d1 = v.y - pivot.y;
              d2 = v.z - pivot.z;
            } else if (widthAxis == 1) {
              d1 = v.x - pivot.x;
              d2 = v.z - pivot.z;
            } else {
              d1 = v.x - pivot.x;
              d2 = v.y - pivot.y;
            }

            float rRatio = sqrt(d1 * d1 + d2 * d2) / trueRadius;
            float ang = atan2(d1, d2);

            if (rRatio < 0.62) {
              float spoke = (cos(ang * 5.0) > 0.1) ? 1.0 : 0.25;
              int r = int(58 * spoke);
              int g = int(118 * spoke);
              int b = int(218 * spoke);
              c = (255 << 24) | (r << 16) | (g << 8) | b;
            } else {
              float tread = 0.85 + 0.15 * cos(ang * 14.0);
              int r = int(26 * tread);
              int g = int(28 * tread);
              int b = int(32 * tread);
              c = (255 << 24) | (r << 16) | (g << 8) | b;
            }
          }

          vertexColors.add(c);
          shp.fill(c);
          shp.normal(nrm.x, nrm.y, nrm.z);
          shp.vertex(v.x, v.y, v.z);
        }
      }
    }

    shp.endShape();

    // Tulis langsung ke buffer warna vertex OpenGL setelah endShape()
    for (int i = 0; i < vertexColors.size(); i++) {
      shp.setFill(i, vertexColors.get(i));
    }
    popStyle();
    return shp;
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
    float alpha = constrain(map(-zPos, 1600.0, 2650.0, 255, 0), 0, 255);
    if (alpha <= 1) return;

    float xL = ROAD_OFFSET_X - 23.8;
    float xR = ROAD_OFFSET_X + 23.8;
    float yT = -114.0;
    float yB = -31.8;
    float zF = zPos + 23.2;

    pushStyle();
    noStroke();
    tint(255, alpha);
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

    pg.pushStyle();
    pg.noTexture();
    pg.noTint();

    pg.pushMatrix();
    pg.translate(-2.9174 * CAR_SCALE, 1.5014 * CAR_SCALE, -0.0955 * CAR_SCALE);
    pg.rotateZ(PI);
    pg.scale(CAR_SCALE);

    pg.shape(carBodyModel);
    
    if (s != null && s.headLightOn) {
      if (s != null && s.headLightOn) {
      float lz = carFrontZ + 0.135;
      float yTop = carPopUpTopY - 0.012;
      float yBot = carPopUpTopY - 0.128;
      float cx = carCenterX;
      float innerX = 0.37;
      float outerX = 0.55;

      pg.noStroke();
      pg.fill(255, 250, 225);
      pg.beginShape(QUADS);
      // Lensa Kanan
      pg.normal(0, 0, -1);
      pg.vertex(cx - outerX, yTop, lz);
      pg.vertex(cx - innerX, yTop, lz);
      pg.vertex(cx - innerX, yBot, lz);
      pg.vertex(cx - outerX, yBot, lz);
      // Lensa Kiri
      pg.normal(0, 0, -1);
      pg.vertex(cx + innerX, yTop, lz);
      pg.vertex(cx + outerX, yTop, lz);
      pg.vertex(cx + outerX, yBot, lz);
      pg.vertex(cx + innerX, yBot, lz);
      pg.endShape();
    }
    }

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
    pg.popStyle();
  }
}
