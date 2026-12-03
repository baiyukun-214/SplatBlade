// Per-splat shading, run on the GPU for every splat of a mesh, every frame.
// Supports per-entity hit-flash (white/gold impact flash on damage) via an
// optional dynoFloat uniform.

import * as THREE from 'three';
import { dyno, SplatMesh, type GsplatModifier } from '@sparkjsdev/spark';

const AMBIENT_LOW = 0.36, AMBIENT_HIGH = 0.58, DIFFUSE = 0.62;
const KEY_LIGHT = 'normalize(vec3(0.45, 0.8, 0.4))';
const f = (n: number) => n.toFixed(4);

/** Uniforms every model modifier reads; set them once, all meshes follow. */
export const shadeUniforms = {
  camera: dyno.dynoVec3(new THREE.Vector3()),
  bands: dyno.dynoFloat(4),
  exposure: dyno.dynoFloat(1),
};

export interface ModelShadeOptions {
  cull?: boolean;
  /** Optional 0..1 hit-flash uniform (mixes model toward bright white-gold). */
  flash?: ReturnType<typeof dyno.dynoFloat>;
}

/**
 * Lights a moving model. `cull` hides splats facing away from the camera.
 */
export function modelShade({ cull = true, flash }: ModelShadeOptions = {}): GsplatModifier {
  const u = shadeUniforms;
  const flashVal = flash ?? dyno.dynoConst('float', 0);
  const inputs = {
    cam: u.camera,
    bands: u.bands,
    exposure: u.exposure,
    cull: dyno.dynoConst('float', cull ? 1 : 0),
    flash: flashVal,
  };
  const inTypes = {
    gsplat: dyno.Gsplat,
    cam: 'vec3',
    bands: 'float',
    exposure: 'float',
    cull: 'float',
    flash: 'float',
  } as const;

  return dyno.dynoBlock({ gsplat: dyno.Gsplat }, { gsplat: dyno.Gsplat }, ({ gsplat }) => {
    const node = new dyno.Dyno({
      inTypes,
      outTypes: { gsplat: dyno.Gsplat },
      inputs: { gsplat, ...inputs },
      statements: ({ inputs: i, outputs: o }) => [`
      ${o.gsplat} = ${i.gsplat};
      {
        vec3 n = quatVec(${o.gsplat}.quaternion, vec3(0.0, 0.0, 1.0));
        vec3 p = ${o.gsplat}.center;
        vec3 albedo = ${o.gsplat}.rgba.rgb;
        float flags = ${o.gsplat}.rgba.a;
        bool emissive = (flags < 0.95 && flags > 0.85) || flags < 0.75;
        bool twoSided = flags < 0.85;

        vec3 toCam = ${i.cam} - p;
        float dist = length(toCam);
        float facing = dot(n, toCam / dist);
        float alpha = 1.0;
        if (${i.cull} > 0.5 && !twoSided && facing < -0.08) alpha = 0.0;
        if (twoSided && facing < 0.0) n = -n;

        float ndl = dot(n, ${KEY_LIGHT});
        float light = mix(${f(AMBIENT_LOW)}, ${f(AMBIENT_HIGH)}, n.y * 0.5 + 0.5) + ${f(DIFFUSE)} * max(ndl, 0.0) + 0.22 * max(facing, 0.0);
        if (${i.bands} > 0.5) light = (floor(light * ${i.bands}) + 0.5) / ${i.bands};
        vec3 col = albedo * light * ${i.exposure};
        col *= mix(vec3(0.92, 0.95, 1.05), vec3(1.04, 1.0, 0.95), step(0.0, ndl));
        if (emissive) col = albedo * 1.15;
        if (${i.flash} > 0.01) col = mix(col, vec3(1.0, 0.96, 0.82), clamp(${i.flash}, 0.0, 1.0));
        ${o.gsplat}.rgba = vec4(clamp(col, 0.0, 1.0), alpha);
      }`],
    });
    return { gsplat: node.outputs.gsplat };
  });
}

export function swayFx(strength = 1): GsplatModifier {
  const k = f(strength);
  return dyno.dynoBlock({ gsplat: dyno.Gsplat }, { gsplat: dyno.Gsplat }, ({ gsplat }) => {
    const node = new dyno.Dyno({
      inTypes: { gsplat: dyno.Gsplat, t: 'float' },
      outTypes: { gsplat: dyno.Gsplat },
      inputs: { gsplat, t: SplatMesh.dynoTime },
      statements: ({ inputs: i, outputs: o }) => [`
      ${o.gsplat} = ${i.gsplat};
      {
        vec3 p = ${o.gsplat}.center;
        p.x += 0.045 * ${k} * sin(${i.t} * 1.6 + p.x * 0.9 + p.z * 0.5);
        p.z += 0.03 * ${k} * cos(${i.t} * 1.3 + p.z * 0.8 - p.x * 0.4);
        ${o.gsplat}.center = p;
      }`],
    });
    return { gsplat: node.outputs.gsplat };
  });
}
