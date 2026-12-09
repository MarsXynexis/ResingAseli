class Animation {
  final int HALTE_MIN_SEG_GAP = 10;
  final int HALTE_MAX_SEG_GAP = 20;
  final int PENANDA_MIN_SEG_GAP = 6;
  final int PENANDA_MAX_SEG_GAP = 12;
  final int VIEW_AHEAD_SEGS = 14;
  final int MAX_SPAWN_SLOTS = 8;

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

  void update(State s, float dt) {
    // 1. Interpolasi Pedal
    s.gasPedal = lerp(s.gasPedal, s.isGasPressed ? 1.0 : 0.0, 6.0 * dt);
    s.brakePedal = lerp(s.brakePedal, s.isBrakePressed ? 1.0 : 0.0, 8.0 * dt);

    // 2. Pemetaan Engine RPM
    float maxSpd = s.isReverseGear ? 180.0 : 620.0;
    float speedRatio = constrain(abs(s.speed) / maxSpd, 0.0, 1.0);
    float targetRPM = lerp(780, 7200, speedRatio * 0.82 + s.gasPedal * 0.18);
    s.engineRPM = lerp(s.engineRPM, targetRPM, 6.0 * dt);

    // 3. Kecepatan Maju & Mundur Lurus
    if (s.isBrakePressed) {
      if (s.speed > 0) s.speed = max(0, s.speed - 280 * dt);
      else             s.speed = min(0, s.speed + 280 * dt);
    } else if (s.isGasPressed) {
      if (s.isReverseGear) {
        if (s.speed > 0) {
          s.speed = max(0, s.speed - 280 * dt);
        } else {
          float rpmFactor = constrain((s.engineRPM - 780.0) / (7200.0 - 780.0), 0.0, 1.0);
          float targetReverseSpeed = -rpmFactor * 180.0;
          s.speed = lerp(s.speed, targetReverseSpeed, 1.5 * dt);
        }
      } else {
        if (s.speed < 0) {
          s.speed = min(0, s.speed + 280 * dt);
        } else {
          s.speed = lerp(s.speed, 620, 0.85 * dt);
        }
      }
    } else {
      if (s.speed > 0) s.speed = max(0, s.speed - 75 * dt);
      else             s.speed = min(0, s.speed + 75 * dt);
    }

    // 4. Rotasi Roda & Looping Terrain Lurus
    s.wheelAngle -= (s.speed / 11.0) * dt;
    s.terrainScrollZ = ((s.terrainScrollZ + s.speed * dt) % s.SEGMENT_LEN + s.SEGMENT_LEN) % s.SEGMENT_LEN;

    // 5. Pelacakan Segmen & Spawning Halte/Penanda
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
      for (int i = 0; i < MAX_SPAWN_SLOTS - 1; i++) {
        halteSegs[i] = halteSegs[i + 1];
      }
      halteSegs[MAX_SPAWN_SLOTS - 1] = nextHalteSeg;
      nextHalteSeg += (long) random(HALTE_MIN_SEG_GAP, HALTE_MAX_SEG_GAP + 1);
    }

    while (nextPenandaSeg <= s.passedSegments + VIEW_AHEAD_SEGS) {
      if (isHalteSegment(nextPenandaSeg)) {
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
