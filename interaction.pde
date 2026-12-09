class Interaction {
  TriOsc engineDeep;
  SawOsc enginePrimary;
  PinkNoise exhaustBass;
  LowPass deepFilter;
  LowPass primaryFilter;
  LowPass exhaustFilter;

  void setupAudio(PApplet app) {
    engineDeep = new TriOsc(app);
    enginePrimary = new SawOsc(app);
    exhaustBass = new PinkNoise(app);

    deepFilter = new LowPass(app);
    primaryFilter = new LowPass(app);
    exhaustFilter = new LowPass(app);

    engineDeep.play();
    enginePrimary.play();
    exhaustBass.play();

    deepFilter.process(engineDeep);
    primaryFilter.process(enginePrimary);
    exhaustFilter.process(exhaustBass);
  }

  void updateSound(State s) {
    float crankFreq = s.engineRPM / 60.0;
    float rpmNorm = constrain(map(s.engineRPM, 780, 7200, 0.0, 1.0), 0.0, 1.0);
    float throttle = max(s.gasPedal, s.speed <= 0 ? s.brakePedal : 0);

    engineDeep.freq(crankFreq * 1.5);
    enginePrimary.freq(crankFreq * 3.0);

    deepFilter.freq(lerp(140, 520, rpmNorm));
    primaryFilter.freq(lerp(180, 980, rpmNorm * 0.65 + throttle * 0.35));

    engineDeep.amp(lerp(0.24, 0.42, rpmNorm * 0.6 + throttle * 0.4));
    enginePrimary.amp(lerp(0.12, 0.26, rpmNorm * 0.5 + throttle * 0.5));

    exhaustFilter.freq(lerp(120, 480, rpmNorm * 0.6 + throttle * 0.4));
    exhaustBass.amp(lerp(0.05, 0.24, throttle * 0.7 + rpmNorm * 0.3));
  }

  void applyCamera(State s) {
    if (s.camMode == 0) {
      camera(0, -82, 165, 0, -18, -180, 0, 1, 0);
    } else {
      camera(0, 0, s.orbitZoom, 0, 0, 0, 0, 1, 0);
      rotateX(s.orbitX);
      rotateY(s.orbitY);
    }
  }

  void applyCameraTo(PGraphics pg, State s) {
    if (s.camMode == 0) {
      pg.camera(0, -82, 165, 0, -18, -180, 0, 1, 0);
    } else {
      pg.camera(0, 0, s.orbitZoom, 0, 0, 0, 0, 1, 0);
      pg.rotateX(s.orbitX);
      pg.rotateY(s.orbitY);
    }
  }

  void drawHUD(State s) {
    fill(s.timeMode == 0 ? 20 : 255);
    textAlign(LEFT, TOP);
    textSize(14);

    String waktuLabel = "Siang (Daylight) [N]";
    if (s.timeMode == 1) waktuLabel = "Sore (Sunset) [N]";
    if (s.timeMode == 2) waktuLabel = "Malam (Night) [N]";

    text("Kecepatan : " + abs(int(s.speed * 0.35)) + " km/h" + (s.isReverseGear ? " [R]" : ""), 20, 20);
    text("Engine RPM: " + int(s.engineRPM) + " RPM", 20, 42);
    text("Waktu     : " + waktuLabel, 20, 64);
    text("Headlight : " + (s.headLightOn ? "ON [L]" : "OFF [L]"), 20, 86);
    text("Kamera    : " + (s.camMode == 0 ? "Follow Mobil [V]" : "Orbit Inspect [V]"), 20, 108);

    textAlign(LEFT, BOTTOM);
    textSize(13);
    text("Kontrol: [W/UP] Gas | [S/DOWN] Rem | [R] Reverse | [N] Ganti Waktu | [L] Headlight | [V] Kamera | Drag/Scroll [Orbit]", 20, height - 18);
  }

  void onKeyPressed(State s) {
    if (key == 'w' || key == 'W' || keyCode == UP)   s.isGasPressed = true;
    if (key == 's' || key == 'S' || keyCode == DOWN) s.isBrakePressed = true;
    if (key == 'n' || key == 'N') s.timeMode = (s.timeMode + 1) % 3;
    if (key == 'l' || key == 'L') s.headLightOn = !s.headLightOn;
    if (key == 'v' || key == 'V') s.camMode = (s.camMode + 1) % 2;
    if (key == 'r' || key == 'R') s.isReverseGear = !s.isReverseGear;
  }

  void onKeyReleased(State s) {
    if (key == 'w' || key == 'W' || keyCode == UP)   s.isGasPressed = false;
    if (key == 's' || key == 'S' || keyCode == DOWN) s.isBrakePressed = false;
  }

  void onMouseDragged(State s) {
    if (s.camMode == 1) {
      s.orbitY += (mouseX - pmouseX) * 0.01;
      s.orbitX -= (mouseY - pmouseY) * 0.01;
    }
  }

  void onMouseWheel(State s, float count) {
    if (s.camMode == 1) {
      s.orbitZoom = constrain(s.orbitZoom + count * 18, 80, 650);
    }
  }
}