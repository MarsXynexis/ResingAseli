#ifdef GL_ES
precision mediump float;
#endif

uniform sampler2D texture;
uniform vec2 uTexelOffset;

varying vec4 vertTexCoord;

void main() {
  vec2 uv = vertTexCoord.st;
  vec3 result = texture2D(texture, uv).rgb * 0.227027;

  result += texture2D(texture, uv + uTexelOffset * 1.384615).rgb * 0.316216;
  result += texture2D(texture, uv - uTexelOffset * 1.384615).rgb * 0.316216;
  result += texture2D(texture, uv + uTexelOffset * 3.230769).rgb * 0.070270;
  result += texture2D(texture, uv - uTexelOffset * 3.230769).rgb * 0.070270;

  gl_FragColor = vec4(result, 1.0);
}