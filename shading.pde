class Shading {
  PShader skyShader;
  PShader skylineShader;
  PShader sceneShader;
  PShader waterShader;
  PShader shadowShader;

  PShape skyDome;
  PGraphics reflectionBuffer;
  PGraphics shadowMap;

  PMatrix3D viewMat = new PMatrix3D();
  PMatrix3D invViewMat = new PMatrix3D();
  PMatrix3D lightVP = new PMatrix3D();

  void setupMaterials(Geometry geo) {
    PImage roadTex = createPlaceholderRoadTex();
    geo.roadSegment.setTexture(roadTex);

    geo.carBody.setFill(color(25, 110, 220));
    geo.carBody.setSpecular(color(255));
    geo.carBody.setShininess(25.0);

    geo.wheel.setFill(color(35));
    geo.treeTrunk.setFill(color(100, 65, 35));
    geo.treeCrown.setFill(color(40, 130, 55));

    skyShader = loadShader("shaders/sky.frag", "shaders/sky.vert");
    skylineShader = loadShader("shaders/skyline.frag", "shaders/skyline.vert");
    sceneShader = loadShader("shaders/scene.frag", "shaders/scene.vert");
    waterShader = loadShader("shaders/water.frag", "shaders/water.vert");
    shadowShader = loadShader("shaders/shadow.frag", "shaders/shadow.vert");

    sphereDetail(36);
    skyDome = createShape(SPHERE, 2600);
    skyDome.setStroke(false);
    skyDome.setFill(color(255));

    reflectionBuffer = createGraphics(width / 2, height / 2, P3D);

    shadowMap = createGraphics(1024, 1024, P3D);
    shadowMap.noSmooth();
  }

  void captureViewMatrix() {
    getMatrix(viewMat);
    invViewMat = viewMat.get();
    invViewMat.invert();
  }

  PVector toViewDir(PVector worldDir) {
    float x = viewMat.m00 * worldDir.x + viewMat.m01 * worldDir.y + viewMat.m02 * worldDir.z;
    float y = viewMat.m10 * worldDir.x + viewMat.m11 * worldDir.y + viewMat.m12 * worldDir.z;
    float z = viewMat.m20 * worldDir.x + viewMat.m21 * worldDir.y + viewMat.m22 * worldDir.z;
    return new PVector(x, y, z).normalize();
  }

  PVector toViewPos(PVector worldPos) {
    return viewMat.mult(worldPos, new PVector());
  }

  PVector getSunDirection(State s) {
    if (s.timeMode == 0) {
      return new PVector(-0.55, -0.32, -0.78).normalize();
    } else if (s.timeMode == 1) {
      return new PVector(-0.62, -0.11, -0.78).normalize();
    } else {
      return new PVector(-0.48, -0.35, -0.80).normalize();
    }
  }

  void renderShadowMap(State s, Geometry geo) {
    PVector sunDir = getSunDirection(s);
    PVector target = new PVector(0, 0, -500);
    PVector lightPos = PVector.add(target, PVector.mult(sunDir, 1200));

    shadowMap.beginDraw();
    shadowMap.background(255, 255, 255);
    shadowMap.noLights();
    shadowMap.ortho(-900, 900, -900, 900, 10, 3200);
    shadowMap.camera(lightPos.x, lightPos.y, lightPos.z, target.x, target.y, target.z, 0, 1, 0);

    lightVP = ((PGraphicsOpenGL) shadowMap).projmodelview.get();

    shadowMap.shader(shadowShader);
    geo.renderEnvironmentTo(shadowMap, s);
    geo.renderCarTo(shadowMap);
    shadowMap.resetShader();
    shadowMap.endDraw();
  }

  void renderReflection(State s, Geometry geo, Interaction ui) {
    PVector sunDir = getSunDirection(s);
    float t = millis() / 1000.0;

    reflectionBuffer.beginDraw();
    reflectionBuffer.background(0);
    reflectionBuffer.perspective(PI / 3.0, float(width) / float(height), 1.0, 6000.0);
    ui.applyCameraTo(reflectionBuffer, s);

    skyShader.set("uTimeMode", s.timeMode);
    skyShader.set("uTime", t);
    skyShader.set("uSunDir", sunDir.x, sunDir.y, sunDir.z);
    skyShader.set("uFlipY", -1.0);

    reflectionBuffer.noLights();
    reflectionBuffer.hint(DISABLE_DEPTH_MASK);
    reflectionBuffer.shader(skyShader);
    reflectionBuffer.shape(skyDome);
    reflectionBuffer.resetShader();
    reflectionBuffer.hint(ENABLE_DEPTH_MASK);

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
    shape(skyDome);
    resetShader();
    hint(ENABLE_DEPTH_MASK);
    popStyle();
  }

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

  void beginScene(State s, int objectType) {
    PVector sunView  = toViewDir(getSunDirection(s));
    PVector upView   = toViewDir(new PVector(0, -1, 0));
    PVector headPos  = toViewPos(new PVector(0, -14, -48));
    PVector headDir  = toViewDir(new PVector(0, 0.16, -1));
    PVector tailPos  = toViewPos(new PVector(0, -14, 48));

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

  void beginSkyline(State s) {
    noLights();
    skylineShader.set("uTimeMode", s.timeMode);
    shader(skylineShader);
  }

  void endSkyline() {
    resetShader();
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