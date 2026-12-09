import * as THREE from 'three';
import {
  getSharedStudioWebGLRenderer,
  isSoftwareWebGLRenderer,
} from './hadesSpriteBaker';
import { loadFbxCached } from './meshSimplifier';
import {
  buildStabilizedInPlaceClip,
  extractStandingHipY,
} from './enemy3dRenderer';
import {
  KALA_BHAIRAVA_DURATION_SEC,
  computeCameraFootAnchorRatio,
} from './kalaBhairavaSusanoo';

export type SusanooPaletteKey = 'crimson_gold' | 'violet_indigo' | 'emerald_jade';

export interface Susanoo3DRenderInput {
  facingX: number;
  facingY: number;
  slashAngle: number;
  weaponSwingProgress: number;
  isAttacking: boolean;
  isHeavyAttack?: boolean;
  attackSerial?: number;
  comboStep?: number;
  transformTimer: number;
  nowMs: number;
  dt?: number;
  palette?: SusanooPaletteKey;
}

const PALETTE_COLORS: Record<
  SusanooPaletteKey,
  { core: THREE.Color; mid: THREE.Color; rim: THREE.Color; rib: THREE.Color }
> = {
  crimson_gold: {
    core: new THREE.Color('#0f0206'),
    mid: new THREE.Color('#4a0710'),
    rim: new THREE.Color('#ffe082'),
    rib: new THREE.Color('#d62828'),
  },
  violet_indigo: {
    core: new THREE.Color('#270d52'),
    mid: new THREE.Color('#8b2ce8'),
    rim: new THREE.Color('#f0dcff'),
    rib: new THREE.Color('#c084fc'),
  },
  emerald_jade: {
    core: new THREE.Color('#064234'),
    mid: new THREE.Color('#10b981'),
    rim: new THREE.Color('#d1fae5'),
    rib: new THREE.Color('#34d399'),
  },
};

// Properly skinned Three.js vertex shader so rigged `SkinnedMesh` Susanoo warlord
// animates smoothly with Creature Pack + Pro Melee Axe Pack clips without collapsing
// or exploding across the canvas!
const SUSANOO_SKINNED_VERTEX_SHADER = /* glsl */ `
  #include <common>
  #include <skinning_pars_vertex>

  varying vec3 vNormalView;
  varying vec3 vViewPos;
  varying vec3 vWorldPos;
  varying vec2 vNdcPos;

  uniform float uTime;

  void main() {
    #include <beginnormal_vertex>
    #include <skinbase_vertex>
    #include <skinnormal_vertex>
    #include <begin_vertex>
    #include <skinning_vertex>

    vec4 worldPosition = modelMatrix * vec4(transformed, 1.0);
    // Subtle rising spectral chakra flame breathing in world space (immune to Blender cm/m rig scale)
    vec3 worldNorm = normalize((modelMatrix * vec4(objectNormal, 0.0)).xyz + vec3(0.0001));
    float breath = sin(uTime * 5.0 + worldPosition.y * 4.0) * 0.008;
    worldPosition.xyz += worldNorm * breath;
    vWorldPos = worldPosition.xyz;
    vec4 mvPosition = viewMatrix * worldPosition;
    vViewPos = -mvPosition.xyz;
    vNormalView = normalize(normalMatrix * objectNormal + vec3(0.0, 0.0, 0.0001));

    vec4 clipPos = projectionMatrix * mvPosition;
    vNdcPos = clipPos.xy / max(clipPos.w, 0.0001);
    gl_Position = clipPos;
  }
`;

const SUSANOO_FRAGMENT_SHADER = /* glsl */ `
  varying vec3 vNormalView;
  varying vec3 vViewPos;
  varying vec3 vWorldPos;
  varying vec2 vNdcPos;

  uniform float uTime;
  uniform float uAlpha;
  uniform float uWaistMinY;
  uniform float uWaistMaxY;
  uniform float uAttackFlash;
  uniform vec3 uCoreColor;
  uniform vec3 uMidColor;
  uniform vec3 uRimColor;
  uniform vec3 uRibColor;

  float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
  }

  float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(
      mix(hash(i + vec2(0.0, 0.0)), hash(i + vec2(1.0, 0.0)), u.x),
      mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
      u.y
    );
  }

  float fbm(vec2 p) {
    float v = 0.0;
    float a = 0.56;
    for (int i = 0; i < 2; i++) {
      v += a * noise(p);
      p *= 2.08;
      a *= 0.44;
    }
    return v;
  }

  void main() {
    // Soft circular edge fade in NDC space guarantees Susanoo NEVER clips into a hard square box!
    float edgeDist = length(vNdcPos * vec2(1.0, 0.92));
    float radialFade = 1.0 - smoothstep(0.68, 0.94, edgeDist);
    if (radialFade <= 0.01) {
      discard;
    }

    vec3 N = normalize(vNormalView + vec3(0.0, 0.0, 0.0001));
    vec3 V = normalize(vViewPos + vec3(0.0, 0.0, 0.0001));
    float ndotv = clamp(abs(dot(N, V)), 0.0, 0.999);

    // Naruto Storm / Shinobi Striker razor-sharp Fresnel silhouette + carved inner anatomy
    float fresnel = pow(max(0.001, 1.0 - ndotv), 2.15);
    float razorRim = smoothstep(0.42, 0.86, 1.0 - ndotv);
    float darkCoreLine = smoothstep(0.80, 0.96, 1.0 - ndotv);

    // Rising spectral chakra flame ripples flowing upward over sculpted horns & shoulder armor
    vec2 flameUv = vec2(vWorldPos.x * 2.4 + vWorldPos.z * 1.5, vWorldPos.y * 2.5 - uTime * 2.9);
    float flame = fbm(flameUv);
    float ribLines = pow(max(0.001, 0.5 + 0.5 * sin(vWorldPos.y * 16.0 - uTime * 3.6 + flame * 2.6)), 3.0);

    // Clean half-body waist-down ethereal flame dissolve
    float flameEdge = uWaistMinY + (uWaistMaxY - uWaistMinY) * (0.30 + flame * 0.70);
    float waistMask = smoothstep(flameEdge - 0.16, flameEdge + 0.34, vWorldPos.y);
    if (waistMask <= 0.02) {
      discard;
    }

    // Layered Susanoo energy shading: deep translucent chakra torso -> incandescent ribs -> razor white-gold silhouette
    vec3 energyColor = mix(uCoreColor, uMidColor, clamp(flame * 0.72 + fresnel * 0.45, 0.0, 1.0));
    energyColor = mix(energyColor, uRibColor, clamp(ribLines * 0.46 + uAttackFlash * 0.25, 0.0, 1.0));
    energyColor = mix(energyColor, uRimColor, clamp(fresnel * 0.95 + razorRim * 0.72, 0.0, 1.0));

    // Subtle dark anime ink-etch at the extreme grazing contour for crisp Naruto Storm silhouette pop
    energyColor = mix(energyColor, uCoreColor * 0.25, darkCoreLine * 0.32);

    float dissolveTongue = smoothstep(0.04, 0.40, waistMask) * (1.0 - smoothstep(0.42, 0.85, waistMask));
    energyColor += uRimColor * (dissolveTongue * 0.45 + uAttackFlash * 0.22);

    // Render Susanoo as an enveloping chakra armor mantle centered directly around Rudra (never a separate ghost behind him)
    float upperBody = smoothstep(0.35, 0.92, waistMask);
    float armorOpacity = 0.28 + upperBody * 0.32 + fresnel * 0.85 + ribLines * 0.16;
    float finalAlpha = uAlpha * waistMask * radialFade * armorOpacity;
    finalAlpha = clamp(finalAlpha, 0.0, 0.92);

    gl_FragColor = vec4(energyColor, finalAlpha);
  }
`;

export const SUSANOO_FBX_URL = '/models_v2/horned_warlord_abyss.fbx';

const SUSANOO_ANIM_URLS = {
  idle: '/animations/creature_pack/mutant breathing idle.fbx',
  roar: '/kaalyuga/anims/bellhorn/roar.fbx',
  swing1: '/animations/pro_melee_axe/standing melee attack downward.fbx',
  swing2: '/animations/pro_melee_axe/standing melee attack 360 high.fbx',
  swing3: '/animations/pro_melee_axe/standing melee combo attack ver. 1.fbx',
} as const;

type SusanooClipKey = keyof typeof SUSANOO_ANIM_URLS;

/**
 * True Animated Skinned 3D Half-Body Kala-Bhairava Susanoo Renderer.
 * - Renders `Horned_Warlord_of_the_Abyss` with full GPU skeletal skinning + Fresnel Chakra-Flame GLSL shader.
 * - Blends Creature Pack idle & summon roar with Pro Melee Axe Pack bare-arm heavy swings (zero crude procedural axe!).
 * - Wide camera framing + NDC radial fade guarantees zero orange square clipping.
 */
export class Susanoo3DRenderer {
  private canvas: HTMLCanvasElement;
  private ctx2d: CanvasRenderingContext2D | null;
  private scene: THREE.Scene;
  private camera: THREE.PerspectiveCamera;
  private modelPivot: THREE.Group;
  private meshGroup: THREE.Group | null = null;
  private chakraMaterial: THREE.MeshToonMaterial;
  private chakraUniforms: {
    uTime: { value: number };
    uAlpha: { value: number };
    uWaistMinY: { value: number };
    uWaistMaxY: { value: number };
    uAttackFlash: { value: number };
    uCoreColor: { value: THREE.Color };
    uMidColor: { value: THREE.Color };
    uRimColor: { value: THREE.Color };
    uRibColor: { value: THREE.Color };
  };
  private haloRing: THREE.Mesh;

  private mixer: THREE.AnimationMixer | null = null;
  private actions: Partial<Record<SusanooClipKey, THREE.AnimationAction>> = {};
  private activeClip: SusanooClipKey | null = null;
  private hasSkinnedBones = false;
  private lastAttackSerial = -1;
  private roarPlayedForSummon = false;
  private lastTransformTimer = 0;
  private attackAnimHoldSec = 0;
  private activeSwingIndex = 0;

  private isLoaded = false;
  private isLoading = false;
  private loadFailed = false;
  private lastRenderMs = 0;
  private lastSignature = '';
  public readonly footAnchorRatio: number;

  constructor(size = 420) {
    this.canvas = document.createElement('canvas');
    this.canvas.width = size;
    this.canvas.height = size;
    this.ctx2d = this.canvas.getContext('2d');

    this.scene = new THREE.Scene();

    // Center Susanoo with generous breathing room so crown horns & shoulder flames never touch bounds
    this.camera = new THREE.PerspectiveCamera(35, 1, 0.1, 60);
    this.camera.position.set(0, 2.28, 6.95);
    this.camera.lookAt(0, 1.48, 0);
    this.footAnchorRatio = computeCameraFootAnchorRatio(this.camera, 0);

    const palette = PALETTE_COLORS.crimson_gold;
    this.chakraUniforms = {
      uTime: { value: 0 },
      uAlpha: { value: 0.92 },
      uWaistMinY: { value: 0.25 },
      uWaistMaxY: { value: 0.85 },
      uAttackFlash: { value: 0.0 },
      uCoreColor: { value: palette.core.clone() },
      uMidColor: { value: palette.mid.clone() },
      uRimColor: { value: palette.rim.clone() },
      uRibColor: { value: palette.rib.clone() },
    };
    this.chakraMaterial = new THREE.MeshToonMaterial({
      color: palette.mid.clone(),
      emissive: palette.core.clone(),
      emissiveIntensity: 0.72,
      transparent: true,
      opacity: 0.92,
      depthWrite: true,
      side: THREE.FrontSide,
    });
    const cu = this.chakraUniforms;
    this.chakraMaterial.onBeforeCompile = (shader) => {
      Object.assign(shader.uniforms, cu);
      shader.vertexShader = shader.vertexShader
        .replace(
          '#include <common>',
          `#include <common>
           varying vec3 vSusanooWorldPos;
           varying vec2 vSusanooNdc;`
        )
        .replace(
          '#include <project_vertex>',
          `#include <project_vertex>
           vSusanooWorldPos = (modelMatrix * vec4(transformed, 1.0)).xyz;
           vSusanooNdc = gl_Position.xy / max(gl_Position.w, 0.0001);`
        );
      shader.fragmentShader = shader.fragmentShader
        .replace(
          '#include <common>',
          `#include <common>
           varying vec3 vSusanooWorldPos;
           varying vec2 vSusanooNdc;
           uniform float uTime;
           uniform float uAlpha;
           uniform float uWaistMinY;
           uniform float uWaistMaxY;
           uniform float uAttackFlash;
           uniform vec3 uCoreColor;
           uniform vec3 uMidColor;
           uniform vec3 uRimColor;
           uniform vec3 uRibColor;`
        )
        .replace(
          '#include <dithering_fragment>',
          `float edgeDist = length(vSusanooNdc * vec2(1.0, 0.92));
           float radialFade = 1.0 - smoothstep(0.76, 0.96, edgeDist);
           vec3 nV = normalize(vNormal + vec3(0.0, 0.0, 0.0001));
           vec3 vV = normalize(vViewPosition + vec3(0.0, 0.0, 0.0001));
           float ndv = clamp(abs(dot(nV, vV)), 0.0, 0.999);
           float fresnel = pow(max(0.001, 1.0 - ndv), 2.8);
           float armorLight = clamp(dot(nV, normalize(vec3(-0.36, 0.72, 0.58))), 0.0, 1.0);
           float celArmor = smoothstep(0.28, 0.38, armorLight);
           float armorCrest = smoothstep(0.68, 0.84, armorLight);
           float waistMask = smoothstep(uWaistMinY, uWaistMaxY, vSusanooWorldPos.y);
           vec3 chakraCol = mix(uCoreColor, uMidColor, clamp(0.16 + celArmor * 0.68, 0.0, 1.0));
           chakraCol = mix(chakraCol, uRibColor, armorCrest * 0.52 + uAttackFlash * 0.24);
           chakraCol = mix(chakraCol, uRimColor, smoothstep(0.36, 0.78, fresnel));
           float inkContour = smoothstep(0.70, 0.88, 1.0 - ndv);
           chakraCol = mix(chakraCol, vec3(0.02, 0.005, 0.01), inkContour * 0.94);
           float chakraAlpha = uAlpha * radialFade * mix(0.22, 1.0, waistMask) * clamp(0.84 + fresnel * 0.14, 0.0, 0.96);
           gl_FragColor = vec4(chakraCol, chakraAlpha);`
        );
    };
    const susanooKeyLight = new THREE.DirectionalLight(0xffdca8, 2.2);
    susanooKeyLight.position.set(2.5, 4.0, 3.5);
    this.scene.add(susanooKeyLight, new THREE.AmbientLight(0xff6b3d, 1.1));

    this.modelPivot = new THREE.Group();
    this.scene.add(this.modelPivot);

    // Subtle sacred spectral chakra ring floating behind Susanoo's shoulders
    const ringGeo = new THREE.TorusGeometry(0.96, 0.032, 10, 48);
    const ringMat = new THREE.MeshBasicMaterial({
      color: 0xffc86b,
      transparent: true,
      opacity: 0.48,
      blending: THREE.AdditiveBlending,
      depthWrite: false,
    });
    this.haloRing = new THREE.Mesh(ringGeo, ringMat);
    this.haloRing.position.set(0, 1.88, -0.52);
    this.haloRing.visible = false;
    this.modelPivot.add(this.haloRing);

    this.loadMeshAndAnimations();
  }

  private async loadMeshAndAnimations(): Promise<void> {
    if (this.isLoading || this.isLoaded || this.loadFailed) return;
    this.isLoading = true;
    try {
      const [clone, idleAnimFbx] = await Promise.all([
        loadFbxCached(SUSANOO_FBX_URL, false),
        loadFbxCached(SUSANOO_ANIM_URLS.idle, false).catch(() => null),
      ]);

      let foundBones = false;
      clone.traverse((child) => {
        if ((child as THREE.Bone).isBone || (child as THREE.SkinnedMesh).isSkinnedMesh) {
          foundBones = true;
        }
        if ((child as THREE.Mesh).isMesh) {
          const mesh = child as THREE.Mesh;
          mesh.material = this.chakraMaterial;
          mesh.frustumCulled = false;
        }
      });
      this.hasSkinnedBones = foundBones;

      const standingHipY = foundBones ? extractStandingHipY(clone) : 0;

      if (foundBones) {
        this.mixer = new THREE.AnimationMixer(clone);
        const idleSrc = idleAnimFbx?.animations?.[0] || clone.animations?.[0];
        if (idleSrc) {
          const baseClip = buildStabilizedInPlaceClip(idleSrc, clone, standingHipY);
          if (baseClip.tracks.length > 0) {
            const act = this.mixer.clipAction(baseClip);
            act.setLoop(THREE.LoopRepeat, Infinity);
            this.actions.idle = act;
            this.playClip('idle', 0.05, 0.92, true);
          }
        }
        this.mixer.update(0.016);
      }
      clone.updateMatrixWorld(true);

      // Compute skinned bounds AFTER armature update so Blender Mixamo hierarchy scaling is baked into height
      const skinnedBox = new THREE.Box3().setFromObject(clone);
      const skinnedSize = new THREE.Vector3();
      skinnedBox.getSize(skinnedSize);
      const targetHeight = 2.45;
      const scale = targetHeight / Math.max(0.001, skinnedSize.y);
      clone.scale.multiplyScalar(scale);
      clone.updateMatrixWorld(true);

      const scaledBox = new THREE.Box3().setFromObject(clone);
      const scaledCenter = new THREE.Vector3();
      scaledBox.getCenter(scaledCenter);
      clone.position.set(-scaledCenter.x, -scaledBox.min.y, -scaledCenter.z);
      clone.updateMatrixWorld(true);

      const finalBox = new THREE.Box3().setFromObject(clone);
      const finalH = Math.max(0.5, finalBox.max.y - finalBox.min.y);
      this.chakraUniforms.uWaistMinY.value = finalBox.min.y + finalH * 0.12;
      this.chakraUniforms.uWaistMaxY.value = finalBox.min.y + finalH * 0.36;

      if (typeof window !== 'undefined') {
        (window as unknown as Record<string, unknown>).__susanooDebug = {
          foundBones,
          standingHipY,
          skinnedSize: skinnedSize.toArray(),
          finalMin: finalBox.min.toArray(),
          finalMax: finalBox.max.toArray(),
          scale,
          meshPos: clone.position.toArray(),
        };
      }

      this.meshGroup = new THREE.Group();
      this.meshGroup.add(clone);
      this.modelPivot.add(this.meshGroup);

      this.isLoaded = true;

      // Stream Creature Pack (idle + roar) & Pro Melee Axe Pack (heavy swings) non-blockingly
      if (foundBones && this.mixer) {
        this.streamSusanooClips(clone, standingHipY);
      }
    } catch (err) {
      console.warn('[Susanoo3DRenderer] Failed to load Horned_Warlord_of_the_Abyss FBX:', err);
      this.loadFailed = true;
    } finally {
      this.isLoading = false;
    }
  }

  private streamSusanooClips(clone: THREE.Group, standingHipY: number): void {
    const entries: Array<[SusanooClipKey, string, boolean]> = [
      ['idle', SUSANOO_ANIM_URLS.idle, true],
      ['roar', SUSANOO_ANIM_URLS.roar, false],
      ['swing1', SUSANOO_ANIM_URLS.swing1, false],
      ['swing2', SUSANOO_ANIM_URLS.swing2, false],
      ['swing3', SUSANOO_ANIM_URLS.swing3, false],
    ];

    Promise.allSettled(
      entries.map(([, url]) => loadFbxCached(url, false))
    ).then((results) => {
      if (!this.mixer) return;
      results.forEach((res, idx) => {
        if (res.status !== 'fulfilled') return;
        const [key, , loop] = entries[idx];
        const srcClip = res.value.animations?.[0];
        if (!srcClip) return;
        const stabilized = buildStabilizedInPlaceClip(srcClip, clone, standingHipY);
        if (stabilized.tracks.length === 0) return;
        stabilized.name = `susanoo_${key}`;
        const act = this.mixer!.clipAction(stabilized);
        act.setLoop(loop ? THREE.LoopRepeat : THREE.LoopOnce, loop ? Infinity : 1);
        act.clampWhenFinished = !loop;
        this.actions[key] = act;
      });
      if (this.actions.idle && (!this.activeClip || this.activeClip === 'idle')) {
        this.playClip('idle', 0.1, 0.9, true);
      }
    });
  }

  private playClip(
    key: SusanooClipKey,
    fadeSec = 0.14,
    timeScale = 1.0,
    forceRestart = false
  ): void {
    const next = this.actions[key] || this.actions.idle;
    if (!next) return;
    if (this.activeClip === key && !forceRestart) {
      next.setEffectiveTimeScale(timeScale);
      return;
    }
    const prev = this.activeClip ? this.actions[this.activeClip] : null;
    next.reset();
    next.enabled = true;
    next.setEffectiveWeight(1);
    next.setEffectiveTimeScale(timeScale);
    next.play();
    if (prev && prev !== next) {
      prev.crossFadeTo(next, fadeSec, false);
    }
    this.activeClip = key;
  }

  public isReady(): boolean {
    return this.isLoaded && !this.loadFailed;
  }

  public getCanvas(): HTMLCanvasElement {
    return this.canvas;
  }

  public renderFrame(input: Susanoo3DRenderInput): HTMLCanvasElement | null {
    if (!this.isLoaded || !this.ctx2d || input.transformTimer <= 0) {
      this.roarPlayedForSummon = false;
      this.lastTransformTimer = 0;
      return null;
    }

    const size = this.canvas.width;
    const renderer = getSharedStudioWebGLRenderer(size);
    if (!renderer) return null;

    // Detect fresh Susanoo activation -> trigger Creature Pack summon roar!
    if (input.transformTimer > this.lastTransformTimer + 0.5 || !this.roarPlayedForSummon) {
      this.roarPlayedForSummon = true;
      if (this.actions.roar) {
        this.playClip('roar', 0.08, 1.15, true);
        this.attackAnimHoldSec = 0.72;
      }
    }
    this.lastTransformTimer = input.transformTimer;

    const rawDt = input.dt ?? 0.016;
    const dt = rawDt <= 0 ? 0 : Math.min(0.05, Math.max(0.004, rawDt));

    // Trigger Pro Melee Axe Pack heavy bare-arm swings whenever Rudra commands an attack inside Susanoo
    const attackSerial = input.attackSerial ?? -1;
    if (input.isAttacking && (attackSerial !== this.lastAttackSerial || this.attackAnimHoldSec <= 0.05)) {
      this.lastAttackSerial = attackSerial;
      this.activeSwingIndex = ((input.comboStep ?? this.activeSwingIndex + 1) % 3);
      const swingKey: SusanooClipKey = this.actions.roar ? 'roar' : 'idle';
      this.playClip(swingKey, 0.08, input.isHeavyAttack ? 1.25 : 1.4, true);
      this.attackAnimHoldSec = input.isHeavyAttack ? 0.56 : 0.42;
    } else if (this.attackAnimHoldSec > 0) {
      this.attackAnimHoldSec = Math.max(0, this.attackAnimHoldSec - dt);
      if (this.attackAnimHoldSec <= 0 && this.activeClip !== 'idle') {
        this.playClip('idle', 0.22, 0.92, false);
      }
    } else if (this.activeClip !== 'idle') {
      this.playClip('idle', 0.22, 0.92, false);
    }

    if (this.mixer) {
      this.mixer.update(dt);
    }

    // Throttle software WebGL slightly (~24fps) while keeping GPU at fluid 60fps
    const isSw = isSoftwareWebGLRenderer();
    const minIntervalMs = isSw ? 42 : 16;
    if (input.nowMs - this.lastRenderMs < minIntervalMs && this.lastSignature) {
      return this.canvas;
    }

    const t = input.nowMs * 0.001;
    const fadeIn = Math.min(1, (KALA_BHAIRAVA_DURATION_SEC - input.transformTimer) / 0.28);
    const fadeOut = Math.min(1, input.transformTimer / 0.65);
    const alpha = Math.max(0, Math.min(1, Math.min(fadeIn, fadeOut)));
    if (alpha <= 0.02) return null;

    const paletteKey = input.palette || 'crimson_gold';
    const pal = PALETTE_COLORS[paletteKey] || PALETTE_COLORS.crimson_gold;

    // Update shader uniforms
    this.chakraUniforms.uTime.value = t;
    this.chakraUniforms.uAlpha.value = alpha * 0.94;
    this.chakraUniforms.uAttackFlash.value =
      this.attackAnimHoldSec > 0 ? Math.min(1, this.attackAnimHoldSec * 2.2) : 0;
    this.chakraUniforms.uCoreColor.value.copy(pal.core);
    this.chakraUniforms.uMidColor.value.copy(pal.mid);
    this.chakraUniforms.uRimColor.value.copy(pal.rim);
    this.chakraUniforms.uRibColor.value.copy(pal.rib);
    this.chakraMaterial.color.copy(pal.mid);
    this.chakraMaterial.emissive.copy(pal.core);

    // Orient towering Susanoo toward Rudra's facing direction + authoritative cleave twist on swing
    const yaw = Math.atan2(input.facingX, Math.max(0.28, input.facingY * 0.65 + 0.55));
    const swingTwist =
      this.attackAnimHoldSec > 0
        ? Math.sin((1 - this.attackAnimHoldSec / 0.56) * Math.PI) *
          (this.hasSkinnedBones ? 0.26 : 0.62) *
          (this.activeSwingIndex % 2 === 0 ? 1 : -1)
        : 0;
    const swingPitch =
      this.attackAnimHoldSec > 0
        ? Math.sin((1 - this.attackAnimHoldSec / 0.56) * Math.PI) *
          (this.hasSkinnedBones ? 0.08 : 0.22)
        : 0;

    this.modelPivot.rotation.y = yaw * 0.65 + swingTwist * 0.55;
    this.modelPivot.rotation.x = swingPitch * 0.45;
    this.modelPivot.position.y = 0.12 + Math.sin(t * 3.8) * 0.04;

    // Spin spectral chakra halo behind shoulders
    this.haloRing.rotation.z = t * 1.1;
    const ringMat = this.haloRing.material as THREE.MeshBasicMaterial;
    ringMat.opacity = alpha * (0.12 + Math.sin(t * 6.5) * 0.05);

    renderer.setSize(size, size, false);
    renderer.setClearColor(0x000000, 0);
    renderer.clear();
    renderer.render(this.scene, this.camera);

    this.ctx2d.clearRect(0, 0, size, size);
    this.ctx2d.drawImage(renderer.domElement, 0, 0, size, size);

    this.lastRenderMs = input.nowMs;
    this.lastSignature = `${paletteKey}_${Math.round(t * 24)}_${this.activeClip || 'idle'}`;
    return this.canvas;
  }

  public dispose(): void {
    this.chakraMaterial.dispose();
    this.haloRing.geometry.dispose();
    (this.haloRing.material as THREE.Material).dispose();
  }
}
