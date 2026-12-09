import * as THREE from 'three';
import {
  bindTexturedGeometryToSkeleton,
  buildStabilizedInPlaceClip,
  extractStandingHipY,
} from '../enemy3dRenderer';
import {
  attachSumiInkOutlines,
  liftTextureToAnimeVibrancy,
} from '../demonSlayerShader';
import {
  createTrueAnimeCelMaterial,
  setAnimeHitFlash,
  smoothTextureToAnimeCelFlats,
} from './animeCelMaterial';
import { loadFbxCached, simplifyBufferGeometry } from '../meshSimplifier';

const TRANSPARENT_1PX =
  'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAAC0lEQVQI12NgAAIAAAUAAeImBZsAAAAASUVORK5CYII=';

let fbmModifierInstalled = false;
function ensureCleanFbmUrlModifier(): void {
  if (fbmModifierInstalled) return;
  fbmModifierInstalled = true;
  THREE.DefaultLoadingManager.setURLModifier((url: string) =>
    url.includes('.fbm/') || url.includes('/Users/') ? TRANSPARENT_1PX : url
  );
}

export type RudraClipKey3D =
  | 'idle'
  | 'run'
  | 'dodge'
  | 'attack1'
  | 'attack2'
  | 'attack3'
  | 'heavy'
  | 'cast'
  | 'block'
  | 'hurt';

export type EnemyClipKey3D =
  | 'idle'
  | 'run'
  | 'windup'
  | 'attack'
  | 'stagger'
  | 'roar'
  | 'death';

const RUDRA_CLIP_WINDOWS_3D: Partial<Record<RudraClipKey3D, [number, number]>> = {
  attack1: [45, 72],
  attack2: [66, 94],
  attack3: [20, 44],
  heavy: [16, 39],
  cast: [19, 44],
  hurt: [2, 16],
  dodge: [1, 34],
};

function trimSubclip(
  clip: THREE.AnimationClip,
  key: string,
  frameWindow?: [number, number]
): THREE.AnimationClip {
  if (!frameWindow || clip.duration <= 1.25) return clip;
  const totalFrames = Math.max(2, Math.floor(clip.duration * 30));
  if (frameWindow[1] >= totalFrames) return clip;
  const s = Math.max(0, Math.min(totalFrames - 6, frameWindow[0]));
  const e = Math.max(s + 6, Math.min(totalFrames, frameWindow[1]));
  const sub = THREE.AnimationUtils.subclip(clip, key, s, e, 30);
  sub.optimize();
  return sub;
}

function loadTextureSafe(url: string): Promise<THREE.Texture | null> {
  return new Promise((resolve) => {
    const loader = new THREE.TextureLoader();
    loader.load(
      encodeURI(url),
      (tex) => {
        tex.colorSpace = THREE.SRGBColorSpace;
        tex.needsUpdate = true;
        resolve(tex);
      },
      undefined,
      () => resolve(null)
    );
  });
}

function enableShadows(root: THREE.Object3D): void {
  root.traverse((obj) => {
    const mesh = obj as THREE.Mesh;
    if (mesh.isMesh) {
      mesh.castShadow = true;
      mesh.receiveShadow = true;
      mesh.frustumCulled = false;
    }
  });
}

export interface SusanooRig3D {
  root: THREE.Group;
  mixer: THREE.AnimationMixer | null;
  actions: Partial<Record<RudraClipKey3D, THREE.AnimationAction>>;
  auraRing: THREE.Mesh;
  uniforms: {
    uTime: { value: number };
    uOpacity: { value: number };
    uAttackFlash: { value: number };
    uWaistMinY: { value: number };
    uWaistMaxY: { value: number };
  };
  update: (
    dt: number,
    elapsed: number,
    active: boolean,
    clipState: RudraClipKey3D,
    normalizedProgress: number | undefined,
    attackProgress: number
  ) => void;
}

/**
 * Loads the user's actual Kala-Bhairava Susanoo avatar (`Horned_Warlord_of_the_Abyss`)
 * from `/animations/creature_pack/Meshy_AI_Horned_Warlord_of_the_Abyss_20261120_generate.fbx`,
 * shaded with a luminous Crimson-Gold Fresnel Chakra Armor shader and animated with
 * Creature Pack + Pro Melee Axe clips so it towers around Rudra as a true deity avatar.
 */
export async function createProvidedSusanoo3D(): Promise<SusanooRig3D> {
  ensureCleanFbmUrlModifier();
  const root = new THREE.Group();
  root.visible = false;

  const uniforms = {
    uTime: { value: 0 },
    uOpacity: { value: 0 },
    uAttackFlash: { value: 0 },
    uWaistMinY: { value: 0.45 },
    uWaistMaxY: { value: 1.35 },
  };

  const susanooMat = new THREE.MeshToonMaterial({
    color: 0xff3b1f,
    emissive: 0xff6e2b,
    emissiveIntensity: 0.72,
    transparent: true,
    opacity: 0.92,
    depthWrite: true,
    side: THREE.FrontSide,
  });

  susanooMat.onBeforeCompile = (shader) => {
    Object.assign(shader.uniforms, uniforms);
    shader.vertexShader = shader.vertexShader
      .replace(
        '#include <common>',
        `#include <common>
         varying vec3 vSusanooLocalPos;`
      )
      .replace(
        '#include <project_vertex>',
        `#include <project_vertex>
         vSusanooLocalPos = (modelMatrix * vec4(transformed, 1.0)).xyz;`
      );
    shader.fragmentShader = shader.fragmentShader
      .replace(
        '#include <common>',
        `#include <common>
         varying vec3 vSusanooLocalPos;
         uniform float uTime;
         uniform float uOpacity;
         uniform float uAttackFlash;
         uniform float uWaistMinY;
         uniform float uWaistMaxY;`
      )
      .replace(
        '#include <dithering_fragment>',
        `
        vec3 nV = normalize(vNormal + vec3(0.0, 0.0, 0.0001));
        vec3 vV = normalize(vViewPosition + vec3(0.0, 0.0, 0.0001));
        float ndv = clamp(abs(dot(nV, vV)), 0.0, 0.999);
        float fresnel = pow(max(0.001, 1.0 - ndv), 2.4);
        float armorLight = clamp(dot(nV, normalize(vec3(-0.42, 0.78, 0.46))), 0.0, 1.0);
        float celArmor = smoothstep(0.16, 0.24, armorLight);
        float armorCrest = smoothstep(0.66, 0.80, armorLight);
        float ribWave = 0.5 + 0.5 * sin(vSusanooLocalPos.y * 12.0 - uTime * 6.0);
        float waistMask = smoothstep(uWaistMinY, uWaistMaxY, vSusanooLocalPos.y);

        vec3 coreCol = vec3(1.0, 0.96, 0.72);
        vec3 midCol = vec3(1.0, 0.30, 0.16);
        vec3 deepCol = vec3(0.42, 0.06, 0.14);
        vec3 rimCol = vec3(1.0, 0.85, 0.40);

        vec3 chakraCol = mix(deepCol, midCol, celArmor);
        chakraCol = mix(chakraCol, coreCol, armorCrest * 0.56 + ribWave * 0.22 + uAttackFlash * 0.35);
        chakraCol = mix(chakraCol, rimCol, smoothstep(0.28, 0.68, fresnel));

        // Crisp black Sumi-e contour outline
        float inkContour = smoothstep(0.72, 0.86, 1.0 - ndv);
        chakraCol = mix(chakraCol, vec3(0.04, 0.01, 0.03), inkContour * 0.92);

        float alpha = uOpacity * mix(0.45, 0.96, waistMask) * clamp(0.84 + fresnel * 0.16, 0.0, 0.96);
        if (alpha <= 0.02) discard;
        gl_FragColor = vec4(chakraCol, alpha);
        `
      );
  };

  const ringMat = new THREE.MeshBasicMaterial({
    color: 0xffd26e,
    transparent: true,
    opacity: 0.45,
    blending: THREE.AdditiveBlending,
    depthWrite: false,
    side: THREE.DoubleSide,
  });
  const auraRing = new THREE.Mesh(new THREE.TorusGeometry(1.15, 0.026, 8, 48), ringMat);
  auraRing.position.set(0, 2.38, -0.58);
  root.add(auraRing);

  const [avatarRes, idleFbx, runFbx, roarFbx, swing1Fbx, swing2Fbx, swing3Fbx] =
    await Promise.all([
      loadFbxCached('/animations/creature_pack/Meshy_AI_Horned_Warlord_of_the_Abyss_20261120_generate.fbx').catch(() => null),
      loadFbxCached('/animations/creature_pack/mutant breathing idle.fbx').catch(() => null),
      loadFbxCached('/animations/creature_pack/mutant run.fbx').catch(() => null),
      loadFbxCached('/kaalyuga/anims/bellhorn/roar.fbx').catch(() => null),
      loadFbxCached('/animations/pro_melee_axe/standing melee attack downward.fbx').catch(() => null),
      loadFbxCached('/animations/pro_melee_axe/standing melee attack 360 high.fbx').catch(() => null),
      loadFbxCached('/animations/pro_melee_axe/standing melee combo attack ver. 1.fbx').catch(() => null),
    ]);

  let mixer: THREE.AnimationMixer | null = null;
  const actions: Partial<Record<RudraClipKey3D, THREE.AnimationAction>> = {};
  let currentClip: RudraClipKey3D = 'idle';

  if (avatarRes) {
    avatarRes.traverse((child) => {
      const m = child as THREE.Mesh;
      if (m.isMesh) {
        m.material = susanooMat;
        m.castShadow = false;
        m.receiveShadow = false;
        m.frustumCulled = false;
      }
    });

    const standingHipY = extractStandingHipY(avatarRes);
    mixer = new THREE.AnimationMixer(avatarRes);
    const clipDefs: Array<[RudraClipKey3D, THREE.Group | null, boolean]> = [
      ['idle', idleFbx || avatarRes, true],
      ['run', runFbx || idleFbx || avatarRes, true],
      ['dodge', runFbx || idleFbx || avatarRes, false],
      ['attack1', swing1Fbx || swing3Fbx || roarFbx, false],
      ['attack2', swing2Fbx || swing1Fbx || roarFbx, false],
      ['attack3', swing3Fbx || swing2Fbx || roarFbx, false],
      ['heavy', swing1Fbx || roarFbx, false],
      ['cast', roarFbx || swing1Fbx, false],
      ['block', idleFbx || avatarRes, false],
      ['hurt', idleFbx || avatarRes, false],
    ];
    for (const [key, grp, loop] of clipDefs) {
      const raw = grp?.animations?.[0];
      if (!raw || !mixer) continue;
      const clean = buildStabilizedInPlaceClip(raw, avatarRes, standingHipY);
      if (clean.tracks.length === 0) continue;
      clean.name = `susanoo3d_${key}`;
      const act = mixer.clipAction(clean);
      act.setLoop(loop ? THREE.LoopRepeat : THREE.LoopOnce, loop ? Infinity : 1);
      act.clampWhenFinished = !loop;
      actions[key] = act;
    }
    actions.idle?.play();
    mixer.update(0.016);
    avatarRes.updateMatrixWorld(true);

    const rawBox = new THREE.Box3().setFromObject(avatarRes);
    const rawH = Math.max(0.01, rawBox.max.y - rawBox.min.y);
    const targetH = 3.25;
    const scale = targetH / rawH;
    avatarRes.scale.multiplyScalar(scale);
    avatarRes.updateMatrixWorld(true);

    const scaledBox = new THREE.Box3().setFromObject(avatarRes);
    const scaledCenter = new THREE.Vector3();
    scaledBox.getCenter(scaledCenter);
    avatarRes.position.set(-scaledCenter.x * 0.2, -scaledBox.min.y + 0.08, -0.38);
    avatarRes.updateMatrixWorld(true);

    root.add(avatarRes);
  }

  return {
    root,
    mixer,
    actions,
    auraRing,
    uniforms,
    update: (dt, elapsed, active, clipState, normalizedProgress, attackProgress) => {
      uniforms.uTime.value = elapsed;
      const targetOp = active ? 1.0 : 0.0;
      uniforms.uOpacity.value += (targetOp - uniforms.uOpacity.value) * Math.min(1, dt * 10.0);
      ringMat.opacity = uniforms.uOpacity.value * 0.44;
      root.visible = uniforms.uOpacity.value > 0.02;
      if (!root.visible) return;

      auraRing.rotation.z = elapsed * 1.15;
      uniforms.uAttackFlash.value =
        attackProgress > 0 && attackProgress < 0.99 ? Math.sin(attackProgress * Math.PI) : 0;

      if (!mixer) return;
      const target = actions[clipState] || actions.idle;
      if (!target) return;
      const manual = typeof normalizedProgress === 'number' && Number.isFinite(normalizedProgress);
      if (clipState !== currentClip) {
        const prev = actions[currentClip];
        target.reset();
        target.enabled = true;
        target.setEffectiveWeight(1);
        target.play();
        if (manual) {
          if (prev && prev !== target) prev.stop();
        } else if (prev && prev !== target) {
          prev.crossFadeTo(target, 0.08, false);
        }
        currentClip = clipState;
      }
      if (manual) {
        for (const [k, act] of Object.entries(actions)) {
          if (k !== clipState && act) act.setEffectiveWeight(0);
        }
        target.setEffectiveWeight(1);
        const dur = Math.max(0.05, target.getClip().duration);
        const isSwing =
          clipState === 'attack1' ||
          clipState === 'attack2' ||
          clipState === 'attack3' ||
          clipState === 'heavy' ||
          clipState === 'cast';
        const phase = isSwing
          ? 0.1 + Math.max(0, Math.min(0.995, normalizedProgress!)) * 0.8
          : Math.max(0, Math.min(0.995, normalizedProgress!));
        target.time = phase * dur;
        mixer.update(0);
      } else {
        mixer.update(dt);
      }
    },
  };
}

export interface RudraRig3D {
  root: THREE.Group;
  model: THREE.Group;
  mixer: THREE.AnimationMixer;
  actions: Partial<Record<RudraClipKey3D, THREE.AnimationAction>>;
  materials: THREE.Material[];
  bladeRootAnchor: THREE.Object3D;
  bladeTipAnchor: THREE.Object3D;
  bladeGlowMat: THREE.MeshBasicMaterial | null;
  susanoo: SusanooRig3D;
  playState: (state: RudraClipKey3D, normalizedProgress?: number, dt?: number) => void;
  setHitFlash: (strength: number) => void;
  setElementTint: (colorHex: number) => void;
  getWorldBladeSegment: (outRoot: THREE.Vector3, outTip: THREE.Vector3) => void;
}

export async function loadRudra3D(): Promise<RudraRig3D> {
  ensureCleanFbmUrlModifier();
  const [
    riggedGroup,
    weaponGroup,
    diffuseMap,
    weaponDiffuseMap,
    idleFbx,
    runFbx,
    dodgeFbx,
    atk1Fbx,
    atk2Fbx,
    atk3Fbx,
    heavyFbx,
    castFbx,
    blockFbx,
    hurtFbx,
    susanoo,
  ] = await Promise.all([
    loadFbxCached('/kaalyuga/rudra/rigged.fbx'),
    loadFbxCached('/kaalyuga/parashu/weapon.fbx'),
    loadTextureSafe('/models/Meshy_AI_Ashen_Warborn_20261025_texture_fbx/Meshy_AI_Ashen_Warborn_20261025_texture.png'),
    loadTextureSafe('/models/Meshy_AI_Bloodforged_Trident_A_1025041928_texture_fbx/Meshy_AI_Bloodforged_Trident_A_1025041928_texture.png'),
    loadFbxCached('/kaalyuga/anims/rudra/idle.fbx'),
    loadFbxCached('/kaalyuga/anims/rudra/run.fbx'),
    loadFbxCached('/kaalyuga/anims/rudra/dodge.fbx'),
    loadFbxCached('/kaalyuga/anims/rudra/attack1.fbx'),
    loadFbxCached('/kaalyuga/anims/rudra/attack2.fbx'),
    loadFbxCached('/kaalyuga/anims/rudra/attack3.fbx'),
    loadFbxCached('/kaalyuga/anims/rudra/heavy.fbx'),
    loadFbxCached('/kaalyuga/anims/rudra/cast.fbx'),
    loadFbxCached('/kaalyuga/anims/rudra/block.fbx'),
    loadFbxCached('/kaalyuga/anims/rudra/hurt.fbx'),
    createProvidedSusanoo3D(),
  ]);

  let hasUv = false;
  riggedGroup.traverse((c) => {
    const m = c as THREE.Mesh;
    if (m.isMesh && m.geometry?.attributes?.uv) hasUv = true;
  });
  const texturedGroup = hasUv
    ? null
    : await loadFbxCached('/models/Meshy_AI_Ashen_Warborn_20261025_texture_fbx/Meshy_AI_Ashen_Warborn_20261025_texture.fbx').catch(() => null);

  const liftedDiffuse = smoothTextureToAnimeCelFlats(
    liftTextureToAnimeVibrancy(diffuseMap, 1.32, 1.2),
    1.16
  );
  if (liftedDiffuse) liftedDiffuse.userData.animeLifted = true;

  const charMat = createTrueAnimeCelMaterial({
    map: liftedDiffuse,
    tintHex: liftedDiffuse ? 0xffffff : 0xd94838,
    shadowTintHex: 0x4b427a,
    rimColorHex: 0xbce0ff,
    rimStrength: 0.72,
    specStrength: 0.28,
    emissiveHex: 0x161224,
    emissiveIntensity: 0.24,
  });

  bindTexturedGeometryToSkeleton(riggedGroup, texturedGroup, charMat);
  enableShadows(riggedGroup);
  attachSumiInkOutlines(riggedGroup, 0.0046, 0x090512);

  const standingHipY = extractStandingHipY(riggedGroup);
  const rawBox = new THREE.Box3().setFromObject(riggedGroup);
  const rawH = Math.max(0.01, rawBox.max.y - rawBox.min.y);
  const scale = 1.68 / rawH;
  riggedGroup.scale.setScalar(scale);

  // Attach Parashu to Mixamo RightHand
  riggedGroup.updateMatrixWorld(true);
  const rightHand =
    riggedGroup.getObjectByName('mixamorigRightHand') ||
    riggedGroup.getObjectByName('RightHand');
  const bladeRootAnchor = new THREE.Object3D();
  const bladeTipAnchor = new THREE.Object3D();
  let bladeGlowMat: THREE.MeshBasicMaterial | null = null;
  const materials: THREE.Material[] = [charMat];

  if (rightHand && weaponGroup) {
    const liftedWep = liftTextureToAnimeVibrancy(weaponDiffuseMap, 1.28, 1.24);
    if (liftedWep) liftedWep.userData.animeLifted = true;
    const wepMat = createTrueAnimeCelMaterial({
      map: liftedWep,
      tintHex: 0xffe0b8,
      shadowTintHex: 0x45283a,
      rimColorHex: 0xffd078,
      rimStrength: 0.85,
      specStrength: 0.42,
      emissiveHex: 0x22100a,
      emissiveIntensity: 0.28,
    });
    materials.push(wepMat);
    weaponGroup.traverse((c) => {
      if ((c as THREE.Mesh).isMesh) {
        const wm = c as THREE.Mesh;
        const tris = wm.geometry.index
          ? wm.geometry.index.count / 3
          : (wm.geometry.attributes.position?.count ?? 0) / 3;
        if (tris > 16000) wm.geometry = simplifyBufferGeometry(wm.geometry, 56, 32000);
        wm.material = wepMat;
        wm.castShadow = true;
        wm.frustumCulled = false;
      }
    });

    const handScaleVec = new THREE.Vector3();
    rightHand.getWorldScale(handScaleVec);
    const handScale = Math.max(1e-5, handScaleVec.x);
    const wBox = new THREE.Box3().setFromObject(weaponGroup);
    const wSize = new THREE.Vector3();
    wBox.getSize(wSize);
    const maxDim = Math.max(0.001, wSize.x, wSize.y, wSize.z);
    const localScale = 1.14 / (maxDim * handScale);

    const socket = new THREE.Group();
    weaponGroup.scale.setScalar(localScale);
    weaponGroup.rotation.set(-Math.PI * 0.5, 0, -Math.PI * 0.5);
    weaponGroup.position.set(0.26 * maxDim * localScale, 0, 0);
    socket.add(weaponGroup);

    const wepLen = maxDim * localScale;
    bladeRootAnchor.position.set(0.18 * wepLen, 0, 0);
    bladeTipAnchor.position.set(0.84 * wepLen, 0, 0);
    socket.add(bladeRootAnchor, bladeTipAnchor);

    bladeGlowMat = new THREE.MeshBasicMaterial({
      color: 0xff7b28,
      transparent: true,
      opacity: 0.72,
      blending: THREE.AdditiveBlending,
      depthWrite: false,
    });
    const edgeGlow = new THREE.Mesh(
      new THREE.TorusGeometry(0.15 * wepLen, 0.015 * wepLen, 6, 14, Math.PI * 0.9),
      bladeGlowMat
    );
    edgeGlow.position.set(0.64 * wepLen, 0, 0);
    edgeGlow.rotation.z = -Math.PI * 0.45;
    socket.add(edgeGlow);
    rightHand.add(socket);
  } else {
    bladeRootAnchor.position.set(0, 1.0, 0.3);
    bladeTipAnchor.position.set(0, 1.3, 1.1);
    riggedGroup.add(bladeRootAnchor, bladeTipAnchor);
  }

  const clipSpecs: Array<[RudraClipKey3D, THREE.Group | null, boolean]> = [
    ['idle', idleFbx, true],
    ['run', runFbx, true],
    ['dodge', dodgeFbx, false],
    ['attack1', atk1Fbx, false],
    ['attack2', atk2Fbx, false],
    ['attack3', atk3Fbx, false],
    ['heavy', heavyFbx, false],
    ['cast', castFbx, false],
    ['block', blockFbx, false],
    ['hurt', hurtFbx, false],
  ];

  const root = new THREE.Group();
  root.add(riggedGroup);
  root.add(susanoo.root);

  const mixer = new THREE.AnimationMixer(riggedGroup);
  const actions: Partial<Record<RudraClipKey3D, THREE.AnimationAction>> = {};

  for (const [key, grp, loop] of clipSpecs) {
    const rawClip = grp?.animations?.[0];
    if (!rawClip) continue;
    const trimmed = trimSubclip(rawClip, key, RUDRA_CLIP_WINDOWS_3D[key]);
    const clean = buildStabilizedInPlaceClip(trimmed, riggedGroup, standingHipY);
    clean.name = `rudra3d_${key}`;
    const action = mixer.clipAction(clean);
    action.setLoop(loop ? THREE.LoopRepeat : THREE.LoopOnce, loop ? Infinity : 1);
    action.clampWhenFinished = !loop;
    actions[key] = action;
  }

  let currentState: RudraClipKey3D = 'idle';
  actions.idle?.play();

  return {
    root,
    model: riggedGroup,
    mixer,
    actions,
    materials,
    bladeRootAnchor,
    bladeTipAnchor,
    bladeGlowMat,
    susanoo,
    playState: (state: RudraClipKey3D, normalizedProgress?: number, dt = 0.016) => {
      const target = actions[state] || actions.idle;
      if (!target) return;
      const useManualClock =
        typeof normalizedProgress === 'number' && Number.isFinite(normalizedProgress);
      if (state !== currentState) {
        const prev = actions[currentState];
        target.reset();
        target.enabled = true;
        target.setEffectiveWeight(1);
        target.play();
        if (useManualClock) {
          if (prev && prev !== target) prev.stop();
        } else if (prev && prev !== target) {
          prev.crossFadeTo(target, 0.06, false);
        }
        currentState = state;
      }
      if (useManualClock) {
        for (const [k, act] of Object.entries(actions)) {
          if (k !== state && act) act.setEffectiveWeight(0);
        }
        target.setEffectiveWeight(1);
        const dur = Math.max(0.05, target.getClip().duration);
        const clamped = Math.max(0, Math.min(0.995, normalizedProgress));
        const isSwing =
          state === 'attack1' ||
          state === 'attack2' ||
          state === 'attack3' ||
          state === 'heavy' ||
          state === 'cast';
        const phase = isSwing ? 0.1 + clamped * 0.8 : clamped;
        target.time = phase * dur;
        mixer.update(0);
      } else {
        mixer.update(dt);
      }
    },
    setHitFlash: (strength: number) => {
      setAnimeHitFlash(materials, strength, 0xff9248);
    },
    setElementTint: (colorHex: number) => {
      if (bladeGlowMat) bladeGlowMat.color.setHex(colorHex);
    },
    getWorldBladeSegment: (outRoot: THREE.Vector3, outTip: THREE.Vector3) => {
      root.updateMatrixWorld(true);
      bladeRootAnchor.getWorldPosition(outRoot);
      bladeTipAnchor.getWorldPosition(outTip);
    },
  };
}

export interface EnemyRig3D {
  root: THREE.Group;
  mixer: THREE.AnimationMixer;
  actions: Partial<Record<EnemyClipKey3D, THREE.AnimationAction>>;
  materials: THREE.Material[];
  weaponTipNode: THREE.Object3D;
  telegraphOrb: THREE.Mesh;
  floorRingMesh: THREE.Mesh;
  floorFillMesh: THREE.Mesh;
  currentState: EnemyClipKey3D;
  playState: (state: EnemyClipKey3D, dt: number, speedScale?: number) => void;
  setHitFlash: (strength: number) => void;
  setTelegraphColor: (hex: number | null, fillProgress?: number) => void;
}

function attachFloorTelegraph(
  root: THREE.Group,
  radius: number
): { floorRingMesh: THREE.Mesh; floorFillMesh: THREE.Mesh } {
  const ringMat = new THREE.MeshBasicMaterial({
    color: 0xff3b28,
    transparent: true,
    opacity: 0,
    blending: THREE.AdditiveBlending,
    depthWrite: false,
    side: THREE.DoubleSide,
  });
  const fillMat = new THREE.MeshBasicMaterial({
    color: 0xff2818,
    transparent: true,
    opacity: 0,
    blending: THREE.AdditiveBlending,
    depthWrite: false,
    side: THREE.DoubleSide,
  });
  const floorRingMesh = new THREE.Mesh(
    new THREE.RingGeometry(radius * 0.9, radius, 40),
    ringMat
  );
  floorRingMesh.rotation.x = -Math.PI / 2;
  floorRingMesh.position.y = 0.03;

  const floorFillMesh = new THREE.Mesh(
    new THREE.CircleGeometry(radius * 0.9, 40),
    fillMat
  );
  floorFillMesh.rotation.x = -Math.PI / 2;
  floorFillMesh.position.y = 0.025;
  floorFillMesh.scale.setScalar(0.05);

  root.add(floorRingMesh, floorFillMesh);
  return { floorRingMesh, floorFillMesh };
}

/**
 * Loads two completely distinct demon enemy rigs (ZERO Ashen_Warborn / Rudra clones!):
 * - Variant 0: Crimson Skull Warlord (skull-armored demon executioner)
 * - Variant 1: Infernal Maw Sovereign (horned beast warlord on Mixamo biped rig)
 */
export async function loadAsuraGuard3D(variant: 0 | 1): Promise<EnemyRig3D> {
  ensureCleanFbmUrlModifier();
  const isMaw = variant === 1;
  const fbxUrl = isMaw
    ? '/models/Meshy_AI_Meshy_AI_Infernal_Maw_biped/Meshy_AI_Meshy_AI_Infernal_Maw_biped_Animation_Running_withSkin.fbx'
    : '/models/Meshy_AI_Crimson_Skull_Warlord_biped/Meshy_AI_Crimson_Skull_Warlord_biped_Animation_Running_withSkin.fbx';
  const diffUrl = isMaw
    ? '/models/Meshy_AI_Infernal_Maw_Sovereign_20261025_texture_fbx/Meshy_AI_Infernal_Maw_Sovereign_20261025_texture.png'
    : '/models/Meshy_AI_Crimson_Skull_Warlord_biped/Meshy_AI_Crimson_Skull_Warlord_biped_texture_0.png';

  const [riggedGroup, weaponFbx, weaponDiff, diffTex, idleFbx, runFbx, atkFbx, hurtFbx] =
    await Promise.all([
      loadFbxCached(fbxUrl),
      loadFbxCached('/models/Meshy_AI_Bloodforged_Trident_A_1025041928_texture_fbx/Meshy_AI_Bloodforged_Trident_A_1025041928_texture.fbx').catch(() => null),
      loadTextureSafe('/models/Meshy_AI_Bloodforged_Trident_A_1025041928_texture_fbx/Meshy_AI_Bloodforged_Trident_A_1025041928_texture.png'),
      loadTextureSafe(diffUrl),
      loadFbxCached('/animations/pro_melee_axe/standing idle.fbx'),
      loadFbxCached('/animations/pro_melee_axe/standing run forward.fbx'),
      loadFbxCached(
        isMaw
          ? '/animations/pro_melee_axe/standing melee attack horizontal.fbx'
          : '/animations/pro_melee_axe/standing melee attack downward.fbx'
      ),
      loadFbxCached('/animations/pro_melee_axe/standing react large from left.fbx'),
    ]);

  const lifted = smoothTextureToAnimeCelFlats(
    liftTextureToAnimeVibrancy(diffTex, 1.32, 1.2),
    1.16
  );
  if (lifted) lifted.userData.animeLifted = true;
  const mat = createTrueAnimeCelMaterial({
    map: lifted,
    tintHex: isMaw ? 0xc2d8ff : 0xffffff,
    shadowTintHex: isMaw ? 0x2e315e : 0x452854,
    rimColorHex: isMaw ? 0x62b4ff : 0xff5a42,
    rimStrength: 0.78,
    specStrength: 0.30,
    emissiveHex: isMaw ? 0x10142a : 0x1a0b14,
    emissiveIntensity: 0.24,
  });

  bindTexturedGeometryToSkeleton(riggedGroup, null, mat);
  enableShadows(riggedGroup);
  attachSumiInkOutlines(riggedGroup, 0.0052, 0x090512);

  const standingHipY = extractStandingHipY(riggedGroup);
  const rawBox = new THREE.Box3().setFromObject(riggedGroup);
  const rawH = Math.max(0.01, rawBox.max.y - rawBox.min.y);
  const targetH = isMaw ? 2.02 : 1.88;
  const scale = targetH / rawH;
  riggedGroup.scale.setScalar(scale);
  if (Math.abs(standingHipY) <= 0.01) {
    riggedGroup.position.y = -rawBox.min.y * scale;
  }
  riggedGroup.updateMatrixWorld(true);

  const weaponTipNode = new THREE.Object3D();
  const materials: THREE.Material[] = [mat];
  const rightHand =
    riggedGroup.getObjectByName('mixamorigRightHand') ||
    riggedGroup.getObjectByName('RightHand');

  if (rightHand && weaponFbx) {
    const wMat = createTrueAnimeCelMaterial({
      map: liftTextureToAnimeVibrancy(weaponDiff, 1.26, 1.2),
      tintHex: 0xffd2be,
      shadowTintHex: 0x3b2236,
      rimColorHex: 0xff7048,
      rimStrength: 0.72,
      specStrength: 0.38,
    });
    materials.push(wMat);
    weaponFbx.traverse((c) => {
      if ((c as THREE.Mesh).isMesh) {
        const m = c as THREE.Mesh;
        m.material = wMat;
        m.castShadow = true;
        m.frustumCulled = false;
      }
    });
    const hs = new THREE.Vector3();
    rightHand.getWorldScale(hs);
    const wBox = new THREE.Box3().setFromObject(weaponFbx);
    const wSz = new THREE.Vector3();
    wBox.getSize(wSz);
    const maxDim = Math.max(0.001, wSz.x, wSz.y, wSz.z);
    const lScale = 1.22 / (maxDim * Math.max(1e-5, hs.x));
    weaponFbx.scale.setScalar(lScale);
    weaponFbx.rotation.set(-Math.PI * 0.5, 0, -Math.PI * 0.5);
    weaponFbx.position.set(0.24 * maxDim * lScale, 0, 0);
    const socket = new THREE.Group();
    socket.add(weaponFbx);
    weaponTipNode.position.set(0.75 * maxDim * lScale, 0, 0);
    socket.add(weaponTipNode);
    rightHand.add(socket);
  } else {
    weaponTipNode.position.set(0, 1.25, 0.85);
    riggedGroup.add(weaponTipNode);
  }

  const orbMat = new THREE.MeshBasicMaterial({
    color: 0xffbe3b,
    transparent: true,
    opacity: 0,
    blending: THREE.AdditiveBlending,
    depthWrite: false,
  });
  const telegraphOrb = new THREE.Mesh(new THREE.OctahedronGeometry(0.22, 0), orbMat);
  telegraphOrb.position.set(0.25, targetH * 0.74, 0.35);

  const root = new THREE.Group();
  root.add(riggedGroup, telegraphOrb);
  const { floorRingMesh, floorFillMesh } = attachFloorTelegraph(root, isMaw ? 1.55 : 1.45);

  const mixer = new THREE.AnimationMixer(riggedGroup);
  const actions: Partial<Record<EnemyClipKey3D, THREE.AnimationAction>> = {};
  const register = (key: EnemyClipKey3D, grp: THREE.Group | null, loop: boolean, win?: [number, number]) => {
    const raw = grp?.animations?.[0];
    if (!raw) return;
    const trimmed = trimSubclip(raw, key, win);
    const clean = buildStabilizedInPlaceClip(trimmed, riggedGroup, standingHipY);
    clean.name = `guard_${variant}_${key}`;
    const act = mixer.clipAction(clean);
    act.setLoop(loop ? THREE.LoopRepeat : THREE.LoopOnce, loop ? Infinity : 1);
    act.clampWhenFinished = !loop;
    actions[key] = act;
  };

  register('idle', idleFbx || riggedGroup, true);
  register('run', runFbx || riggedGroup, true);
  register('windup', atkFbx, false, [4, 22]);
  register('attack', atkFbx, false, [18, 48]);
  register('stagger', hurtFbx, false, [1, 22]);
  register('roar', hurtFbx, false);
  register('death', hurtFbx, false);

  actions.idle?.play();
  const rig: EnemyRig3D = {
    root,
    mixer,
    actions,
    materials,
    weaponTipNode,
    telegraphOrb,
    floorRingMesh,
    floorFillMesh,
    currentState: 'idle',
    playState: (state: EnemyClipKey3D, dt: number, speedScale = 1.0) => {
      const next = actions[state] || actions.idle;
      if (!next) return;
      if (rig.currentState !== state) {
        const prev = actions[rig.currentState];
        next.reset();
        next.enabled = true;
        next.setEffectiveWeight(1);
        next.setEffectiveTimeScale(speedScale);
        next.play();
        if (prev && prev !== next) prev.crossFadeTo(next, 0.08, false);
        rig.currentState = state;
      } else {
        next.setEffectiveTimeScale(speedScale);
      }
      mixer.update(dt);
    },
    setHitFlash: (strength: number) => {
      setAnimeHitFlash(materials, strength, 0xff7030);
    },
    setTelegraphColor: (hex: number | null, fillProgress = 0) => {
      const m = telegraphOrb.material as THREE.MeshBasicMaterial;
      const rm = floorRingMesh.material as THREE.MeshBasicMaterial;
      const fm = floorFillMesh.material as THREE.MeshBasicMaterial;
      if (hex === null) {
        m.opacity = 0;
        rm.opacity = 0;
        fm.opacity = 0;
      } else {
        m.color.setHex(hex);
        m.opacity = 0.94;
        telegraphOrb.rotation.y += 0.14;
        rm.color.setHex(hex);
        rm.opacity = 0.72;
        fm.color.setHex(hex);
        fm.opacity = 0.24;
        floorFillMesh.scale.setScalar(Math.max(0.08, Math.min(1, fillProgress)));
      }
    },
  };
  return rig;
}

export async function loadDundubhiBoss3D(): Promise<EnemyRig3D> {
  ensureCleanFbmUrlModifier();
  const [riggedGroup, diffTex, idleFbx, runFbx, roarFbx, swipeFbx, slamFbx, staggerFbx, deathFbx] =
    await Promise.all([
      loadFbxCached('/kaalyuga/bellhorn/rigged.fbx'),
      loadTextureSafe('/kaalyuga/bellhorn/diffuse.png'),
      loadFbxCached('/kaalyuga/anims/bellhorn/idle.fbx'),
      loadFbxCached('/kaalyuga/anims/bellhorn/run.fbx'),
      loadFbxCached('/kaalyuga/anims/bellhorn/roar.fbx'),
      loadFbxCached('/kaalyuga/anims/bellhorn/swipe.fbx'),
      loadFbxCached('/kaalyuga/anims/bellhorn/slam.fbx'),
      loadFbxCached('/kaalyuga/anims/bellhorn/stagger.fbx'),
      loadFbxCached('/kaalyuga/anims/bellhorn/death.fbx'),
    ]);

  let hasUv = false;
  riggedGroup.traverse((c) => {
    if ((c as THREE.Mesh).isMesh && (c as THREE.Mesh).geometry?.attributes?.uv) hasUv = true;
  });
  const texGroup = hasUv ? null : await loadFbxCached('/kaalyuga/bellhorn/textured.fbx').catch(() => null);

  const lifted = smoothTextureToAnimeCelFlats(
    liftTextureToAnimeVibrancy(diffTex, 1.34, 1.22),
    1.16
  );
  if (lifted) lifted.userData.animeLifted = true;
  const mat = createTrueAnimeCelMaterial({
    map: lifted,
    tintHex: 0xffffff,
    shadowTintHex: 0x452242,
    rimColorHex: 0xff5a32,
    rimStrength: 0.92,
    specStrength: 0.34,
    emissiveHex: 0x220b12,
    emissiveIntensity: 0.26,
  });

  bindTexturedGeometryToSkeleton(riggedGroup, texGroup, mat);
  enableShadows(riggedGroup);
  attachSumiInkOutlines(riggedGroup, 0.0058, 0x090512);

  const standingHipY = extractStandingHipY(riggedGroup);
  const rawBox = new THREE.Box3().setFromObject(riggedGroup);
  const rawH = Math.max(0.01, rawBox.max.y - rawBox.min.y);
  const scale = 3.1 / rawH;
  riggedGroup.scale.setScalar(scale);

  const weaponTipNode = new THREE.Object3D();
  const rHand = riggedGroup.getObjectByName('mixamorigRightHand') || riggedGroup.getObjectByName('RightHand');
  if (rHand) {
    weaponTipNode.position.set(0.42 / scale, 0, 0);
    rHand.add(weaponTipNode);
  } else {
    weaponTipNode.position.set(0, 1.8, 1.4);
    riggedGroup.add(weaponTipNode);
  }

  const orbMat = new THREE.MeshBasicMaterial({
    color: 0xff3024,
    transparent: true,
    opacity: 0,
    blending: THREE.AdditiveBlending,
    depthWrite: false,
  });
  const telegraphOrb = new THREE.Mesh(new THREE.OctahedronGeometry(0.32, 0), orbMat);
  telegraphOrb.position.set(0, 2.55, 0.55);

  const root = new THREE.Group();
  root.add(riggedGroup, telegraphOrb);
  const { floorRingMesh, floorFillMesh } = attachFloorTelegraph(root, 2.55);

  const mixer = new THREE.AnimationMixer(riggedGroup);
  const actions: Partial<Record<EnemyClipKey3D, THREE.AnimationAction>> = {};
  const register = (key: EnemyClipKey3D, grp: THREE.Group | null, loop: boolean) => {
    const raw = grp?.animations?.[0];
    if (!raw) return;
    const clean = buildStabilizedInPlaceClip(raw, riggedGroup, standingHipY);
    clean.name = `dundubhi3d_${key}`;
    const act = mixer.clipAction(clean);
    act.setLoop(loop ? THREE.LoopRepeat : THREE.LoopOnce, loop ? Infinity : 1);
    act.clampWhenFinished = !loop;
    actions[key] = act;
  };

  register('idle', idleFbx, true);
  register('run', runFbx, true);
  register('windup', roarFbx, false);
  register('attack', swipeFbx, false);
  register('stagger', staggerFbx, true);
  register('roar', slamFbx, false);
  register('death', deathFbx, false);

  actions.idle?.play();
  const rig: EnemyRig3D = {
    root,
    mixer,
    actions,
    materials: [mat],
    weaponTipNode,
    telegraphOrb,
    floorRingMesh,
    floorFillMesh,
    currentState: 'idle',
    playState: (state: EnemyClipKey3D, dt: number, speedScale = 1.0) => {
      const next = actions[state] || actions.idle;
      if (!next) return;
      if (rig.currentState !== state) {
        const prev = actions[rig.currentState];
        next.reset();
        next.enabled = true;
        next.setEffectiveWeight(1);
        next.setEffectiveTimeScale(speedScale);
        next.play();
        if (prev && prev !== next) prev.crossFadeTo(next, 0.1, false);
        rig.currentState = state;
      } else {
        next.setEffectiveTimeScale(speedScale);
      }
      mixer.update(dt);
    },
    setHitFlash: (strength: number) => {
      setAnimeHitFlash([mat], strength, 0xff5a28);
    },
    setTelegraphColor: (hex: number | null, fillProgress = 0) => {
      const m = telegraphOrb.material as THREE.MeshBasicMaterial;
      const rm = floorRingMesh.material as THREE.MeshBasicMaterial;
      const fm = floorFillMesh.material as THREE.MeshBasicMaterial;
      if (hex === null) {
        m.opacity = 0;
        rm.opacity = 0;
        fm.opacity = 0;
      } else {
        m.color.setHex(hex);
        m.opacity = 0.96;
        telegraphOrb.rotation.y += 0.16;
        rm.color.setHex(hex);
        rm.opacity = 0.78;
        fm.color.setHex(hex);
        fm.opacity = 0.25;
        floorFillMesh.scale.setScalar(Math.max(0.08, Math.min(1, fillProgress)));
      }
    },
  };
  return rig;
}
