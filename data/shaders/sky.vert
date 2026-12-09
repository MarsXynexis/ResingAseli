uniform mat4 transform;
uniform float uFlipY;

attribute vec4 position;
varying vec3 vDir;

void main() {
  vec3 p = position.xyz;
  p.y *= uFlipY;
  vDir = normalize(p);
  gl_Position = transform * position;
}