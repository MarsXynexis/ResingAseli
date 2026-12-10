// Fragment shader Shadow Map: menyimpan nilai kedalaman piksel dari sumber cahaya
#ifdef GL_ES
precision mediump float;
#endif

void main() {
  // Mengemas kedalaman (0..1) ke format 16-bit RG untuk mencegah shadow banding
  float d = gl_FragCoord.z;
  float hi = floor(d * 255.0) / 255.0;
  float lo = fract(d * 255.0);
  gl_FragColor = vec4(hi, lo, 0.0, 1.0);
}