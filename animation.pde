class Animation {
  final int HALTE_MIN_SEG_GAP = 10;
  final int HALTE_MAX_SEG_GAP = 20;
  final int PENANDA_MIN_SEG_GAP = 6;
  final int PENANDA_MAX_SEG_GAP = 12;
  final int VIEW_AHEAD_SEGS = 28;
  final int MAX_SPAWN_SLOTS = 12;

  final float IDLE_RPM = 780;
  final float MAX_RPM = 7200;
  final float OVER_REV_CAP = 9600;
  final float STALL_RPM = 460;
  final float FINAL_DRIVE = 3.27;
  final float KMH_PER_WHEEL_RPM = 0.116867;
  final float DIRECTION_CHANGE_STOP_RPM = 5.0;
  final float[] GEAR_RATIOS = {0.0, 3.83, 2.36, 1.69, 1.31, 1.00, 0.79};
  final float REVERSE_RATIO = 3.55;

  boolean scrollInitialized = false;
  float prevScrollZ = 0;

  long[] halteSegs = new long[MAX_SPAWN_SLOTS];
  long nextHalteSeg = 0;

  long[] penandaSegs = new long[MAX_SPAWN_SLOTS];
  int[] penandaJurusan = new int[MAX_SPAWN_SLOTS];
  long nextPenandaSeg = 0;

  Animation() {
    for (int i = 0; i < MAX_SPAWN_SLOTS; i++) {
      halteSegs[i] = -9999;
      penandaSegs[i] = -9999;
    }
    nextHalteSeg = (long) random(HALTE_MIN_SEG_GAP, HALTE_MAX_SEG_GAP + 1);
    nextPenandaSeg = (long) random(PENANDA_MIN_SEG_GAP, PENANDA_MAX_SEG_GAP + 1);
  }

  void setStatus(State s, String msg, int frames) {
    s.statusMsg = msg;
    s.statusMsgTimer = frames;
  }

  void tryStartEngine(State s) {
    if (s.engineRunning || s.isCranking) return;
    if (s.gear == 0 || s.autoShift || s.clutchPedal * 100.0 >= 65.0) {
      s.isCranking = true;
      s.crankTimer = 22;
      setStatus(s, "Menyalakan mesin (Starter)...", 40);
    } else {
      s.joltTimer = 14;
      s.joltStrength = 0.5;
      s.wheelRPM = max(0, s.wheelRPM + 4.0);
      setStatus(s, "Masuk Netral [0] atau Injak Kopling >=65% untuk Starter!", 150);
    }
  }

  void triggerStall(State s, String reason, float shockFactor) {
    if (!s.engineRunning) return;
    s.engineRunning = false;
    s.isCranking = false;
    s.revLimiterActive = false;
    s.chatterIntensity = 0;
    s.overRevIntensity = 0;
    s.luggingIntensity = 0;
    s.driveTorque = 0;
    s.turboBoost = 0;
    s.stallSoundTimer = 20;
    s.joltTimer = 22;
    s.joltStrength = shockFactor;
    if (s.wheelRPM > 0) {
      s.wheelRPM = max(0, s.wheelRPM * (1.0 - 0.16 * shockFactor));
    }
    setStatus(s, reason, 240);
  }

  void shiftGear(State s, int newGear, boolean bypassClutch) {
    newGear = constrain(newGear, -1, 6);
    if (newGear == s.gear) return;

    int requestedDirection = (newGear == -1) ? -1 : 1;
    if (newGear != 0 && requestedDirection != s.motionDirection && s.wheelRPM > DIRECTION_CHANGE_STOP_RPM) {
      setStatus(s, "Berhenti sebelum pindah antara gigi maju dan reverse", 120);
      return;
    }

    if (newGear != 0 && !bypassClutch && !s.autoShift && (s.clutchPedal * 100.0) < 65.0) {
      if (s.engineRunning) {
        triggerStall(s, "STALL NGEJEGLEK! Ganti gigi wajib injak kopling!", 1.0);
      } else {
        s.joltTimer = 12;
        s.joltStrength = 0.4;
        setStatus(s, "Injak kopling (>=65%) untuk masuk gigi", 120);
      }
      return;
    }

    s.gear = newGear;
    s.isReverseGear = (s.gear == -1);
    if (newGear != 0) {
      s.motionDirection = requestedDirection;
    }
  }

  float computeTorque(float rpm, float gas, float boost) {
    if (gas <= 0.01) return 0.0;
    float naCurve;
    if (rpm < 1800.0) {
      naCurve = map(constrain(rpm, 500, 1800), 500, 1800, 0.14, 0.42);
    } else if (rpm < 3400.0) {
      naCurve = map(rpm, 1800, 3400, 0.42, 0.82);
    } else if (rpm <= 6000.0) {
      naCurve = map(rpm, 3400, 6000, 0.82, 1.05);
    } else {
      naCurve = map(constrain(rpm, 6000, OVER_REV_CAP), 6000, OVER_REV_CAP, 1.05, 0.72);
    }
    return (naCurve + boost * 0.92) * gas;
  }

  void update(State s, float dt) {
    float dtScale = constrain(dt * 60.0, 0.3, 2.5);

    // 1. Ramping input keyboard + gabung dengan pedal mouse
    s.kbGasRaw = s.isGasPressed ? min(1.0, s.kbGasRaw + 0.075 * dtScale) : max(0.0, s.kbGasRaw - 0.11 * dtScale);
    s.kbBrakeRaw = s.isBrakePressed ? min(1.0, s.kbBrakeRaw + 0.11 * dtScale) : max(0.0, s.kbBrakeRaw - 0.14 * dtScale);
    s.kbClutchRaw = s.isClutchPressed ? min(1.0, s.kbClutchRaw + 0.25 * dtScale) : max(0.0, s.kbClutchRaw - 0.20 * dtScale);

    s.rawGas = constrain(max(s.kbGasRaw, s.mouseGasVal), 0.0, 1.0);
    s.gasPedal = pow(s.rawGas, 1.45);
    s.brakePedal = constrain(max(s.kbBrakeRaw, s.mouseBrakeVal), 0.0, 1.0);

    float manualClutch = constrain(max(s.kbClutchRaw, s.mouseClutchVal), 0.0, 1.0);
    float autoClutch = 0.0;

    // Kopling otomatis penuh saat mode Auto Shift aktif
    if (s.autoShift) {
      if (!s.engineRunning || s.isCranking || s.gear == 0) {
        autoClutch = 0.85;
      } else if (s.autoShiftCooldown > 22) {
        autoClutch = 0.85;
      } else if (s.wheelRPM < 95.0) {
        if (s.rawGas > 0.03 && s.brakePedal < 0.2) {
          // Lepas kopling bertahap dari bite zone (34%) ke terkunci (0%) seiring kecepatan naik
          autoClutch = map(s.wheelRPM, 0.0, 95.0, 0.34, 0.0);
        } else {
          // Bebaskan kopling saat berhenti/mengerem agar mesin tidak stall
          autoClutch = 0.85;
        }
      }
    }

    s.clutchPedal = max(manualClutch, autoClutch);
    float clutchPct = s.clutchPedal * 100.0;

    if (clutchPct > 71.0) s.clutchZone = 0;
    else if (clutchPct >= 40.0) s.clutchZone = 1;
    else if (clutchPct >= 20.0) s.clutchZone = 2;
    else s.clutchZone = 3;

    if (s.statusMsgTimer > 0) s.statusMsgTimer--;
    if (s.joltTimer > 0) s.joltTimer--;
    if (s.stallSoundTimer > 0) s.stallSoundTimer--;
    if (s.bovTimer > 0) s.bovTimer--;
    if (s.startGraceTimer > 0) s.startGraceTimer--;
    if (s.autoShiftCooldown > 0) s.autoShiftCooldown--;

    // Auto Shift penuh (upshift adaptif terhadap bukaan gas & downshift hingga gigi 1)
    if (s.autoShift && s.engineRunning && s.gear > 0 && s.autoShiftCooldown == 0) {
      float upshiftRPM = lerp(3200.0, 6650.0, s.rawGas);
      if (s.engineRPM > upshiftRPM && s.gear < 6 && s.rawGas > 0.08 && s.wheelRPM >= 95.0) {
        shiftGear(s, s.gear + 1, true);
        s.autoShiftCooldown = 32;
      } else if (s.engineRPM < 2050.0 && s.gear > 1) {
        shiftGear(s, s.gear - 1, true);
        s.autoShiftCooldown = 28;
      }
    }

    float gearRatio = (s.gear > 0) ? GEAR_RATIOS[s.gear] : ((s.gear == -1) ? REVERSE_RATIO : 0.0);
    float totalRatio = gearRatio * FINAL_DRIVE;
    float wheelInertia = 11.5;
    float wheelDrag = 0.0052 * s.wheelRPM + 0.0000021 * s.wheelRPM * s.wheelRPM;

    s.driveTorque = 0;
    s.chatterIntensity = 0;
    s.overRevIntensity = 0;
    s.luggingIntensity = 0;
    s.revLimiterActive = false;
    s.wheelspinActive = false;

    // 2. Proses Starter
    if (s.isCranking) {
      s.effectiveGas = 0;
      s.crankTimer--;
      s.engineRPM = lerp(s.engineRPM, 285 + sin(s.crankTimer * 1.6) * 45, 0.4 * dtScale);
      if (s.crankTimer <= 0) {
        s.isCranking = false;
        s.engineRunning = true;
        s.engineRPM = 1220;
        s.startGraceTimer = 45;
        setStatus(s, s.autoShift ? "Mesin menyala! (AutoShift aktif - langsung gas)" : "Mesin menyala! Gunakan kopling 20-40% untuk mulai jalan", 160);
      }
      applyBrakesAndMotion(s, wheelDrag, wheelInertia, totalRatio, dtScale, dt);
      return;
    }

    // 3. Mesin Mati / Stall
    if (!s.engineRunning) {
      s.effectiveGas = 0;
      s.turboBoost = max(0.0, s.turboBoost - 0.08 * dtScale);
      if (s.gear != 0 && clutchPct < 40.0 && s.wheelRPM > 10) {
        float compDrag = (0.30 * totalRatio) / wheelInertia;
        s.wheelRPM = max(0, s.wheelRPM - compDrag * dtScale);
        s.engineRPM = lerp(s.engineRPM, min(MAX_RPM, s.wheelRPM * totalRatio * 0.7), 0.25 * dtScale);
      } else {
        s.engineRPM = lerp(s.engineRPM, 0.0, 0.22 * dtScale);
      }
      applyBrakesAndMotion(s, wheelDrag, wheelInertia, totalRatio, dtScale, dt);
      return;
    }

    // 4. Mesin Hidup - Evaluasi Kopling & Transmisi
    float rawSyncRPM = (s.gear != 0) ? s.wheelRPM * totalRatio : 0.0;
    s.syncRPM = (s.gear != 0) ? constrain(rawSyncRPM, 0.0, OVER_REV_CAP) : IDLE_RPM;
    s.rpmMismatch = abs(s.engineRPM - s.syncRPM);

    boolean shiftThrottleCut = (s.autoShift && s.autoShiftCooldown > 22);
    float activeGas = shiftThrottleCut ? 0.0 : s.gasPedal;
    int absGear = abs(s.gear);

    if (s.gear == 0 || s.clutchZone == 0) {
      s.effectiveGas = activeGas;
      s.driveTorque = 0.0;
      updateFreeEngineRPM(s, activeGas, dtScale);
      s.wheelRPM = max(0, s.wheelRPM - (wheelDrag / wheelInertia) * dtScale);
    } else if (s.clutchZone == 1) {
      s.effectiveGas = activeGas;
      float slipEngage = map(clutchPct, 71.0, 40.0, 0.06, 0.30);
      float gearBurden = 1.0 / (1.0 + (absGear - 1) * 0.55);

      if (rawSyncRPM < 950.0) {
        s.chatterIntensity = constrain(0.42 + activeGas * 0.58, 0.42, 1.0);
        float rawTorque = computeTorque(max(s.engineRPM, 1100), max(activeGas, 0.12), s.turboBoost * 0.25);
        s.driveTorque = rawTorque * totalRatio * slipEngage * 1.45 * gearBurden;
        float netAccel = (s.driveTorque - wheelDrag - 1.2) / (wheelInertia * 1.6);
        if (activeGas > 0.04) {
          s.wheelRPM = constrain(s.wheelRPM + max(0.02, netAccel * 0.35) * dtScale, 0.0, 32.0);
        } else {
          s.wheelRPM = max(0, s.wheelRPM - (wheelDrag / wheelInertia + 0.25) * dtScale);
        }
        float bogTarget = lerp(IDLE_RPM + 60, 2250, activeGas) * (0.65 + 0.35 * gearBurden);
        float judder = sin((s.wheelAngle + frameCount) * 0.85) * 140.0 * s.chatterIntensity;
        s.engineRPM = lerp(s.engineRPM, max(620.0, bogTarget + judder), 0.16 * dtScale);
      } else {
        s.chatterIntensity = 0.35;
        float torqueOut = computeTorque(s.engineRPM, activeGas, s.turboBoost);
        s.driveTorque = torqueOut * totalRatio * 4.8 * slipEngage;
        s.wheelRPM = max(0, s.wheelRPM + ((s.driveTorque - wheelDrag) / wheelInertia) * dtScale);
        float slipFlare = rawSyncRPM + activeGas * 1450.0;
        s.engineRPM = lerp(s.engineRPM, constrain(slipFlare, IDLE_RPM, MAX_RPM), 0.16 * dtScale);
      }
    } else if (s.clutchZone == 2) {
      s.effectiveGas = activeGas;
      float bite = constrain(map(clutchPct, 40.0, 20.0, 0.22, 1.0), 0.22, 1.0);
      float gearBurden = 1.0 / (1.0 + (absGear - 1) * 0.35);

      if (rawSyncRPM < 1100.0) {
        float idleCreepDrive = 0.28 * bite;
        float torqueOut = computeTorque(max(s.engineRPM, IDLE_RPM), max(activeGas, idleCreepDrive), s.turboBoost);
        s.driveTorque = torqueOut * totalRatio * (8.5 * bite) * gearBurden;
        float targetCreepWheel = lerp(18.0, 95.0, bite) * lerp(0.55, 1.55, activeGas) * gearBurden;
        float wheelAccel = (s.driveTorque - wheelDrag) / wheelInertia;
        s.wheelRPM = max(0, s.wheelRPM + wheelAccel * dtScale);
        if (s.wheelRPM < targetCreepWheel) {
          s.wheelRPM = lerp(s.wheelRPM, targetCreepWheel, 0.055 * bite * dtScale);
        }
        float loadedRPM = max(IDLE_RPM, lerp(IDLE_RPM + 120, 3400, activeGas) * (1.0 - 0.22 * bite));
        s.engineRPM = lerp(s.engineRPM, max(loadedRPM, rawSyncRPM), 0.18 * dtScale);
      } else {
        float torqueOut = computeTorque(s.engineRPM, activeGas, s.turboBoost);
        s.driveTorque = torqueOut * totalRatio * 10.2 * bite;
        s.wheelRPM = max(0, s.wheelRPM + ((s.driveTorque - wheelDrag) / wheelInertia) * dtScale);
        s.engineRPM = lerp(s.engineRPM, constrain(rawSyncRPM + activeGas * 450.0 * (1.0 - bite), IDLE_RPM, OVER_REV_CAP), 0.24 * dtScale);
      }
    } else {
      if (rawSyncRPM < 540.0) {
        boolean highRpmLaunch = (s.engineRPM >= 3800.0 && activeGas >= 0.45 && absGear <= 2 && s.brakePedal < 0.25);
        boolean rollingGear1Pull = (s.wheelRPM >= 30.0 && absGear == 1 && activeGas >= 0.12 && s.brakePedal < 0.10);
        if (highRpmLaunch) {
          s.wheelspinActive = true;
          s.effectiveGas = activeGas;
          s.driveTorque = computeTorque(s.engineRPM, activeGas, s.turboBoost) * totalRatio * 14.0;
          s.wheelRPM += (16.0 + activeGas * 22.0) * dtScale;
          s.engineRPM = lerp(s.engineRPM, max(3200.0, s.wheelRPM * totalRatio), 0.14 * dtScale);
        } else if (rollingGear1Pull) {
          s.effectiveGas = activeGas;
          s.driveTorque = computeTorque(max(s.engineRPM, IDLE_RPM), activeGas, s.turboBoost) * totalRatio * 11.5;
          s.wheelRPM = max(0, s.wheelRPM + ((s.driveTorque - wheelDrag) / wheelInertia) * dtScale);
          s.engineRPM = lerp(s.engineRPM, max(620.0, s.wheelRPM * totalRatio), 0.25 * dtScale);
        } else if (s.startGraceTimer == 0) {
          s.effectiveGas = activeGas;
          s.wheelRPM += (0.8 + activeGas * 0.9) * dtScale;
          float stallDropRate = (95.0 + (20.0 - clutchPct) * 6.5 + s.brakePedal * 120.0) * dtScale;
          s.engineRPM = max(0.0, s.engineRPM - stallDropRate);
          if (s.engineRPM < STALL_RPM) {
            triggerStall(s, "STALL! Kopling dilepas (" + int(clutchPct) + "%) saat mobil terlalu pelan", 0.75);
          }
        }
      } else {
        s.effectiveGas = activeGas;
        float torqueOut = computeTorque(s.engineRPM, activeGas, s.turboBoost);

        if (activeGas > 0.02 && s.engineRPM < 7160.0) {
          s.driveTorque = torqueOut * totalRatio * 12.2;
          if (s.engineRPM < 1850.0) {
            s.luggingIntensity = constrain(map(s.engineRPM, 1850.0, 780.0, 0.0, 1.0) * activeGas, 0.0, 1.0);
          }
        } else if (activeGas > 0.02 && s.engineRPM >= 7160.0 && rawSyncRPM <= MAX_RPM + 80) {
          s.revLimiterActive = true;
          s.driveTorque = 0.0;
        }

        float engineBrake = 0.0;
        if (activeGas <= 0.02 || rawSyncRPM > s.engineRPM + 120.0) {
          float highRpmDrag = (s.engineRPM > 4200.0) ? (s.engineRPM - 4200.0) * 0.00045 : 0.0;
          engineBrake = (0.14 * totalRatio) + (0.004 * s.wheelRPM) + highRpmDrag * totalRatio;
        }

        float wheelAccel = (s.driveTorque - wheelDrag - engineBrake * 1.15) / wheelInertia;
        s.wheelRPM = max(0.0, s.wheelRPM + wheelAccel * dtScale);

        float targetLockedRPM = constrain(s.wheelRPM * totalRatio, 0.0, OVER_REV_CAP);
        if (targetLockedRPM > s.engineRPM + 400.0) {
          s.engineRPM = lerp(s.engineRPM, targetLockedRPM, 0.42 * dtScale);
        } else {
          s.engineRPM = lerp(s.engineRPM, targetLockedRPM, 0.50 * dtScale);
        }

        if (s.engineRPM > MAX_RPM + 40.0) {
          s.overRevIntensity = constrain((s.engineRPM - MAX_RPM) / 1400.0, 0.25, 1.0);
        }
        if (s.engineRPM < STALL_RPM && s.startGraceTimer == 0) {
          triggerStall(s, "STALL! RPM jatuh terlalu rendah", 0.65);
        }
      }
    }

    // 5. Turbo Boost & Blow-Off Valve
    float throttleLoad = (s.gear != 0 && s.clutchZone >= 2) ? s.effectiveGas : activeGas;
    float targetBoost = 0.0;
    if (throttleLoad > 0.22 && s.engineRPM > 2200.0) {
      targetBoost = constrain(map(s.engineRPM, 2200.0, 5600.0, 0.12, 1.0) * throttleLoad, 0.0, 1.0);
    }
    if (s.prevThrottle > 0.35 && throttleLoad < 0.15 && s.turboBoost > 0.30) {
      s.bovTimer = 30;
    }
    s.prevThrottle = throttleLoad;
    s.turboBoost = lerp(s.turboBoost, targetBoost, (targetBoost > s.turboBoost ? 0.055 : 0.18) * dtScale);

    applyBrakesAndMotion(s, wheelDrag, wheelInertia, totalRatio, dtScale, dt);
  }

  private void updateFreeEngineRPM(State s, float activeGas, float dtScale) {
    if (activeGas > 0.02) {
      if (s.engineRPM >= 7160.0) {
        s.revLimiterActive = true;
        s.engineRPM -= 145.0 * dtScale;
      } else {
        float targetFree = lerp(IDLE_RPM, MAX_RPM, constrain(activeGas * 1.75, 0.0, 1.0));
        float climbRate = lerp(0.06, 0.22, activeGas) * dtScale;
        s.engineRPM = lerp(s.engineRPM, targetFree, climbRate);
      }
    } else {
      s.engineRPM = lerp(s.engineRPM, IDLE_RPM, 0.065 * dtScale);
    }
  }

  private void applyBrakesAndMotion(State s, float wheelDrag, float wheelInertia, float totalRatio, float dtScale, float dt) {
    if (s.brakePedal > 0.02) {
      float brakeCurve = pow(s.brakePedal, 1.25);
      s.wheelRPM = max(0.0, s.wheelRPM - ((brakeCurve * 145.0) / wheelInertia) * dtScale);
      if (s.engineRunning && s.gear != 0 && s.clutchZone == 3 && s.startGraceTimer == 0) {
        float brakedRPM = s.wheelRPM * totalRatio;
        s.engineRPM = min(s.engineRPM, max(0.0, brakedRPM));
        if (brakedRPM < STALL_RPM) {
          triggerStall(s, "STALL! Berhenti/ngerem tanpa injak kopling", 0.65);
        }
      }
    }

    s.speedKmh = s.wheelRPM * KMH_PER_WHEEL_RPM;
    float dir = s.motionDirection;
    // Konversi km/h ke unit dunia ResingAseli (1 meter = 20 unit -> 1 km/h = 20 / 3.6 unit/s)
    s.speed = dir * s.speedKmh * (20.0 / 3.6);

    s.wheelAngle -= (s.speed / 11.0) * dt;
    s.terrainScrollZ = ((s.terrainScrollZ + s.speed * dt) % s.SEGMENT_LEN + s.SEGMENT_LEN) % s.SEGMENT_LEN;

    updateSegments(s);
  }

  void updateSegments(State s) {
    if (!scrollInitialized) {
      prevScrollZ = s.terrainScrollZ;
      scrollInitialized = true;
    }

    float deltaScroll = s.terrainScrollZ - prevScrollZ;
    if (deltaScroll < -s.SEGMENT_LEN * 0.5) {
      s.passedSegments++;
    } else if (deltaScroll > s.SEGMENT_LEN * 0.5) {
      s.passedSegments--;
    }
    prevScrollZ = s.terrainScrollZ;

    ensureUpcomingSpawns(s);
  }

  void ensureUpcomingSpawns(State s) {
    while (nextHalteSeg <= s.passedSegments + VIEW_AHEAD_SEGS) {
      while (isDepanPnjSegment(nextHalteSeg) || isPutCoveredSegment(nextHalteSeg)) {
        nextHalteSeg++;
      }
      for (int i = 0; i < MAX_SPAWN_SLOTS - 1; i++) {
        halteSegs[i] = halteSegs[i + 1];
      }
      halteSegs[MAX_SPAWN_SLOTS - 1] = nextHalteSeg;
      nextHalteSeg += (long) random(HALTE_MIN_SEG_GAP, HALTE_MAX_SEG_GAP + 1);
    }

    while (nextPenandaSeg <= s.passedSegments + VIEW_AHEAD_SEGS) {
      while (isHalteSegment(nextPenandaSeg) || isDepanPnjSegment(nextPenandaSeg) || isPutCoveredSegment(nextPenandaSeg)) {
        nextPenandaSeg++;
      }
      int idx = (int) random(s.JURUSAN_COUNT);
      for (int i = 0; i < MAX_SPAWN_SLOTS - 1; i++) {
        penandaSegs[i] = penandaSegs[i + 1];
        penandaJurusan[i] = penandaJurusan[i + 1];
      }
      penandaSegs[MAX_SPAWN_SLOTS - 1] = nextPenandaSeg;
      penandaJurusan[MAX_SPAWN_SLOTS - 1] = idx;
      nextPenandaSeg += (long) random(PENANDA_MIN_SEG_GAP, PENANDA_MAX_SEG_GAP + 1);
    }
  }

  boolean isDepanPnjSegment(long seg) {
    // Selalu muncul di 50 m pertama (segmen 5) dan setiap 1 km (100 segmen x 10 m)
    return seg >= 5 && ((seg - 5) % 100 == 0);
  }

  boolean isPutSegment(long seg) {
    // Muncul setiap 500 m (50 segmen x 10 m): 500 m, 1000 m, 1500 m, dst.
    return seg >= 50 && (seg % 50 == 0);
  }

  boolean isPutCoveredSegment(long seg) {
    // PUT.obj panjangnya 30 m (3 segmen: seg, seg+1, seg+2)
    return isPutSegment(seg) || isPutSegment(seg - 1) || isPutSegment(seg - 2);
  }

  boolean isHalteSegment(long seg) {
    for (int i = 0; i < MAX_SPAWN_SLOTS; i++) {
      if (halteSegs[i] == seg) return true;
    }
    return false;
  }

  int getPenandaJurusan(long seg) {
    for (int i = 0; i < MAX_SPAWN_SLOTS; i++) {
      if (penandaSegs[i] == seg) return penandaJurusan[i];
    }
    return -1;
  }
}
