import processing.sound.*;
import processing.opengl.*;

State state;
Geometry geo;
Animation anim;
Shading shading;
Interaction ui;

float lastTime = 0;

void setup() {
  size(1280, 800, P3D);
  textureMode(NORMAL);

  state = new State();
  geo = new Geometry();
  anim = new Animation();
  shading = new Shading();
  ui = new Interaction();

  shading.setupMaterials(geo, state);
  ui.setupAudio(this);
}

void draw() {
  float now = millis();
  float dt = constrain((now - lastTime) / 1000.0, 0.001, 0.1);
  lastTime = now;

  ui.updateRaceCountdownBeep(dt);

  // 1. Update race countdown or vehicle physics
  if (state.isRaceCountdown) {
    anim.update(state, dt);
    ui.updateRaceCountdown(state, dt);
  } else if (!state.raceFailed) {
    anim.update(state, dt);
  }

  // 2. Pass 1: Render Shadow Map & Planar Reflection
  shading.renderShadowMap(state, geo, anim);
  shading.renderReflection(state, geo, ui);

  // 3. Pass 2: Render Scene Utama ke Layar
  perspective(PI / 3.0, float(width) / float(height), 1.0, 6000.0);
  ui.applyCamera(state);
  shading.captureViewMatrix();

  shading.drawSky(state);

  shading.beginWater(state);
  geo.renderWater();
  shading.endWater();

  shading.beginScene(state, 0); // 0 = Jalan, Rumput, Halte, Penanda
  geo.renderEnvironment(state, anim);

  shading.beginScene(state, 1); // 1 = Mobil AE86
  geo.renderCar(state);
  shading.endScene();

  shading.renderPenandaSigns(state, geo, anim);

  shading.beginSkyline(state);
  geo.renderSkyline();
  shading.endSkyline();

  // 4. Audio & HUD 2D
  ui.updateSound(state);

  // 5. Race Mode Finish Line Check

  

  if (state.isRaceMode) {
    ui.updateRace(state, dt, geo.UNITS_PER_METER);
  }


  // 6. Render HUD 2D + camera
  camera();
  hint(DISABLE_DEPTH_TEST);
  ui.drawHUD(state);
  hint(ENABLE_DEPTH_TEST);
}

void keyPressed() {
  ui.onKeyPressed(state, anim);
}

void keyReleased() {
  ui.onKeyReleased(state);
}

void mousePressed() {
  ui.onMousePressed(state, anim);
}

void mouseDragged() {
  ui.onMouseDragged(state);
}

void mouseReleased() {
  ui.onMouseReleased(state);
}

void mouseWheel(MouseEvent event) {
  ui.onMouseWheel(state, event.getCount());
}
