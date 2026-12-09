import org.gamecontrolplus.*;
import java.util.List;

class Interaction {
  TriOsc engineDeep;
  SawOsc enginePrimary;
  SinOsc turboWhistle;
  SqrOsc engineHarsh;
  PinkNoise exhaustBass;
  WhiteNoise bovNoise;
  BrownNoise lugNoise;

  LowPass deepFilter;
  LowPass primaryFilter;
  LowPass exhaustFilter;
  LowPass lugFilter;
  BandPass bovFilter;
  BandPass harshFilter;
  boolean soundReady = false;
  
  ControlIO controlIO;
  ControlDevice gamepad;
  ControlSlider padLX, padLY, padRX, padRY, padZ, padRZ;
  ControlButton[] padBtns;
  ControlHat padHat;
  boolean[] prevPadBtns;
  boolean prevHatUp = false, prevHatDown = false, prevHatLeft = false, prevHatRight = false;

  final float IDLE_RPM = 780;
  final float MAX_RPM = 7200;
  final float FINAL_DRIVE = 3.27;
  final float[] GEAR_RATIOS = {0.0, 3.83, 2.36, 1.69, 1.31, 1.00, 0.79};

  final float PEDAL_W = 50;
  final float PEDAL_H = 82;

  void setupAudio(PApplet app) {
    try {
      engineDeep = new TriOsc(app);
      enginePrimary = new SawOsc(app);
      turboWhistle = new SinOsc(app);
      engineHarsh = new SqrOsc(app);
      exhaustBass = new PinkNoise(app);
      bovNoise = new WhiteNoise(app);
      lugNoise = new BrownNoise(app);

      deepFilter = new LowPass(app);
      primaryFilter = new LowPass(app);
      exhaustFilter = new LowPass(app);
      lugFilter = new LowPass(app);
      bovFilter = new BandPass(app);
      harshFilter = new BandPass(app);

      engineDeep.play();
      enginePrimary.play();
      turboWhistle.play();
      engineHarsh.play();
      exhaustBass.play();
      bovNoise.play();
      lugNoise.play();

      deepFilter.process(engineDeep);
      primaryFilter.process(enginePrimary);
      exhaustFilter.process(exhaustBass);
      lugFilter.process(lugNoise);
      bovFilter.process(bovNoise);
      harshFilter.process(engineHarsh);
      soundReady = true;
    } catch (Throwable t) {
      soundReady = false;
      println("Audio init dilewati: " + t.getMessage());
    }
  }

  void updateSound(State s) {
    if (!soundReady) return;

    if (!s.engineRunning && !s.isCranking) {
      if (s.stallSoundTimer > 0) {
        float env = s.stallSoundTimer / 20.0;
        engineDeep.freq(lerp(18, 42, env));
        engineDeep.amp(env * 0.32);
        enginePrimary.amp(0);
        turboWhistle.amp(0);
        exhaustBass.amp(0);
        bovNoise.amp(0);
        engineHarsh.amp(0);
        lugFilter.freq(110);
        lugNoise.amp(env * 0.35);
      } else {
        engineDeep.amp(0);
        enginePrimary.amp(0);
        turboWhistle.amp(0);
        exhaustBass.amp(0);
        bovNoise.amp(0);
        engineHarsh.amp(0);
        lugNoise.amp(0);
      }
      return;
    }

    if (s.isCranking) {
      float crankPulse = 0.5 + 0.5 * sin(s.crankTimer * 1.45);
      engineDeep.freq(26 + crankPulse * 14);
      engineDeep.amp(0.18 * crankPulse);
      enginePrimary.amp(0);
      turboWhistle.amp(0);
      exhaustBass.amp(0);
      bovNoise.amp(0);
      lugNoise.amp(0.10 * crankPulse);
      lugFilter.freq(180);
      harshFilter.freq(460);
      harshFilter.bw(220);
      engineHarsh.freq(125 + crankPulse * 45);
      engineHarsh.amp(0.11 * (0.4 + 0.6 * crankPulse));
      return;
    }

    float crankFreq = max(12.0, s.engineRPM / 60.0);
    float rpmNorm = constrain(map(s.engineRPM, IDLE_RPM, MAX_RPM, 0.0, 1.0), 0.0, 1.35);
    float throttle = max(s.effectiveGas, (s.syncRPM > s.engineRPM + 80) ? 0.6 : 0.0);

    float chatterWobble = 1.0;
    float ampChop = 1.0;
    if (s.chatterIntensity > 0.05) {
      float osc = sin(frameCount * 0.85);
      chatterWobble = 1.0 + osc * 0.24 * s.chatterIntensity;
      ampChop = 0.55 + 0.45 * abs(sin(frameCount * 0.65));
    }

    engineDeep.freq(crankFreq * 1.5 * chatterWobble);
    enginePrimary.freq(crankFreq * 3.0 * chatterWobble);

    deepFilter.freq(lerp(130, 560, min(rpmNorm, 1.2)));
    primaryFilter.freq(lerp(170, 1180, min(rpmNorm, 1.2) * 0.65 + throttle * 0.35));

    float revCutMute = s.revLimiterActive ? 0.25 : 1.0;
    engineDeep.amp(lerp(0.22, 0.42, min(rpmNorm, 1.0) * 0.6 + throttle * 0.4) * ampChop * revCutMute);
    enginePrimary.amp(lerp(0.11, 0.28, min(rpmNorm, 1.0) * 0.55 + throttle * 0.45) * ampChop * revCutMute);

    exhaustFilter.freq(lerp(115, 520, min(rpmNorm, 1.1) * 0.6 + throttle * 0.4));
    exhaustBass.amp(lerp(0.05, 0.25, throttle * 0.7 + min(rpmNorm, 1.0) * 0.3) * revCutMute);

    turboWhistle.freq(lerp(1850, 4800, s.turboBoost));
    turboWhistle.amp(s.turboBoost * 0.032);

    if (s.overRevIntensity > 0.02) {
      float screamFreq = crankFreq * 5.2 + sin(frameCount * 1.2) * 35.0;
      engineHarsh.freq(screamFreq);
      harshFilter.freq(constrain(screamFreq * 1.4, 700, 3800));
      harshFilter.bw(750);
      engineHarsh.amp(0.14 + s.overRevIntensity * 0.22);
    } else if (s.chatterIntensity > 0.05) {
      engineHarsh.freq(crankFreq * 2.1 * chatterWobble);
      harshFilter.freq(310 + sin(frameCount * 0.7) * 110);
      harshFilter.bw(180);
      engineHarsh.amp(0.12 * s.chatterIntensity * ampChop);
    } else {
      engineHarsh.amp(0.0);
    }

    float lugLevel = max(s.luggingIntensity * 0.24, s.chatterIntensity * 0.20);
    lugFilter.freq(140 + s.luggingIntensity * 80);
    lugNoise.amp(lugLevel);

    if (s.bovTimer > 0) {
      float env = s.bovTimer / 30.0;
      float flutter = max(0.0, sin(s.bovTimer * 0.95));
      bovFilter.freq(lerp(2200, 3100, env));
      bovFilter.bw(500);
      bovNoise.amp(env * flutter * 0.22);
    } else {
      bovNoise.amp(0.0);
    }
  }

  void setupGamepad(PApplet app, State s) {
    try {
      controlIO = ControlIO.getInstance(app);
      List<ControlDevice> devices = controlIO.getDevices();
      for (ControlDevice dev : devices) {
        String type = dev.getTypeName().toLowerCase();
        if (type.contains("gamepad") || type.contains("stick") || type.contains("controller")) {
          if (dev.getNumberOfSliders() >= 4 && dev.getNumberOfButtons() >= 6) {
            gamepad = dev;
            break;
          }
        }
      }

      if (gamepad != null) {
        gamepad.open();
        s.gamepadConnected = true;
        s.gamepadName = gamepad.getName();

        for (int i = 0; i < gamepad.getNumberOfSliders(); i++) {
          ControlSlider sl = gamepad.getSlider(i);
          String name = sl.getName().toLowerCase();
          if (name.equals("x") || name.contains("x axis")) padLX = sl;
          else if (name.equals("y") || name.contains("y axis")) padLY = sl;
          else if (name.equals("rx") || name.contains("x rotation")) padRX = sl;
          else if (name.equals("ry") || name.contains("y rotation")) padRY = sl;
          else if (name.equals("z") || name.contains("z axis")) padZ = sl;
          else if (name.equals("rz") || name.contains("z rotation")) padRZ = sl;
        }

        int btnCount = gamepad.getNumberOfButtons();
        padBtns = new ControlButton[btnCount];
        prevPadBtns = new boolean[btnCount];
        for (int i = 0; i < btnCount; i++) {
          padBtns[i] = gamepad.getButton(i);
        }

        try {
          padHat = gamepad.getHat(0);
        } catch (Exception e) {
          padHat = null;
        }
        println("Gamepad terhubung: " + s.gamepadName);
      }
    } catch (Throwable t) {
      s.gamepadConnected = false;
      println("Gamepad tidak terdeteksi: " + t.getMessage());
    }
  }

  float applyDeadzone(float v, float dz) {
    return (abs(v) < dz) ? 0.0 : constrain((abs(v) - dz) / (1.0 - dz), 0.0, 1.0) * (v < 0 ? -1.0 : 1.0);
  }

  boolean isPadBtnJustPressed(int idx) {
    if (padBtns == null || idx < 0 || idx >= padBtns.length) return false;
    boolean cur = padBtns[idx].pressed();
    boolean just = cur && !prevPadBtns[idx];
    prevPadBtns[idx] = cur;
    return just;
  }

  void updateGamepad(State s, Animation anim) {
    if (gamepad == null || !s.gamepadConnected) return;

    // 1. Trigger Gas (RT) & Rem (LT)
    float gas = 0.0, brake = 0.0;
    if (padRZ != null && padZ != null) {
      // Mode DirectInput / 6-axis terpisah
      brake = constrain(applyDeadzone(padZ.getValue(), 0.06), 0.0, 1.0);
      gas   = constrain(applyDeadzone(padRZ.getValue(), 0.06), 0.0, 1.0);
    } else if (padZ != null) {
      // Mode XInput Windows (Z Axis: LT positif, RT negatif)
      float zVal = applyDeadzone(padZ.getValue(), 0.06);
      if (zVal > 0) brake = zVal;
      else if (zVal < 0) gas = -zVal;
    }

    // 2. Kopling: Analog Kiri tarik ke bawah (setengah kopling) atau tahan LB (100%)
    float analogClutch = (padLY != null) ? constrain(applyDeadzone(padLY.getValue(), 0.12), 0.0, 1.0) : 0.0;
    boolean lbHeld = (padBtns != null && padBtns.length > 4 && padBtns[4].pressed());
    s.padGasVal = gas;
    s.padBrakeVal = brake;
    s.padClutchVal = lbHeld ? 1.0 : analogClutch;

    // 3. Analog Kanan untuk Orbit Kamera
    if (s.camMode == 1 && padRX != null && padRY != null) {
      float rx = applyDeadzone(padRX.getValue(), 0.12);
      float ry = applyDeadzone(padRY.getValue(), 0.12);
      s.orbitY += rx * 0.035;
      s.orbitX -= ry * 0.035;
    }

    // 4. Tombol Aksi (Edge-triggered agar tidak lompat gigi beruntun)
    if (isPadBtnJustPressed(0)) anim.shiftGear(s, s.gear + 1, false);              // A: Naik Gigi
    if (isPadBtnJustPressed(1)) anim.shiftGear(s, s.gear - 1, false);              // B: Turun Gigi
    if (isPadBtnJustPressed(2)) anim.shiftGear(s, s.gear == -1 ? 1 : -1, false);   // X: Reverse
    if (isPadBtnJustPressed(3)) anim.tryStartEngine(s);                            // Y: Starter
    if (isPadBtnJustPressed(5)) {                                                  // RB: Auto Shift
      s.autoShift = !s.autoShift;
      anim.setStatus(s, s.autoShift ? "Mode Transmisi: AUTO SHIFT (Kopling Otomatis)" : "Mode Transmisi: MANUAL", 120);
    }
    if (isPadBtnJustPressed(6)) s.timeMode = (s.timeMode + 1) % 3;                 // Back: Waktu
    if (isPadBtnJustPressed(7)) s.camMode = (s.camMode + 1) % 2;                   // Start: Kamera
    if (isPadBtnJustPressed(8) || isPadBtnJustPressed(9)) s.headLightOn = !s.headLightOn; // L3/R3: Lampu

    // 5. D-Pad (Hat)
    if (padHat != null) {
      boolean hUp = padHat.up(), hDown = padHat.down(), hLeft = padHat.left(), hRight = padHat.right();
      if (hUp && !prevHatUp)       s.headLightOn = !s.headLightOn;
      if (hDown && !prevHatDown)   anim.shiftGear(s, 0, false);
      if (hRight && !prevHatRight) anim.shiftGear(s, s.gear + 1, false);
      if (hLeft && !prevHatLeft)   anim.shiftGear(s, s.gear - 1, false);
      prevHatUp = hUp; prevHatDown = hDown; prevHatLeft = hLeft; prevHatRight = hRight;
    }
  }
  
  void applyCamera(State s) {
    applyCameraTo(g, s);
  }

  void applyCameraTo(PGraphics pg, State s) {
    float shakeX = 0, shakeY = 0;
    if (pg == g) {
      float shake = 0;
      if (s.joltTimer > 0) shake += (s.joltTimer / 22.0) * 5.0 * s.joltStrength;
      if (s.chatterIntensity > 0) shake += 1.6 * s.chatterIntensity;
      if (s.overRevIntensity > 0) shake += 1.4 * s.overRevIntensity;
      if (shake > 0) {
        shakeX = random(-shake, shake);
        shakeY = random(-shake * 0.6, shake * 0.6);
      }
    }

    if (s.camMode == 0) {
      pg.camera(shakeX, -82 + shakeY, 165, 0, -18, -180, 0, 1, 0);
    } else {
      pg.camera(shakeX, shakeY, s.orbitZoom, 0, 0, 0, 0, 1, 0);
      pg.rotateX(s.orbitX);
      pg.rotateY(s.orbitY);
    }
  }

  float getClutchBarX() { return width - 216; }
  float getBrakeBarX()  { return width - 150; }
  float getGasBarX()    { return width - 84; }
  float getPedalY()     { return height - 162; }

  void drawHUD(State s) {
    pushStyle();
    hint(DISABLE_DEPTH_TEST);

    color zoneCol = s.clutchZone == 0 ? color(120, 210, 255) :
                    s.clutchZone == 1 ? color(255, 90, 160) :
                    s.clutchZone == 2 ? color(255, 205, 40) : color(0, 225, 145);

    float cx = width / 2.0;

    // 1. Takometer Analog (Pojok Kiri Bawah)
    drawTachometer(s, 110, height - 104, 82);

    // 2. Banner Status Dinamis (Tengah Bawah, di atas Panduan Kontrol)
    if (s.statusMsgTimer > 0 && s.statusMsg != null && s.statusMsg.length() > 0) {
      textSize(15);
      float statW = textWidth(s.statusMsg) + 32;
      float statH = 28;
      float statY = height - 80;

      noStroke();
      fill(14, 16, 20, 210);
      rectMode(CENTER);
      rect(cx, statY, statW, statH, 8);
      rectMode(CORNER);

      fill(235);
      textAlign(CENTER, CENTER);
      text(s.statusMsg, cx, statY);
    }

    // 3. Tips / Panduan Kontrol (Tengah Bawah)
    String tipLine1 = "[W/UP] Gas  |  [S/DOWN] Rem  |  [C/SHIFT] Kopling  |  [0-6] Gigi  |  [R] Reverse  |  [E/Q] Gigi+/-";
    String tipLine2 = "[F] Starter  |  [G] AutoShift  |  [N] Waktu  |  [L] Lampu  |  [V] Kamera";
    textSize(13);
    float tipW = max(textWidth(tipLine1), textWidth(tipLine2)) + 32;
    float tipH = 44;
    float tipY = height - 36;

    noStroke();
    fill(14, 16, 20, 205);
    rectMode(CENTER);
    rect(cx, tipY, tipW, tipH, 8);
    rectMode(CORNER);

    fill(215);
    textAlign(CENTER, CENTER);
    text(tipLine1, cx, tipY - 9);
    fill(175);
    text(tipLine2, cx, tipY + 9);

    // 4. Panel Bar Pedal & Tombol Starter (Pojok Kanan Bawah)
    float cX = getClutchBarX();
    float bX = getBrakeBarX();
    float gX = getGasBarX();
    float pY = getPedalY();
    float autoBtnY = pY - 42;

    drawHudButton(cX - 14, autoBtnY, 212, 28,
    s.autoShift ? color(0, 155, 110) : color(45, 55, 70),
    s.autoShift ? "TRANSMISI: AUTO [G]" : "TRANSMISI: MANUAL [G]");
    noStroke();
    fill(14, 16, 20, 205);
    rect(cX - 14, pY - 8, 212, 120, 8);
    drawPedalBar("KOPLING", s.clutchPedal, zoneCol, cX, pY);
    drawPedalBar("REM", s.brakePedal, color(240, 60, 60), bX, pY);
    drawPedalBar("GAS", s.rawGas, color(0, 220, 130), gX, pY);

    float btnY = pY + 120;
    drawHudButton(cX - 14, btnY, 212, 28,
      !s.engineRunning && !s.isCranking ? color(210, 55, 55) : color(55, 70, 90),
      !s.engineRunning ? "STARTER MESIN [F]" : "MESIN ON");

    hint(ENABLE_DEPTH_TEST);
    popStyle();
  }

  void drawHudButton(float x, float y, float w, float h, color bg, String label) {
    stroke(130);
    strokeWeight(1);
    fill(bg);
    rect(x, y, w, h, 6);
    fill(255);
    textAlign(CENTER, CENTER);
    textSize(11.5);
    text(label, x + w / 2.0, y + h / 2.0);
  }

  void drawTachometer(State s, float cx, float cy, float r) {
    noStroke();
    fill(14, 16, 20, 225);
    ellipse(cx, cy, r * 2.15, r * 2.15);

    float startAng = radians(135);
    float endAng = radians(405);

    float turbStartAng = radians(120);
    float turbEndAng = radians(60);
    float innerR = r * 0.81;
    float outerR = r * 0.97;

    // 1. Busur Luar: RPM (0 - 9000)
    noFill();
    strokeWeight(7);
    stroke(45, 52, 65);
    arc(cx, cy, r * 1.8, r * 1.8, startAng, endAng);

    float redStart = map(6800, 0, 9000, startAng, endAng);
    stroke(225, 48, 56);
    arc(cx, cy, r * 1.8, r * 1.8, redStart, endAng);

    // Angka Skala RPM
    textAlign(CENTER, CENTER);
    textSize(9.5);
    for (int i = 0; i <= 9; i++) {
      float a = map(i, 0, 9, startAng, endAng);
      float tx = cx + cos(a) * (r * 0.67);
      float ty = cy + sin(a) * (r * 0.67);
      fill(i >= 7 ? color(255, 85, 90) : color(215, 222, 232));
      text(i, tx, ty);
    }

    // 2. Busur Bawah: Turbo Boost (0.0 - 1.2 bar)
    float boostNorm = constrain(s.turboBoost, 0.0, 1.0);
    float turboAng = map(boostNorm, 0.0, 1.0, turbStartAng, turbEndAng);
    color boostCol = lerpColor(color(0, 210, 255), color(255, 90, 55), pow(boostNorm, 1.8));

    noFill();
    strokeWeight(4.5);
    stroke(38, 46, 58);
    arc(cx, cy, r * 1.8, r * 1.8, turbEndAng, turbStartAng);

    if (boostNorm > 0.01) {
      stroke(boostCol);
      arc(cx, cy, r * 1.8, r * 1.8, turboAng, turbStartAng);
    }

    // Garis skala & label Turbo (0, 0.6, 1.2 bar)
    String[] turbLabels = { "0", "", "0.6", "", "1.2" };
    textSize(8.5);
    for (int i = 0; i <= 4; i++) {
      float a = map(i, 0, 4, turbStartAng, turbEndAng);
      boolean isMajor = (i % 2 == 0);
      stroke(isMajor ? color(175, 210, 230) : color(95, 115, 135));
      strokeWeight(isMajor ? 1.4 : 1.0);
      line(
        cx + cos(a) * (isMajor ? r * 0.84 : r * 0.87),
        cy + sin(a) * (isMajor ? r * 0.84 : r * 0.87),
        cx + cos(a) * (r * 0.94),
        cy + sin(a) * (r * 0.94)
      );

      if (isMajor) {
        fill(i == 4 ? color(255, 115, 85) : color(145, 205, 230));
        text(turbLabels[i], cx + cos(a) * (r * 0.72), cy + sin(a) * (r * 0.72));
      }
    }

    // Ujung jarum Turbo (hanya di tepi luar)
    stroke(boostNorm > 0.02 ? color(220, 250, 255) : color(120, 195, 220));
    strokeWeight(2.2);
    line(
      cx + cos(turboAng) * innerR,
      cy + sin(turboAng) * innerR,
      cx + cos(turboAng) * outerR,
      cy + sin(turboAng) * outerR
    );

    // 3. Jarum RPM & Poros Tengah
    float needleAng = map(constrain(s.engineRPM, 0, 9000), 0, 9000, startAng, endAng);
    stroke(s.overRevIntensity > 0 ? color(255, 50, 50) : color(255, 165, 0));
    strokeWeight(2.5);
    line(cx, cy, cx + cos(needleAng) * (r * 0.79), cy + sin(needleAng) * (r * 0.79));
    noStroke();
    fill(235);
    ellipse(cx, cy, 9, 9);

    // 4. Label Digital: Mode Transmisi, Gigi & Kecepatan
    fill(s.autoShift ? color(0, 225, 155) : color(145, 155, 170));
    textSize(9.5);
    text(s.autoShift ? "AUTO" : "MANUAL", cx, cy - 22);

    fill(255);
    textSize(16);
    String gStr = (s.gear == 0) ? "N" : ((s.gear == -1) ? "R" : str(s.gear));
    text(gStr, cx, cy + 20);

    fill(170);
    textSize(10);
    text(int(s.speedKmh) + " km/h", cx, cy + 38);
  }

  void drawPedalBar(String label, float val, color col, float x, float y) {
    stroke(170);
    strokeWeight(1.5);
    fill(35);
    rect(x, y, PEDAL_W, PEDAL_H, 4);

    if (label.equals("KOPLING")) {
      stroke(255, 255, 255, 65);
      strokeWeight(1);
      float inner = PEDAL_H - 4;
      float[] marks = {0.20, 0.40, 0.71};
      for (int i = 0; i < marks.length; i++) {
        float my = y + PEDAL_H - 2 - marks[i] * inner;
        line(x + 2, my, x + PEDAL_W - 2, my);
      }
    }

    noStroke();
    fill(col);
    float innerH = PEDAL_H - 4;
    float h = val * innerH;
    rect(x + 2, y + PEDAL_H - 2 - h, PEDAL_W - 4, h, 3);

    fill(245);
    textAlign(CENTER, CENTER);
    textSize(11.5);
    text(int(val * 100) + "%", x + PEDAL_W / 2.0, y + PEDAL_H / 2.0);

    fill(225);
    textAlign(CENTER, TOP);
    textSize(9.5);
    text(label, x + PEDAL_W / 2.0, y + PEDAL_H + 5);
  }

  void updateGuiPedalFromMouse(State s) {
    float pY = getPedalY();
    float val = constrain(map(mouseY, pY + PEDAL_H - 2, pY + 2, 0.0, 1.0), 0.0, 1.0);
    if (s.activeGuiPedal == 1) s.mouseClutchVal = val;
    else if (s.activeGuiPedal == 2) s.mouseBrakeVal = val;
    else if (s.activeGuiPedal == 3) s.mouseGasVal = val;
  }

  void onMousePressed(State s, Animation anim) {
    float cX = getClutchBarX();
    float bX = getBrakeBarX();
    float gX = getGasBarX();
    float pY = getPedalY();
    float autoBtnY = pY - 42;
    float btnY = pY + 120;

    // Tombol Toggle Auto Shift
    if (mouseY >= autoBtnY && mouseY <= autoBtnY + 28 && mouseX >= cX - 14 && mouseX <= cX - 14 + 212) {
      s.autoShift = !s.autoShift;
      anim.setStatus(s, s.autoShift ? "Mode Transmisi: AUTO SHIFT (Kopling Otomatis)" : "Mode Transmisi: MANUAL", 120);
      return;
    }

    if (mouseY >= pY && mouseY <= pY + PEDAL_H) {
      if (mouseX >= cX && mouseX <= cX + PEDAL_W) {
        s.activeGuiPedal = 1;
        updateGuiPedalFromMouse(s);
        return;
      } else if (mouseX >= bX && mouseX <= bX + PEDAL_W) {
        s.activeGuiPedal = 2;
        updateGuiPedalFromMouse(s);
        return;
      } else if (mouseX >= gX && mouseX <= gX + PEDAL_W) {
        s.activeGuiPedal = 3;
        updateGuiPedalFromMouse(s);
        return;
      }
    }

    // Tombol Starter
    if (mouseY >= btnY && mouseY <= btnY + 28 && mouseX >= cX - 14 && mouseX <= cX - 14 + 212) {
      anim.tryStartEngine(s);
      return;
    }
  }

  void onMouseDragged(State s) {
    if (s.activeGuiPedal != 0) {
      updateGuiPedalFromMouse(s);
    } else if (s.camMode == 1) {
      s.orbitY += (mouseX - pmouseX) * 0.01;
      s.orbitX -= (mouseY - pmouseY) * 0.01;
    }
  }

  void onMouseReleased(State s) {
    s.activeGuiPedal = 0;
    s.mouseClutchVal = 0;
    s.mouseBrakeVal = 0;
    s.mouseGasVal = 0;
  }

  void onMouseWheel(State s, float count) {
    if (s.camMode == 1) {
      s.orbitZoom = constrain(s.orbitZoom + count * 18, 80, 650);
    }
  }

  void onKeyPressed(State s, Animation anim) {
    if (key == 'w' || key == 'W' || keyCode == UP)    s.isGasPressed = true;
    if (key == 's' || key == 'S' || keyCode == DOWN)  s.isBrakePressed = true;
    if (key == 'c' || key == 'C' || keyCode == SHIFT) s.isClutchPressed = true;

    if (key == 'f' || key == 'F' || key == ENTER || key == RETURN) anim.tryStartEngine(s);
    if (key == 'e' || key == 'E') anim.shiftGear(s, s.gear + 1, false);
    if (key == 'q' || key == 'Q') anim.shiftGear(s, s.gear - 1, false);
    if (key == 'r' || key == 'R') anim.shiftGear(s, s.gear == -1 ? 1 : -1, false);
    if (key >= '0' && key <= '6') anim.shiftGear(s, key - '0', false);

    if (key == 'g' || key == 'G') {
      s.autoShift = !s.autoShift;
      anim.setStatus(s, s.autoShift ? "Mode Transmisi: AUTO SHIFT (Kopling Otomatis)" : "Mode Transmisi: MANUAL", 120);
    }

    if (key == 'n' || key == 'N') s.timeMode = (s.timeMode + 1) % 3;
    if (key == 'l' || key == 'L') s.headLightOn = !s.headLightOn;
    if (key == 'v' || key == 'V') s.camMode = (s.camMode + 1) % 2;
  }

  void onKeyReleased(State s) {
    if (key == 'w' || key == 'W' || keyCode == UP)    s.isGasPressed = false;
    if (key == 's' || key == 'S' || keyCode == DOWN)  s.isBrakePressed = false;
    if (key == 'c' || key == 'C' || keyCode == SHIFT) s.isClutchPressed = false;
  }
}
