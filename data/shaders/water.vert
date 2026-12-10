// Vertex shader Air: meneruskan posisi world space (untuk pola riak) dan view space (untuk refleksi & kabut)
uniform mat4 transform;
uniform mat4 modelview;

attribute vec4 position;

varying vec3 vWorldPos;
varying vec3 vViewPos;

void main() {
  vWorldPos = position.xyz;
  vViewPos = (modelview * position).xyz;
  gl_Position = transform * position;
}