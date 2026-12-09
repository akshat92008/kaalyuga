import * as THREE from 'three';

export interface AnimeCelOptions {
  map: THREE.Texture | null;
  tintHex?: number;
  shadowTintHex?: number;
  rimColorHex?: number;
  rimStrength?: number;
  specStrength?: number;
  emissiveHex?: number;
  emissiveIntensity?: number;
  keyLightDir?: THREE.Vector3;
}

export interface AnimeCelUniforms {
  uKeyDir: { value: THREE.Vector3 };
  uShadowTint: { value: THREE.Color };
  uRimColor: { value: THREE.Color };
  uRimStrength: { value: number };
  uSpecStrength: { value: number };
  uFlashColor: { value: THREE.Color };
  uFlashMix: { value: number };
  uUnderGlowColor: { value: THREE.Color };
  uUnderGlowStrength: { value: number };
}

let flatRampTex: THREE.DataTexture | null = null;
function getSharpCelRamp(): THREE.DataTexture {
  if (flatRampTex) return flatRampTex;
  const data = new Uint8Array([175, 255]);
  const tex = new THREE.DataTexture(data, 2, 1, THREE.RedFormat);
  tex.minFilter = THREE.NearestFilter;
  tex.magFilter = THREE.NearestFilter;
  tex.generateMipmaps = false;
  tex.needsUpdate = true;
  flatRampTex = tex;
  return tex;
}

/**
 * Custom GLSL Ufotable / Demon Slayer Cel Shader built on MeshToonMaterial.
 * Bypasses muddy multi-PointLight diffuse falloff by computing a razor-sharp
 * 2-band directional cel step + stepped anime specular + crisp silhouette rim,
 * while softening noisy photoreal Meshy micro-detail into vivid anime pigments.
 */
const smoothedTexCache = new WeakMap<object, THREE.Texture>();

/**
 * Edge-preserving 3x3 bilateral-style filter that irons out noisy Meshy AI scan
 * micro-speckles into clean smooth Demon Slayer cel paint regions while keeping
 * dark Sumi-e anatomical creases and armor trim razor-sharp.
 */
export function smoothTextureToAnimeCelFlats(
  tex: THREE.Texture | null,
  chromaBoost = 1.18
): THREE.Texture | null {
  if (!tex || typeof document === 'undefined') return tex;
  if (tex.userData?.animeFlattened) return tex;

  const img = tex.image as HTMLImageElement | HTMLCanvasElement | ImageBitmap | undefined;
  if (!img || !('width' in img) || !('height' in img) || img.width <= 0 || img.height <= 0) {
    return tex;
  }
  const key = (img as unknown as object) || tex;
  const cached = smoothedTexCache.get(key);
  if (cached) return cached;

  try {
    const w = Math.min(384, img.width);
    const h = Math.min(384, img.height);
    const canvas = document.createElement('canvas');
    canvas.width = w;
    canvas.height = h;
    const ctx = canvas.getContext('2d');
    if (!ctx) return tex;

    ctx.drawImage(img as CanvasImageSource, 0, 0, w, h);
    const src = ctx.getImageData(0, 0, w, h);
    const out = ctx.createImageData(w, h);
    const sd = src.data;
    const od = out.data;

    for (let y = 0; y < h; y++) {
      for (let x = 0; x < w; x++) {
        const i = (y * w + x) * 4;
        const r0 = sd[i];
        const g0 = sd[i + 1];
        const b0 = sd[i + 2];
        const a0 = sd[i + 3];
        if (a0 === 0) {
          od[i + 3] = 0;
          continue;
        }
        const l0 = 0.299 * r0 + 0.587 * g0 + 0.114 * b0;
        if (l0 < 22) {
          // Keep deep ink crevices pitch dark & crisp
          od[i] = r0;
          od[i + 1] = g0;
          od[i + 2] = b0;
          od[i + 3] = a0;
          continue;
        }

        let sr = 0;
        let sg = 0;
        let sb = 0;
        let sw = 0;
        for (let dy = -1; dy <= 1; dy++) {
          const yy = Math.max(0, Math.min(h - 1, y + dy));
          for (let dx = -1; dx <= 1; dx++) {
            const xx = Math.max(0, Math.min(w - 1, x + dx));
            const ni = (yy * w + xx) * 4;
            const nr = sd[ni];
            const ng = sd[ni + 1];
            const nb = sd[ni + 2];
            const diff = Math.abs(nr - r0) + Math.abs(ng - g0) + Math.abs(nb - b0);
            if (diff < 85) {
              const wt = 1.0 - diff / 95.0;
              sr += nr * wt;
              sg += ng * wt;
              sb += nb * wt;
              sw += wt;
            }
          }
        }
        let r = sw > 0 ? sr / sw : r0;
        let g = sw > 0 ? sg / sw : g0;
        let b = sw > 0 ? sb / sw : b0;

        // Clean vibrant anime saturation lift
        const luma = 0.299 * r + 0.587 * g + 0.114 * b;
        r = luma + (r - luma) * chromaBoost;
        g = luma + (g - luma) * chromaBoost;
        b = luma + (b - luma) * chromaBoost;

        od[i] = Math.max(0, Math.min(255, r | 0));
        od[i + 1] = Math.max(0, Math.min(255, g | 0));
        od[i + 2] = Math.max(0, Math.min(255, b | 0));
        od[i + 3] = a0;
      }
    }

    ctx.putImageData(out, 0, 0);
    const outTex = new THREE.CanvasTexture(canvas);
    outTex.colorSpace = THREE.SRGBColorSpace;
    outTex.flipY = tex.flipY;
    outTex.wrapS = tex.wrapS;
    outTex.wrapT = tex.wrapT;
    outTex.userData = { ...tex.userData, animeLifted: true, animeFlattened: true };
    outTex.needsUpdate = true;
    smoothedTexCache.set(key, outTex);
    return outTex;
  } catch {
    return tex;
  }
}

export function createTrueAnimeCelMaterial(opts: AnimeCelOptions): THREE.MeshToonMaterial {
  const mat = new THREE.MeshToonMaterial({
    color: opts.tintHex ?? 0xffffff,
    gradientMap: getSharpCelRamp(),
    map: opts.map ?? undefined,
    emissive: new THREE.Color(opts.emissiveHex ?? 0x120e1c),
    emissiveIntensity: opts.emissiveIntensity ?? 0.22,
  });

  const uniforms: AnimeCelUniforms = {
    uKeyDir: {
      value: (opts.keyLightDir ?? new THREE.Vector3(-0.46, 0.78, 0.42)).clone().normalize(),
    },
    uShadowTint: { value: new THREE.Color(opts.shadowTintHex ?? 0x3b3461) },
    uRimColor: { value: new THREE.Color(opts.rimColorHex ?? 0xfff0cc) },
    uRimStrength: { value: opts.rimStrength ?? 0.65 },
    uSpecStrength: { value: opts.specStrength ?? 0.26 },
    uFlashColor: { value: new THREE.Color(0xff7838) },
    uFlashMix: { value: 0.0 },
    uUnderGlowColor: { value: new THREE.Color(0xff9248) },
    uUnderGlowStrength: { value: 0.0 },
  };
  mat.userData.animeCelUniforms = uniforms;

  mat.onBeforeCompile = (shader) => {
    Object.assign(shader.uniforms, uniforms);

    shader.vertexShader = shader.vertexShader
      .replace(
        '#include <common>',
        `#include <common>
         varying vec3 vAnimeWorldNormal;`
      )
      .replace(
        '#include <defaultnormal_vertex>',
        `#include <defaultnormal_vertex>
         vAnimeWorldNormal = normalize(mat3(modelMatrix) * objectNormal);`
      );

    shader.fragmentShader = shader.fragmentShader
      .replace(
        '#include <common>',
        `#include <common>
         varying vec3 vAnimeWorldNormal;
         uniform vec3 uKeyDir;
         uniform vec3 uShadowTint;
         uniform vec3 uRimColor;
         uniform float uRimStrength;
         uniform float uSpecStrength;
         uniform vec3 uFlashColor;
         uniform float uFlashMix;
         uniform vec3 uUnderGlowColor;
         uniform float uUnderGlowStrength;`
      )
      .replace(
        '#include <dithering_fragment>',
        `
        // Base anime albedo (posterize subtle micro-noise into crisp vivid flat pigments)
        vec3 baseAlb = clamp(diffuseColor.rgb, vec3(0.0), vec3(1.0));
        vec3 posterAlb = floor(baseAlb * 7.0 + 0.45) / 7.0;
        vec3 animeAlb = mix(baseAlb, posterAlb, 0.34);

        vec3 wN = normalize(vAnimeWorldNormal + vec3(0.0, 0.0001, 0.0));
        float keyNdotL = dot(wN, normalize(uKeyDir));

        // Razor-sharp 2-band Demon Slayer cel terminator + subtle crisp shadow bounce
        float celLit = smoothstep(0.05, 0.14, keyNdotL);
        vec3 shadowCol = animeAlb * mix(vec3(0.46, 0.44, 0.68), uShadowTint, 0.58) + vec3(0.045, 0.035, 0.075);
        vec3 litCol = animeAlb * 1.16;
        vec3 celResult = mix(shadowCol, litCol, celLit);

        // Stepped anime highlight band (hair / horns / steel blades)
        vec3 vDir = normalize(vViewPosition + vec3(0.0, 0.0, 0.0001));
        vec3 kHalf = normalize(normalize(uKeyDir) + vec3(0.0, 0.22, 0.72));
        float specStep = smoothstep(0.80, 0.85, max(dot(wN, kHalf), 0.0)) * celLit;
        celResult += vec3(1.0, 0.96, 0.88) * specStep * uSpecStrength;

        // Crisp hard stepped silhouette rim highlight
        float ndv = clamp(abs(dot(normalize(vNormal + vec3(0.0, 0.0, 0.0001)), vDir)), 0.0, 1.0);
        float rimStep = smoothstep(0.60, 0.66, 1.0 - ndv);
        celResult += uRimColor * rimStep * uRimStrength * (0.42 + 0.58 * celLit);

        // Subtle scene light tinting without letting point lights turn cel skin into muddy clay
        celResult += reflectedLight.directDiffuse * 0.12;
        celResult += uUnderGlowColor * uUnderGlowStrength * (1.0 - smoothstep(-0.6, 0.25, wN.y)) * 0.65;

        // Clean sculpted hit-flash pulse preserving anatomy
        celResult = mix(celResult, uFlashColor, clamp(uFlashMix * (0.45 + 0.55 * rimStep), 0.0, 0.65));
        gl_FragColor.rgb = celResult;
        #include <dithering_fragment>
        `
      );
  };

  mat.customProgramCacheKey = () => 'kaliyuga-true-anime-cel-v1';
  return mat;
}

export function setAnimeHitFlash(
  materials: THREE.Material[],
  strength: number,
  flashHex = 0xff6e30
): void {
  const s = Math.max(0, Math.min(1, strength));
  for (const m of materials) {
    const u = m.userData?.animeCelUniforms as AnimeCelUniforms | undefined;
    if (!u) continue;
    u.uFlashColor.value.setHex(flashHex);
    u.uFlashMix.value = s > 0.04 ? 0.55 * s : 0.0;
  }
}

export function setAnimeRim(materials: THREE.Material[], colorHex: number, strength: number): void {
  for (const m of materials) {
    const u = m.userData?.animeCelUniforms as AnimeCelUniforms | undefined;
    if (!u) continue;
    u.uRimColor.value.setHex(colorHex);
    u.uRimStrength.value = strength;
  }
}

export function setAnimeUnderGlow(materials: THREE.Material[], colorHex: number, strength: number): void {
  for (const m of materials) {
    const u = m.userData?.animeCelUniforms as AnimeCelUniforms | undefined;
    if (!u) continue;
    u.uUnderGlowColor.value.setHex(colorHex);
    u.uUnderGlowStrength.value = strength;
  }
}
