class Geometry {
  // -- 1. Daftar Model 3D & Ukuran Dasar --
  PShape carBodyModel;
  PShape[] wheelModels = new PShape[4];   // 4 model roda terpisah agar bisa berputar
  PVector[] wheelPivots = new PVector[4]; // Titik tengah (as) masing-masing roda

  PShape roadModel, halteModel, penandaModel, depanPnjModel, putModel;
  PShape skylineBackdrop, waterPlane, skyDome;

  // Pengaturan skala & posisi dunia 3D
  final float UNITS_PER_METER = 20.0;
  final float ROAD_OFFSET_X = 5.05 * UNITS_PER_METER;
  final float ROAD_OFFSET_Y = 0.025 * UNITS_PER_METER;
  final float CAR_SCALE = 26.0;
  final float WATER_Y = 24.0;
  float carFrontZ = -1.28, carCenterX = -2.9174, carPopUpTopY = 2.02; // Patokan lampu depan

  // Jumlah segmen jalan yang digambar di belakang & depan mobil
  final int VIEW_BEHIND_ORBIT = 10;
  final int VIEW_AHEAD_SEGS = 14;

  // -- 2. Constructor: Dipanggil Sekali Saat Program Mulai (dari setup) --
  Geometry() {
    sphereDetail(36);
    skyDome = createShape(SPHERE, 2600);
    skyDome.setStroke(false);
    skyDome.setFill(color(255));

    loadCarModel("Terrain/mobil_AE68.obj");

    roadModel = loadAndBake("Terrain/Bush_jalan.obj");
    if (roadModel == null) roadModel = createShape(BOX, 240, 4, 200);

    halteModel = loadAndBake("Terrain/Halte_jalan.obj");
    if (halteModel == null) halteModel = roadModel;

    penandaModel = loadAndBake("Terrain/Penanda_fakulsas.obj");
    if (penandaModel == null) penandaModel = roadModel;

    depanPnjModel = loadAndBake("Terrain/Depan_pnj.obj");
    if (depanPnjModel == null) depanPnjModel = roadModel;

    putModel = loadAndBake("Terrain/PUT.obj");
    if (putModel == null) putModel = roadModel;

    waterPlane = createWaterPlane();
  }

  // -- 3. Cetakan Data 1 Sisi (Face) dari File OBJ --
  class ObjFace {
    int[] vIdx, nIdx;
    int col;
    ObjFace(int[] vIdx, int[] nIdx, int col) {
      this.vIdx = vIdx;
      this.nIdx = nIdx;
      this.col = col;
    }
  }

  // -- 4. Muat Model Mobil (.obj & .mtl) dan Pisahkan Body vs 4 Roda --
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
        // Baca warna material dari file .mtl
        String[] mtlLines = loadStrings(dir + line.substring(7).trim());
        if (mtlLines != null) {
          String curMtl = null;
          for (String mRaw : mtlLines) {
            String mLine = mRaw.trim();
            if (mLine.startsWith("newmtl ")) curMtl = mLine.substring(7).trim();
            else if (mLine.startsWith("Kd ") && curMtl != null) {
              String[] kd = splitTokens(mLine);
              if (kd.length >= 4) {
                mtlColors.put(curMtl, color(float(kd[1]) * 255, float(kd[2]) * 255, float(kd[3]) * 255));
              }
            }
          }
        }
      } else if (line.startsWith("v ")) {
        String[] tok = splitTokens(line);
        if (tok.length >= 4) verts.add(new PVector(float(tok[1]), float(tok[2]), float(tok[3])));
      } else if (line.startsWith("vn ")) {
        String[] tok = splitTokens(line);
        if (tok.length >= 4) norms.add(new PVector(float(tok[1]), float(tok[2]), float(tok[3])));
      } else if (line.startsWith("o ") || line.startsWith("g ")) {
        currentObj = line.substring(2).trim();
      } else if (line.startsWith("usemtl ")) {
        String mName = line.substring(7).trim();
        if (mtlColors.containsKey(mName)) currentCol = mtlColors.get(mName);
      } else if (line.startsWith("f ")) {
        String[] tok = splitTokens(line);
        int n = tok.length - 1;
        if (n < 3) continue;

        int[] vIdx = new int[n], nIdx = new int[n];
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
          if (!wheelFaces.containsKey(currentObj)) {
            wheelFaces.put(currentObj, new ArrayList<ObjFace>());
            wheelOrder.add(currentObj);
          }
          wheelFaces.get(currentObj).add(face);
        } else {
          bodyFaces.add(face);
        }
      }
    }

    // Rakit body mobil jadi PShape & cari posisi moncong untuk lampu depan
    carBodyModel = buildObjShape(bodyFaces, verts, norms, true, null, 0, 0);

    float minBodyZ = Float.MAX_VALUE, sumX = 0, maxNoseY = -Float.MAX_VALUE;
    int noseCount = 0;
    for (int i = 0; i < carBodyModel.getVertexCount(); i++) {
      minBodyZ = min(minBodyZ, carBodyModel.getVertex(i).z);
    }
    for (int i = 0; i < carBodyModel.getVertexCount(); i++) {
      PVector v = carBodyModel.getVertex(i);
      if (v.z < minBodyZ + 0.35) {
        sumX += v.x;
        maxNoseY = max(maxNoseY, v.y);
        noseCount++;
      }
    }
    if (minBodyZ < Float.MAX_VALUE) carFrontZ = minBodyZ;
    if (noseCount > 0) carCenterX = sumX / noseCount;
    if (maxNoseY > -Float.MAX_VALUE) carPopUpTopY = maxNoseY;

    // Hitung titik as (pivot), sumbu lebar, & jari-jari tiap roda lalu rakit PShape-nya
    int count = min(4, wheelOrder.size());
    for (int i = 0; i < count; i++) {
      ArrayList<ObjFace> wf = wheelFaces.get(wheelOrder.get(i));
      float minX = Float.MAX_VALUE, maxX = -Float.MAX_VALUE;
      float minY = Float.MAX_VALUE, maxY = -Float.MAX_VALUE;
      float minZ = Float.MAX_VALUE, maxZ = -Float.MAX_VALUE;
      for (ObjFace f : wf) {
        for (int vi : f.vIdx) {
          PVector v = verts.get(vi);
          minX = min(minX, v.x); maxX = max(maxX, v.x);
          minY = min(minY, v.y); maxY = max(maxY, v.y);
          minZ = min(minZ, v.z); maxZ = max(maxZ, v.z);
        }
      }

      PVector pivot = new PVector((minX + maxX) * 0.5, (minY + maxY) * 0.5, (minZ + maxZ) * 0.5);
      float sx = maxX - minX, sy = maxY - minY, sz = maxZ - minZ;
      int widthAxis = (sx <= sy && sx <= sz) ? 0 : (sy <= sx && sy <= sz ? 1 : 2);
      float trueRadius = (widthAxis == 0 ? max(sy, sz) : (widthAxis == 1 ? max(sx, sz) : max(sx, sy))) * 0.5;

      wheelPivots[i] = pivot;
      wheelModels[i] = buildObjShape(wf, verts, norms, false, pivot, widthAxis, trueRadius);
    }
  }

  // -- 5. Rakit Potongan Segitiga Jadi Bentuk 3D (PShape) --
  PShape buildObjShape(ArrayList<ObjFace> faces, ArrayList<PVector> verts, ArrayList<PVector> norms,
                       boolean smooth, PVector pivot, int widthAxis, float trueRadius) {
    // Jika smooth=true (body mobil), ratakan normal tiap titik biar pantulan cahaya halus
    HashMap<String, PVector> normalMap = smooth ? new HashMap<String, PVector>() : null;
    pushStyle();
    colorMode(RGB, 255);

    if (smooth) {
      for (ObjFace f : faces) {
        for (int k = 0; k < f.vIdx.length; k++) {
          if (f.nIdx[k] < 0 || f.nIdx[k] >= norms.size()) continue;
          String key = vertexKey(verts.get(f.vIdx[k]));
          PVector nrm = norms.get(f.nIdx[k]);
          PVector acc = normalMap.get(key);
          if (acc == null) normalMap.put(key, nrm.copy());
          else acc.add(nrm);
        }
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
            ? norms.get(f.nIdx[idx]).copy() : new PVector(0, 1, 0);

          if (normalMap != null) {
            PVector sNorm = normalMap.get(vertexKey(v));
            if (sNorm != null && sNorm.magSq() > 0.0001) {
              nrm.lerp(sNorm.copy().normalize(), 0.75).normalize();
            }
          }

          // Khusus roda: warnai bagian dalam jadi velg biru (5 palang) & luar jadi ban hitam
          int c = f.col;
          if (pivot != null && trueRadius > 0.0001) {
            float d1 = (widthAxis == 0) ? (v.y - pivot.y) : (v.x - pivot.x);
            float d2 = (widthAxis == 2) ? (v.y - pivot.y) : (v.z - pivot.z);
            float rRatio = sqrt(d1 * d1 + d2 * d2) / trueRadius;
            float ang = atan2(d1, d2);

            if (rRatio < 0.62) {
              float spoke = (cos(ang * 5.0) > 0.1) ? 1.0 : 0.25;
              c = color(58 * spoke, 118 * spoke, 218 * spoke);
            } else {
              float tread = 0.85 + 0.15 * cos(ang * 14.0);
              c = color(26 * tread, 28 * tread, 32 * tread);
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
    for (int i = 0; i < vertexColors.size(); i++) shp.setFill(i, vertexColors.get(i));
    popStyle();
    return shp;
  }

  String vertexKey(PVector v) {
    return round(v.x * 1000.0) + "_" + round(v.y * 1000.0) + "_" + round(v.z * 1000.0);
  }

  // -- 6. Muat Model Lingkungan (.obj) & Buat Air / Skyline --
  PShape loadAndBake(String path) {
    PShape src = loadShape(path);
    if (src == null) return null;
    if (src.getChildCount() == 0) {
      src.setStroke(false);
      return src;
    }

    // Gabungkan semua child PShape jadi satu mesh segitiga agar render lebih ringan
    PShape merged = createShape();
    merged.beginShape(TRIANGLES);
    merged.noStroke();
    appendTriangles(src, merged);
    merged.endShape();
    return merged;
  }

  void appendTriangles(PShape node, PShape dst) {
    int count = node.getChildCount();
    if (count > 0) {
      for (int i = 0; i < count; i++) appendTriangles(node.getChild(i), dst);
      return;
    }
    int n = node.getVertexCount();
    for (int t = 1; t < n - 1; t++) {
      int[] tri = { 0, t, t + 1 };
      for (int idx : tri) {
        PVector v = node.getVertex(idx);
        PVector nrm = node.getNormal(idx);
        dst.fill(node.getFill(idx));
        dst.normal(nrm.x, nrm.y, nrm.z);
        dst.vertex(v.x, v.y, v.z);
      }
    }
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

  // Buat 4 dinding keliling untuk gambar gedung kota (skyline) di kejauhan
  void buildSkylineBackdrop(PImage tex) {
    if (tex == null) return;
    PShape grp = createShape(GROUP);
    float yTop = -560, yBot = 90, xLim = 2400, zLim = 3000;
    addTiledWall(grp, tex, -xLim,  xLim, yTop, yBot, -zLim, -zLim, 3);
    addTiledWall(grp, tex,  xLim, -xLim, yTop, yBot,  zLim,  zLim, 3);
    addTiledWall(grp, tex, -xLim, -xLim, yTop, yBot,  zLim, -zLim, 3);
    addTiledWall(grp, tex,  xLim,  xLim, yTop, yBot, -zLim,  zLim, 3);
    skylineBackdrop = grp;
  }

  void addTiledWall(PShape grp, PImage tex, float x0, float x1, float yTop, float yBot, float z0, float z1, int tiles) {
    for (int t = 0; t < tiles; t++) {
      float t0 = (float) t / tiles, t1 = (float) (t + 1) / tiles;
      float tx0 = lerp(x0, x1, t0), tx1 = lerp(x0, x1, t1);
      float tz0 = lerp(z0, z1, t0), tz1 = lerp(z0, z1, t1);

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

  // -- 7. Gambar Air & Skyline ke Layar (dipanggil di draw) --
  void renderWater() {
    if (waterPlane != null) shape(waterPlane);
  }

  void renderSkyline() {
    if (skylineBackdrop != null) {
      skylineBackdrop.setTint(color(255));
      shape(skylineBackdrop);
    }
  }

  // -- 8. Gambar Jalan & Bangunan Berulang (Endless Road) --
  void renderEnvironment(State s, Animation anim) {
    renderEnvironmentTo(g, s, anim);
  }

  void renderEnvironmentTo(PGraphics pg, State s, Animation anim) {
    int behindSegs = (s.camMode == 0) ? 2 : VIEW_BEHIND_ORBIT;
    for (int i = -behindSegs - 2; i <= VIEW_AHEAD_SEGS; i++) {
      float zPos = -i * s.SEGMENT_LEN + s.terrainScrollZ;
      long worldSegIndex = s.passedSegments + i;

      // PUT.obj panjangnya 30 m (3 segmen), jadi segmen +1 dan +2 di-skip agar tidak bertumpuk
      boolean isPut = anim.isPutSegment(worldSegIndex);
      if (i < -behindSegs && !isPut) continue;
      if (!isPut && anim.isPutCoveredSegment(worldSegIndex)) continue;

      // Pilih model sesuai nomor segmen: PUT, Gerbang PNJ, Halte, Penanda Jurusan, atau Jalan biasa
      boolean isDepanPnj = !isPut && anim.isDepanPnjSegment(worldSegIndex);
      boolean isHalte = !isPut && !isDepanPnj && anim.isHalteSegment(worldSegIndex);
      boolean isPenanda = !isPut && !isDepanPnj && !isHalte && anim.getPenandaJurusan(worldSegIndex) >= 0;
      PShape segShape = isPut ? putModel : (isDepanPnj ? depanPnjModel : (isHalte ? halteModel : (isPenanda ? penandaModel : roadModel)));

      pg.pushMatrix();
      pg.translate(ROAD_OFFSET_X, ROAD_OFFSET_Y, zPos);
      pg.rotateZ(PI);
      pg.rotateY(HALF_PI);
      pg.scale(UNITS_PER_METER, UNITS_PER_METER, isDepanPnj ? -UNITS_PER_METER : UNITS_PER_METER);
      pg.shape(segShape);
      pg.popMatrix();
    }
  }

  // -- 9. Gambar Papan Nama Jurusan di Pinggir Jalan --
  void drawPenandaBoard(float zPos, PImage tex) {
    if (tex == null) return;
    float alpha = constrain(map(-zPos, 1600.0, 2650.0, 255, 0), 0, 255);
    if (alpha <= 1) return;

    float xL = ROAD_OFFSET_X - 23.8, xR = ROAD_OFFSET_X + 23.8;
    float yT = -114.0, yB = -31.8, zF = zPos + 23.2;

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

  // -- 10. Gambar Mobil, Lampu Depan, & Putar 4 Roda --
  void renderCar(State s) {
    renderCarTo(g, s);
  }

  void renderCarTo(PGraphics pg, State s) {
    if (carBodyModel == null) return;

    pg.pushStyle();
    pg.noTexture();
    pg.noTint();
    pg.pushMatrix();
    pg.translate(-2.9174 * CAR_SCALE + 26  , 1.5014 * CAR_SCALE - 1.5, -0.0955 * CAR_SCALE);
    pg.rotateZ(PI);
    pg.scale(CAR_SCALE);

    pg.shape(carBodyModel);

    // Kalau lampu depan menyala, gambar 2 kotak lensa cahaya di moncong mobil
    if (s != null && s.headLightOn) {
      float lz = carFrontZ + 0.135;
      float yTop = carPopUpTopY - 0.012, yBot = carPopUpTopY - 0.128;
      float cx = carCenterX, innerX = 0.37, outerX = 0.55;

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

    // Putar masing-masing dari 4 roda di titik as-nya (pivot) sesuai s.wheelAngle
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
