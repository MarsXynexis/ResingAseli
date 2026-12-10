class State {
  // Fisika & Mesin
  float speed = 0;
  float speedKmh = 0;
  float engineRPM = 780;
  float wheelRPM = 0;
  float syncRPM = 780;
  float rpmMismatch = 0;
  float turboBoost = 0;
  float driveTorque = 0;

  float rawGas = 0;
  float gasPedal = 0;
  float effectiveGas = 0;
  float brakePedal = 0;
  float clutchPedal = 0;

  boolean isGasPressed = false;
  boolean isBrakePressed = false;
  boolean isClutchPressed = false;
  boolean isReverseGear = false;
  int motionDirection = 1;

  float kbGasRaw = 0;
  float kbBrakeRaw = 0;
  float kbClutchRaw = 0;

  int activeGuiPedal = 0; // 0 = none, 1 = kopling, 2 = rem, 3 = gas
  float mouseClutchVal = 0;
  float mouseBrakeVal = 0;
  float mouseGasVal = 0;

  boolean isRaceMode = false;
  boolean isRaceCountdown = false;
  boolean raceFailed = false;
  float raceCountdownSeconds = 0;
  float raceDistanceMeters = 0;
  float raceTimeSeconds = 0;
  float raceResultSeconds = 0;
  boolean hasRaceResult = false;

  // Transmisi & Status Kopling (0 = Netral, 1-6 = Gigi, -1 = Reverse)
  int gear = 0;
  int clutchZone = 3; // 0=FREE(>71%), 1=HEAVY_SLIP(40-70%), 2=BITE(20-40%), 3=LOCKED(<20%)

  boolean engineRunning = true;
  boolean isCranking = false;
  boolean autoShift = false;
  boolean revLimiterActive = false;
  boolean wheelspinActive = false;

  float chatterIntensity = 0;
  float overRevIntensity = 0;
  float luggingIntensity = 0;

  int crankTimer = 0;
  int startGraceTimer = 0;
  int stallSoundTimer = 0;
  int joltTimer = 0;
  float joltStrength = 0;
  int revMatchTimer = 0;
  int autoShiftCooldown = 0;
  int bovTimer = 0;
  float prevThrottle = 0;

  String statusMsg = "Siap - Injak Kopling [C/SHIFT] >=65% untuk ganti gigi / jalan";
  int statusMsgTimer = 180;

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
