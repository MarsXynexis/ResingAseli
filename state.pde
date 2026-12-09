class State {
  // Fisika & Mesin
  float speed = 0;
  float engineRPM = 780;
  float gasPedal = 0;
  float brakePedal = 0;
  boolean isGasPressed = false;
  boolean isBrakePressed = false;
  boolean isReverseGear = false;

  // Animasi Roda, Terrain, & Spawning Segmen
  float wheelAngle = 0;
  float terrainScrollZ = 0;
  final float SEGMENT_LEN = 199;
  long passedSegments = 0;
  final int JURUSAN_COUNT = 7;

  // Shading & Lingkungan: 0 = Daylight, 1 = Sunset, 2 = Night
  int timeMode = 0;
  boolean headLightOn = true;

  // Kamera & Interaksi
  int camMode = 0; // 0 = Follow Mobil, 1 = Orbit Inspect
  float orbitX = -0.35;
  float orbitY = 0.55;
  float orbitZoom = 260;
}
