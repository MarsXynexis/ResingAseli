// Vertex shader Skyline: meneruskan koordinat tekstur dan posisi view space untuk efek kabut
uniform mat4 transform;
uniform mat4 modelview;
uniform mat4 texMatrix;

attribute vec4 position;
attribute vec4 color;
attribute vec2 texCoord;

varying vec4 vertColor;
varying vec4 vertTexCoord;
varying vec3 vViewPos;

void main() {
  vec4 viewPos = modelview * position;
  vViewPos = viewPos.xyz;
  vertColor = color;
  vertTexCoord = texMatrix * vec4(texCoord, 1.0, 1.0);
  gl_Position = transform * position;
}