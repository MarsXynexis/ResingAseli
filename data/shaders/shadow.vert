// Vertex shader Shadow Map: memproyeksikan geometri dari sudut pandang kamera cahaya
uniform mat4 transform;

attribute vec4 position;

void main() {
  gl_Position = transform * position;
}