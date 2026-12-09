uniform mat4 transform;
uniform mat4 modelview;
uniform mat3 normalMatrix;
uniform mat4 uInvView;
uniform mat4 uLightVP;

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
  vViewNormal = normalize(normalMatrix * normal);
  vLocalPos = position.xyz;
  vWorldPos = worldPos.xyz;
  vShadowCoord = uLightVP * worldPos;
  vertColor = color;

  gl_Position = transform * position;
}