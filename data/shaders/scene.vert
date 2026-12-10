// Vertex shader Scene Utama: menyiapkan posisi view/world/light space dan normal untuk pencahayaan & bayangan
uniform mat4 transform;
uniform mat4 modelview;
uniform mat3 normalMatrix;
uniform mat4 uInvView; // Invers view matrix untuk mengubah view space kembali ke world space
uniform mat4 uLightVP; // Matriks projection * modelview kamera cahaya (untuk koordinat shadow map)

attribute vec4 position;
attribute vec4 color;
attribute vec3 normal;

varying vec4 vertColor;
varying vec3 vViewPos;
varying vec3 vViewNormal;
varying vec3 vLocalPos;
varying vec3 vWorldPos;
varying vec4 vShadowCoord;

void main() {
  vec4 viewPos = modelview * position;
  vec4 worldPos = uInvView * viewPos;

  vViewPos = viewPos.xyz;
  vViewNormal = normalize(normalMatrix * normal); // Transformasi normal ke view space
  vLocalPos = position.xyz;                       // Posisi lokal objek (terkunci pada segmen saat scroll)
  vWorldPos = worldPos.xyz;                       // Posisi dunia (untuk Contact AO mobil)
  vShadowCoord = uLightVP * worldPos;             // Proyeksi titik ke ruang shadow map
  vertColor = color;

  gl_Position = transform * position;
}