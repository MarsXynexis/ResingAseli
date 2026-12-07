import processing.sound.*;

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
  ui.applyCamera(state);
  shading.applyLights(state);
  geo.render(state);
  ui.updateSound(state);

  camera();
  hint(DISABLE_DEPTH_TEST);
  ui.drawHUD(state);
  hint(ENABLE_DEPTH_TEST);
}

void keyPressed() { ui.onKeyPressed(state); }
void keyReleased() { ui.onKeyReleased(state); }
void mouseDragged() { ui.onMouseDragged(state); }
void mouseWheel(MouseEvent e) { ui.onMouseWheel(state, e.getCount()); }
