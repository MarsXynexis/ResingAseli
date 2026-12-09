// TODO [Anggota 2 - Animasi]: Kembangkan kurva akselerasi, inersia, dan respons RPM berbasis dt
class Animation {
  void update(State s, float dt) {
    // 1. Input Pedal Sederhana
    s.gasPedal = lerp(s.gasPedal, s.isGasPressed ? 1.0 : 0.0, 6.0 * dt);
    s.brakePedal = lerp(s.brakePedal, s.isBrakePressed ? 1.0 : 0.0, 8.0 * dt);
    
    float maxSpd = s.isReverseGear ? 180 : 620.0;
    float speedRatio = constrain(abs(s.speed) / maxSpd, 0.0, 1.0);
    float targetRPM = lerp(780, 7200, speedRatio * 0.82 + s.gasPedal * 0.18);
    s.engineRPM = lerp(s.engineRPM, targetRPM, 6.0 * dt);

    // 2. Kecepatan Maju Lurus
    if (s.isBrakePressed) {
      // Rem: memperlambat ke 0 dari arah maju maupun mundur
      if (s.speed > 0) s.speed = max(0, s.speed - 280 * dt);
      else             s.speed = min(0, s.speed + 280 * dt);
    } else if (s.isGasPressed) {
      if (s.isReverseGear) {
        if (s.speed > 0) {
          s.speed = max(0, s.speed - 280 * dt);
        } else {
          // 3. Pemetaan RPM Mesin untuk Suara & HUD
          float rpmFactor = constrain((s.engineRPM - 780.0) / (7200.0 - 780.0), 0.0, 1.0);
          float targetReverseSpeed = -rpmFactor * 180.0;
          s.speed = lerp(s.speed, targetReverseSpeed, 1.5 * dt);
        }
      } else {
        if (s.speed < 0) {
          s.speed = min(0, s.speed + 280 * dt);
        } else {
          s.speed = lerp(s.speed, 620, 0.85 *dt);
        }
      }
    } else {
      // Lepas pedal (coasting): melambat pelan dari 0 dari arah maju maupun mundur
      if (s.speed > 0) s.speed = max(0, s.speed - 75 * dt);
      else             s.speed = min(0, s.speed + 75 * dt);
    }


    // 4. Rotasi Roda & Looping Terrain Lurus
    s.wheelAngle -= (s.speed / 11.0) * dt;
    s.terrainScrollZ = ((s.terrainScrollZ + s.speed * dt) % s.SEGMENT_LEN + s.SEGMENT_LEN) % s.SEGMENT_LEN;
  }
}
