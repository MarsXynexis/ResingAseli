#ifdef GL_ES
precision mediump float;
#endif

uniform sampler2D texture;
uniform sampler2D uBloomTex;
uniform float uBloomStrength;
uniform float uExposure;

varying vec4 vertTexCoord;

vec3 acesFilm(vec3 x) {
  float a = 2.51;
  float b = 0.03;
  float c = 2.43;
  float d = 0.59;
  float e = 0.14;
  return clamp((x * (a * x + b)) / (x * (c * x + d) + e), 0.0, 1.0);
}

void main() {
  vec3 sceneCol = texture2D(texture, vertTexCoord.st).rgb;
  vec3 bloomCol = texture2D(uBloomTex, vertTexCoord.st).rgb;

  vec3 hdr = (sceneCol + bloomCol * uBloomStrength) * uExposure;
  vec3 mapped = acesFilm(hdr);

  gl_FragColor = vec4(mapped, 1.0);
}