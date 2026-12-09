import processing.sound.*;
import processing.opengl.*;

State state;
Geometry geo;
Animation anim;
Shading shading;
Interaction ui;

float lastTime = 0;

void setup() {
  size(1000, 600, P3D);
  textureMode(NORMAL);

  state = new State();
  geo = new Geometry();
  anim = new Animation();
  shading = new Shading();
  ui = new Interaction();

  shading.setupMaterials(geo);
  ui.setupAudio(this);
}

void draw() {
  float now = millis();
  float dt = constrain((now - lastTime) / 1000.0, 0.001, 0.1);
  lastTime = now;

  anim.update(state, dt);
  geo.updateSegments(state);

  // Pass 1: Render Shadow Map & Planar Reflection
  shading.renderShadowMap(state, geo);
  shading.renderReflection(state, geo, ui);

  // Pass 2: Render scene utama langsung ke layar (tajam tanpa blur)
  perspective(PI / 3.0, float(width) / float(height), 1.0, 6000.0);
  ui.applyCamera(state);
  shading.captureViewMatrix();

  shading.drawSky(state);

  shading.beginWater(state);
  geo.renderWater();
  shading.endWater();

  shading.beginScene(state, 0); // 0 = Jalan, Rumput, Halte
  geo.renderEnvironment(state);

  shading.beginScene(state, 1); // 1 = Mobil AE86
  geo.renderCar(state);
  shading.endScene();

  geo.renderVisiblePenandaSigns(state);

  shading.beginSkyline(state);
  geo.renderSkyline();
  shading.endSkyline();

  ui.updateSound(state);

  camera();
  hint(DISABLE_DEPTH_TEST);
  geo.drawFPS(state);
  ui.drawHUD(state);
  hint(ENABLE_DEPTH_TEST);
}

void keyPressed() { ui.onKeyPressed(state); }
void keyReleased() { ui.onKeyReleased(state); }
void mouseDragged() { ui.onMouseDragged(state); }
void mouseWheel(MouseEvent e) { ui.onMouseWheel(state, e.getCount()); }