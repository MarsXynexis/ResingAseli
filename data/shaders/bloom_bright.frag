#ifdef GL_ES
precision mediump float;
#endif

uniform sampler2D texture;
uniform float uThreshold;

varying vec4 vertTexCoord;

void main() {
  vec3 col = texture2D(texture, vertTexCoord.st).rgb;
  float brightness = dot(col, vec3(0.2126, 0.7152, 0.0722));
  float soft = smoothstep(uThreshold, uThreshold + 0.15, brightness);
  gl_FragColor = vec4(col * soft, 1.0);
}