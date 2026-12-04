import * as THREE from 'three';

type FlashUniform = { value: number };

export function applyActorMaterial(material: THREE.Material, flash: FlashUniform): void {
  const standard = (material as THREE.MeshStandardMaterial).isMeshStandardMaterial === true;
  const trueColor = !material.transparent && material.blending === THREE.NormalBlending;
  const originalCompile = material.onBeforeCompile;
  const originalCacheKey = material.customProgramCacheKey();
  material.onBeforeCompile = function (shader, renderer) {
    originalCompile.call(this, shader, renderer);
    shader.uniforms.uActorFlash = flash;
    shader.fragmentShader = 'uniform float uActorFlash;\n' + shader.fragmentShader;
    shader.fragmentShader = shader.fragmentShader.replace(
      '#include <opaque_fragment>',
      `
        ${standard ? `
          // Enhanced stylized cel-shading + dual warm-gold & astral-blue Fresnel rim light
          vec3 actorView = isOrthographic ? vec3(0.0, 0.0, 1.0) : normalize(vViewPosition);
          float ndv = clamp(dot(normal, actorView), 0.0, 1.0);
          float fresnel = pow(1.0 - ndv, 2.6);
          float upRim = smoothstep(-0.15, 0.75, normal.y);
          float tone = dot(totalDiffuse, vec3(0.2126, 0.7152, 0.0722));
          float shade = 0.86 + 0.09 * smoothstep(0.11, 0.16, tone)
                             + 0.10 * smoothstep(0.30, 0.38, tone)
                             + 0.06 * smoothstep(0.58, 0.68, tone);
          outgoingLight += totalDiffuse * (shade - 1.0);
          vec3 rimTint = mix(vec3(0.32, 0.60, 0.95), vec3(1.0, 0.86, 0.52), upRim);
          outgoingLight += rimTint * fresnel * 0.42;
        ` : ''}
        outgoingLight = mix(outgoingLight, vec3(1.0, 0.94, 0.75), clamp(uActorFlash, 0.0, 1.0));
        #include <opaque_fragment>
      `,
    );
    if (trueColor) {
      shader.fragmentShader = shader.fragmentShader.replace(
        '#include <dithering_fragment>',
        '#include <dithering_fragment>\n gl_FragColor.a = 2.0;',
      );
    }
  };
  material.customProgramCacheKey = () => `${originalCacheKey}/actor-${standard}-${trueColor}`;
  material.needsUpdate = true;
}

export function createActorOutlineMaterial(): THREE.MeshBasicMaterial {
  const material = new THREE.MeshBasicMaterial({
    color: new THREE.Color(0.035, 0.031, 0.058),
    side: THREE.BackSide,
    depthWrite: false,
  });
  material.onBeforeCompile = (shader) => {
    shader.vertexShader = shader.vertexShader.replace(
      '#include <project_vertex>',
      `#include <project_vertex>
      #ifdef USE_SKINNING
        vec3 inkNormal = -transformedNormal;
      #else
        vec3 inkNormal = normalMatrix * normal;
      #endif
      vec2 inkDirection = inkNormal.xy / max(length(inkNormal.xy), 0.01);
      vec2 inkAspect = vec2(projectionMatrix[0][0] / projectionMatrix[1][1], 1.0);
      gl_Position.xy += inkDirection * inkAspect * gl_Position.w * 0.0028;`,
    );
    shader.fragmentShader = shader.fragmentShader.replace(
      '#include <dithering_fragment>',
      '#include <dithering_fragment>\n gl_FragColor.a = 2.0;',
    );
  };
  return material;
}

export function attachActorOutline(source: THREE.Mesh, material: THREE.MeshBasicMaterial): void {
  if (!source.geometry.hasAttribute('normal')) return;
  const skinned = source as THREE.SkinnedMesh;
  const sourceMaterials = Array.isArray(source.material) ? source.material : [source.material];
  if (sourceMaterials.some((part) => part.transparent || part.alphaTest > 0)) return;
  // KayKit uses a double-sided atlas material on closed skinned bodies and thin accessories.
  if (!skinned.isSkinnedMesh && sourceMaterials.some((part) => part.side === THREE.DoubleSide)) return;

  let outline: THREE.Mesh;
  if (skinned.isSkinnedMesh) {
    const shell = new THREE.SkinnedMesh(source.geometry, material);
    shell.bindMode = skinned.bindMode;
    shell.bind(skinned.skeleton, skinned.bindMatrix);
    outline = shell;
  } else {
    outline = new THREE.Mesh(source.geometry, material);
  }
  outline.morphTargetDictionary = source.morphTargetDictionary;
  outline.morphTargetInfluences = source.morphTargetInfluences;
  outline.frustumCulled = false;
  outline.renderOrder = source.renderOrder + 1;
  outline.raycast = () => {};
  source.add(outline);
}
