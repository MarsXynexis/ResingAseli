// TODO [Anggota 3 - Shading]: Kembangkan tekstur UV (data/) dan pengaturan material objek
class Shading {
  void setupMaterials(Geometry geo) {
    PImage roadTex = createPlaceholderRoadTex();
    geo.roadSegment.setTexture(roadTex);

    geo.carBody.setFill(color(25, 110, 220));
    geo.carBody.setSpecular(color(255));
    geo.carBody.setShininess(25.0);

    geo.wheel.setFill(color(35));
    geo.treeTrunk.setFill(color(100, 65, 35));
    geo.treeCrown.setFill(color(40, 130, 55));
  }

  void applyLights(State s) {
    if (s.isNightMode) {
      background(10, 14, 26);
      // Lampu 1: Moonlight redup
      directionalLight(55, 75, 125, -0.3, 0.8, -0.5);
    } else {
      background(135, 195, 245);
      // Lampu 1: Sunlight terang
      directionalLight(255, 245, 225, 0.3, 0.8, -0.5);
    }

    // Lampu 2: Headlight mobil menghadap lurus (-Z)
    if (s.headLightOn) {
      spotLight(255, 245, 200, 0, -16, -48, 0, 0.16, -1, PI / 4.0, 2);
    }
  }

  PImage createPlaceholderRoadTex() {
    PGraphics pg = createGraphics(64, 64);
    pg.beginDraw();
    pg.background(50, 54, 60);
    pg.fill(235);
    pg.noStroke();
    pg.rect(2, 0, 2, 64);
    pg.rect(60, 0, 2, 64);
    pg.rect(31, 8, 2, 22);
    pg.endDraw();
    return pg.get();
  }
}
