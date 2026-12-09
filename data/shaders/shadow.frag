#ifdef GL_ES
precision mediump float;
#endif

void main() {
  // Simpan kedalaman (0..1) dalam 16-bit RG agar bayangan tidak bergaris (banding)
  float d = gl_FragCoord.z;
  float hi = floor(d * 255.0) / 255.0;
  float lo = fract(d * 255.0);
  gl_FragColor = vec4(hi, lo, 0.0, 1.0);
}