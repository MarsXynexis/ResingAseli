// Vertex shader Sky Dome: menghitung arah pandang per vertex untuk pewarnaan langit
uniform mat4 transform;
uniform float uFlipY; // 1.0 = normal, -1.0 = dibalik vertikal untuk pantulan air

attribute vec4 position;
varying vec3 vDir;

void main() {
  vec3 p = position.xyz;
  p.y *= uFlipY;
  vDir = normalize(p); // Vektor arah dari pusat bola langit ke vertex
  gl_Position = transform * position;
}