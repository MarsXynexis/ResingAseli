// TODO [Anggota 1 - Geometri]: Kembangkan bentuk PShape / loadShape(.obj) & koordinat UV
class Geometry {
  PShape carBody;
  PShape wheel;
  PShape roadSegment;
  PShape treeTrunk;
  PShape treeCrown;
  PShape celestialBody;

  Geometry() {
    carBody = createShape(BOX, 46, 20, 92);
    wheel = createShape(BOX, 8, 22, 22);
    roadSegment = createShape(BOX, 240, 4, 200);
    treeTrunk = createShape(BOX, 10, 40, 10);
    treeCrown = createShape(SPHERE, 22);
    celestialBody = createShape(SPHERE, 28);
  }

  void render(State s) {
    renderEnvironment(s);
    renderCar(s);
  }

  void renderEnvironment(State s) {
    // Matahari (Siang) atau Bulan (Malam)
    pushMatrix();
    translate(180, -240, -950);
    celestialBody.setFill(s.isNightMode ? color(220, 230, 255) : color(255, 220, 80));
    shape(celestialBody);
    popMatrix();

    // Looping Jalan Aspal Lurus & Pohon Kiri-Kanan
    for (int i = -1; i < 9; i++) {
      float zPos = -i * s.SEGMENT_LEN + s.terrainScrollZ;

      pushMatrix();
      translate(0, 2, zPos);
      shape(roadSegment);

      for (int side = -1; side <= 1; side += 2) {
        pushMatrix();
        translate(side * 155, -22, 0);
        float treeScale = (i % 2 == 0) ? 1.0 : 1.25;
        scale(treeScale);
        shape(treeTrunk);
        translate(0, -28, 0);
        shape(treeCrown);
        popMatrix();
      }
      popMatrix();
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
