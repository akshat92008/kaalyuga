import * as THREE from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import { EffectComposer } from 'three/examples/jsm/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/examples/jsm/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/examples/jsm/postprocessing/UnrealBloomPass.js';
import { OutputPass } from 'three/examples/jsm/postprocessing/OutputPass.js';

export interface BrazierFlameRig {
  light: THREE.PointLight;
  flameMesh: THREE.Mesh<THREE.PlaneGeometry, THREE.ShaderMaterial>;
  baseIntensity: number;
  phase: number;
  basePos: THREE.Vector3;
}

export interface SanctumWorld {
  scene: THREE.Scene;
  camera: THREE.PerspectiveCamera;
  renderer: THREE.WebGLRenderer;
  composer: EffectComposer | null;
  bloomPass: UnrealBloomPass | null;
  moonLight: THREE.DirectionalLight;
  impactLight: THREE.PointLight;
  braziers: BrazierFlameRig[];
  rainLines: THREE.LineSegments;
  rainPositions: Float32Array;
  embers: THREE.Points;
  emberPositions: Float32Array;
  emberSeeds: Float32Array;
  daisGroup: THREE.Group;
  pillarsGroup: THREE.Group;
  /** World-space collision pillars (x, z, radius) so combat stays grounded inside walls */
  obstacles: Array<{ x: number; z: number; radius: number }>;
  arenaRadius: number;
  update: (dt: number, elapsed: number, focusPos: THREE.Vector3) => void;
  flashImpactLight: (pos: THREE.Vector3, colorHex: number, intensity: number, decayRate?: number) => void;
  render: () => void;
  resize: (width: number, height: number) => void;
  dispose: () => void;
}

const ECLIPSE_SKY_VERTEX = /* glsl */ `
  varying vec3 vWorldDir;
  void main() {
    vec4 wp = modelMatrix * vec4(position, 1.0);
    vWorldDir = normalize(position);
    gl_Position = projectionMatrix * viewMatrix * wp;
  }
`;

const ECLIPSE_SKY_FRAGMENT = /* glsl */ `
  uniform float uTime;
  varying vec3 vWorldDir;

  float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
  }

  float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash(i);
    float b = hash(i + vec2(1.0, 0.0));
    float c = hash(i + vec2(0.0, 1.0));
    float d = hash(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
  }

  float fbm(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    for (int i = 0; i < 4; i++) {
      v += a * noise(p);
      p = p * 2.04 + vec2(11.3, 7.1);
      a *= 0.5;
    }
    return v;
  }

  void main() {
    vec3 d = normalize(vWorldDir);
    float h = clamp(d.y, -0.2, 1.0);

    // Vibrant Demon Slayer Wisteria-Twilight zenith -> rose-vermilion horizon (light Arkham storm)
    vec3 zenith = vec3(0.10, 0.13, 0.30);
    vec3 midSky = vec3(0.24, 0.18, 0.38);
    vec3 horizon = vec3(0.68, 0.32, 0.34);
    vec3 sky = mix(horizon, midSky, smoothstep(-0.02, 0.26, h));
    sky = mix(sky, zenith, smoothstep(0.26, 0.85, h));

    // Painterly layered anime twilight clouds
    vec2 cloudUv = d.xz / (abs(d.y) + 0.26) * 0.9 + vec2(uTime * 0.012, uTime * 0.005);
    float clouds = fbm(cloudUv * 2.4);
    float cloudMask = smoothstep(0.42, 0.78, clouds) * smoothstep(0.0, 0.32, h) * (1.0 - smoothstep(0.65, 0.98, h));
    sky = mix(sky, vec3(0.32, 0.22, 0.42), cloudMask * 0.58);

    // Kurukshetra Blood Eclipse Moon positioned behind the northern broken Torana arch (-Z)
    vec3 moonDir = normalize(vec3(0.06, 0.27, -0.96));
    float cosTheta = dot(d, moonDir);
    float moonDisk = smoothstep(0.9966, 0.9974, cosTheta);
    float corona = exp(-max(0.0, 1.0 - cosTheta) * 95.0);
    float outerCrimson = exp(-max(0.0, 1.0 - cosTheta) * 14.0);

    // Dark eclipsed core + incandescent silver-crimson corona rim
    vec3 eclipseCol = vec3(0.85, 0.22, 0.14) * outerCrimson * 0.55;
    eclipseCol += vec3(1.0, 0.78, 0.62) * corona * 0.95;
    sky += eclipseCol * (1.0 - cloudMask * 0.52);
    sky = mix(sky, vec3(0.02, 0.015, 0.025), moonDisk);

    // Subtle Rim glow right along eclipse edge
    float rim = smoothstep(0.9960, 0.9968, cosTheta) * (1.0 - moonDisk);
    sky += vec3(1.0, 0.86, 0.72) * rim * 1.4;

    gl_FragColor = vec4(sky, 1.0);
  }
`;

const BRAZIER_FIRE_VERTEX = /* glsl */ `
  varying vec2 vUv;
  void main() {
    vUv = uv;
    gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
  }
`;

const BRAZIER_FIRE_FRAGMENT = /* glsl */ `
  uniform float uTime;
  uniform float uPhase;
  varying vec2 vUv;

  float hash(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 34.5);
    return fract(p.x * p.y);
  }

  float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(
      mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
      mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x),
      f.y
    );
  }

  float fbm(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    for (int i = 0; i < 4; i++) {
      v += a * noise(p);
      p *= 2.05;
      a *= 0.5;
    }
    return v;
  }

  void main() {
    float x = (vUv.x - 0.5) * 2.0;
    float y = vUv.y;
    float wobble = (fbm(vec2(x * 2.4, y * 3.8 - uTime * 3.4 + uPhase)) - 0.5) * 0.55;
    float shape = abs(x + wobble * smoothstep(0.1, 0.95, y));
    float widthAtY = mix(0.62, 0.04, pow(y, 1.15));
    float mask = (1.0 - smoothstep(widthAtY * 0.5, widthAtY, shape)) * smoothstep(0.02, 0.14, y) * (1.0 - smoothstep(0.72, 1.0, y));
    if (mask <= 0.02) discard;

    float core = (1.0 - smoothstep(0.0, widthAtY * 0.42, shape)) * (1.0 - smoothstep(0.15, 0.68, y));
    vec3 col = mix(vec3(0.88, 0.16, 0.03), vec3(1.0, 0.62, 0.12), smoothstep(0.25, 0.78, mask));
    col = mix(col, vec3(1.0, 0.94, 0.68), core * 0.85);
    gl_FragColor = vec4(col, mask * 0.92);
  }
`;

function createWetBasaltTextures(): {
  map: THREE.CanvasTexture;
  roughnessMap: THREE.CanvasTexture;
  bumpMap: THREE.CanvasTexture;
} {
  const size = 512;
  const colCanvas = document.createElement('canvas');
  colCanvas.width = size;
  colCanvas.height = size;
  const colCtx = colCanvas.getContext('2d')!;

  const roughCanvas = document.createElement('canvas');
  roughCanvas.width = size;
  roughCanvas.height = size;
  const roughCtx = roughCanvas.getContext('2d')!;

  const bumpCanvas = document.createElement('canvas');
  bumpCanvas.width = size;
  bumpCanvas.height = size;
  const bumpCtx = bumpCanvas.getContext('2d')!;

  // Luminous indigo-slate carved temple flagstones (readable 2.5D surface for cel VFX)
  colCtx.fillStyle = '#252b42';
  colCtx.fillRect(0, 0, size, size);
  roughCtx.fillStyle = '#929292';
  roughCtx.fillRect(0, 0, size, size);
  bumpCtx.fillStyle = '#848484';
  bumpCtx.fillRect(0, 0, size, size);

  const rows = 6;
  const rowH = size / rows;
  let seed = 109;
  const rand = () => {
    seed = (seed * 1664525 + 1013904223) % 4294967296;
    return seed / 4294967296;
  };

  for (let row = 0; row < rows; row++) {
    const y = row * rowH;
    const cols = row % 2 === 0 ? 4 : 3;
    let curX = row % 2 === 1 ? -42 : 0;
    while (curX < size) {
      const w = (size / cols) * (0.78 + rand() * 0.44);
      const rV = 42 + Math.floor(rand() * 14);
      const gV = 48 + Math.floor(rand() * 14);
      const bV = 74 + Math.floor(rand() * 18);
      colCtx.fillStyle = `rgb(${rV}, ${gV}, ${bV})`;
      colCtx.fillRect(curX + 2, y + 2, w - 4, rowH - 4);

      const roughVal = Math.floor(124 + rand() * 50);
      roughCtx.fillStyle = `rgb(${roughVal},${roughVal},${roughVal})`;
      roughCtx.fillRect(curX + 2, y + 2, w - 4, rowH - 4);

      // Subtle mottled stone grain
      for (let k = 0; k < 28; k++) {
        const sx = curX + 4 + rand() * Math.max(4, w - 8);
        const sy = y + 4 + rand() * Math.max(4, rowH - 8);
        const r = 3 + rand() * 14;
        colCtx.fillStyle = rand() > 0.5 ? 'rgba(180,200,255,0.032)' : 'rgba(14,16,32,0.18)';
        colCtx.beginPath();
        colCtx.arc(sx, sy, r, 0, Math.PI * 2);
        colCtx.fill();
      }

      colCtx.strokeStyle = 'rgba(14, 16, 30, 0.90)';
      colCtx.lineWidth = 3;
      colCtx.strokeRect(curX + 1, y + 1, w - 2, rowH - 2);

      bumpCtx.strokeStyle = '#1e1e1e';
      bumpCtx.lineWidth = 4;
      bumpCtx.strokeRect(curX + 1, y + 1, w - 2, rowH - 2);

      curX += w;
    }
  }

  // Soften stone puddle glare so moonlight never blows out into white floor hotspots
  for (let p = 0; p < 14; p++) {
    const px = rand() * size;
    const py = rand() * size;
    const pr = 24 + rand() * 48;
    const g = roughCtx.createRadialGradient(px, py, 2, px, py, pr);
    g.addColorStop(0, 'rgba(155,155,155,0.72)');
    g.addColorStop(1, 'rgba(205,205,205,0)');
    roughCtx.fillStyle = g;
    roughCtx.beginPath();
    roughCtx.arc(px, py, pr, 0, Math.PI * 2);
    roughCtx.fill();
  }

  // Hairline tectonic fractures across slabs
  for (let c = 0; c < 22; c++) {
    let cx = rand() * size;
    let cy = rand() * size;
    const steps = 4 + Math.floor(rand() * 5);
    colCtx.strokeStyle = 'rgba(5, 6, 9, 0.82)';
    colCtx.lineWidth = 1.4;
    bumpCtx.strokeStyle = '#181818';
    bumpCtx.lineWidth = 2.0;
    colCtx.beginPath();
    bumpCtx.beginPath();
    colCtx.moveTo(cx, cy);
    bumpCtx.moveTo(cx, cy);
    for (let s = 0; s < steps; s++) {
      cx += (rand() - 0.5) * 32;
      cy += (rand() - 0.5) * 32;
      colCtx.lineTo(cx, cy);
      bumpCtx.lineTo(cx, cy);
    }
    colCtx.stroke();
    bumpCtx.stroke();
  }

  const configureTex = (canvas: HTMLCanvasElement, srgb = false) => {
    const tex = new THREE.CanvasTexture(canvas);
    tex.wrapS = THREE.RepeatWrapping;
    tex.wrapT = THREE.RepeatWrapping;
    tex.repeat.set(12, 12);
    if (srgb) tex.colorSpace = THREE.SRGBColorSpace;
    tex.anisotropy = 8;
    tex.needsUpdate = true;
    return tex;
  };

  return {
    map: configureTex(colCanvas, true),
    roughnessMap: configureTex(roughCanvas, false),
    bumpMap: configureTex(bumpCanvas, false),
  };
}

function setShadowFlags(obj: THREE.Object3D, cast = true, receive = true): void {
  obj.traverse((child) => {
    const mesh = child as THREE.Mesh;
    if (mesh.isMesh) {
      mesh.castShadow = cast;
      mesh.receiveShadow = receive;
      mesh.frustumCulled = false;
      const mats = Array.isArray(mesh.material) ? mesh.material : [mesh.material];
      for (const m of mats) {
        const sm = m as THREE.MeshStandardMaterial;
        if (sm && 'roughness' in sm) {
          sm.roughness = Math.max(0.76, sm.roughness);
          sm.metalness = Math.min(0.18, sm.metalness);
        }
      }
    }
  });
}

export async function createSanctumWorld(container: HTMLElement): Promise<SanctumWorld> {
  const width = Math.max(320, container.clientWidth || window.innerWidth);
  const height = Math.max(240, container.clientHeight || window.innerHeight);

  const renderer = new THREE.WebGLRenderer({
    antialias: true,
    powerPreference: 'high-performance',
  });
  const gl = renderer.getContext();
  const dbgExt = gl.getExtension('WEBGL_debug_renderer_info');
  const rendererName = dbgExt ? String(gl.getParameter(dbgExt.UNMASKED_RENDERER_WEBGL) || '') : '';
  const isSoftwareGl = /swiftshader|llvmpipe|software/i.test(rendererName);

  renderer.setPixelRatio(isSoftwareGl ? 1 : Math.min(window.devicePixelRatio || 1, 2));
  renderer.setSize(width, height, false);
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;
  renderer.toneMapping = THREE.LinearToneMapping;
  renderer.toneMappingExposure = 1.04;
  renderer.domElement.style.width = '100%';
  renderer.domElement.style.height = '100%';
  renderer.domElement.style.display = 'block';
  container.appendChild(renderer.domElement);

  const scene = new THREE.Scene();
  scene.background = new THREE.Color(0x181b34);
  scene.fog = new THREE.FogExp2(0x1f2140, 0.0105);

  const camera = new THREE.PerspectiveCamera(38, width / height, 0.2, 160);
  camera.position.set(4.5, 10.8, 12.2);
  camera.lookAt(0, 1.0, 0);

  // Night Blood Eclipse Sky Dome
  const skyUniforms = { uTime: { value: 0 } };
  const skyMat = new THREE.ShaderMaterial({
    uniforms: skyUniforms,
    vertexShader: ECLIPSE_SKY_VERTEX,
    fragmentShader: ECLIPSE_SKY_FRAGMENT,
    side: THREE.BackSide,
    depthWrite: false,
  });
  const skyDome = new THREE.Mesh(new THREE.SphereGeometry(95, 32, 24), skyMat);
  scene.add(skyDome);

  // Crisp Silver-Moon Key Light casting clean diagonal Arkham shadows without overblown glare
  const moonLight = new THREE.DirectionalLight(0xcce0ff, 1.72);
  moonLight.position.set(-14, 22, -16);
  moonLight.castShadow = true;
  const shadowSize = isSoftwareGl ? 512 : 2048;
  moonLight.shadow.mapSize.set(shadowSize, shadowSize);
  moonLight.shadow.camera.near = 2;
  moonLight.shadow.camera.far = 64;
  const d = 18;
  moonLight.shadow.camera.left = -d;
  moonLight.shadow.camera.right = d;
  moonLight.shadow.camera.top = d;
  moonLight.shadow.camera.bottom = -d;
  moonLight.shadow.bias = -0.0005;
  scene.add(moonLight);
  scene.add(moonLight.target);

  // Luminous Demon Slayer twilight fill (violet-wisteria shadow bounce + sky clarity)
  const hemiLight = new THREE.HemisphereLight(0x98b6ff, 0x4b345d, 1.35);
  scene.add(hemiLight);

  const crimsonRimLight = new THREE.DirectionalLight(0xff6b4d, 0.92);
  crimsonRimLight.position.set(8, 7, -18);
  scene.add(crimsonRimLight);

  // Transient Combat Impact Flash Light
  const impactLight = new THREE.PointLight(0xff7722, 0, 14, 1.5);
  impactLight.position.set(0, 1.6, 0);
  scene.add(impactLight);
  let impactDecay = 9.0;

  // Wet Carved Basalt Temple Floor
  const floorTex = createWetBasaltTextures();
  const floorMat = new THREE.MeshStandardMaterial({
    map: floorTex.map,
    roughnessMap: floorTex.roughnessMap,
    bumpMap: floorTex.bumpMap,
    bumpScale: 0.04,
    roughness: 0.88,
    metalness: 0.04,
  });
  const floorMesh = new THREE.Mesh(new THREE.PlaneGeometry(76, 76), floorMat);
  floorMesh.rotation.x = -Math.PI / 2;
  floorMesh.receiveShadow = true;
  scene.add(floorMesh);

  // Engraved Golden Sanctuary Perimeter Ring flush on floor
  const mandalaRingMat = new THREE.MeshStandardMaterial({
    color: 0x9c6d2c,
    roughness: 0.36,
    metalness: 0.65,
    emissive: 0x3b1a06,
    emissiveIntensity: 0.55,
  });
  const outerBoundRing = new THREE.Mesh(new THREE.RingGeometry(13.2, 13.48, 64), mandalaRingMat);
  outerBoundRing.rotation.x = -Math.PI / 2;
  outerBoundRing.position.y = 0.012;
  outerBoundRing.receiveShadow = true;
  scene.add(outerBoundRing);

  // Load Blender GLB Sanctum Assets
  const loader = new GLTFLoader();
  const loadGlb = (url: string) =>
    new Promise<THREE.Group>((resolve, reject) => {
      loader.load(url, (gltf) => resolve(gltf.scene), undefined, reject);
    });

  const daisGroup = new THREE.Group();
  const pillarsGroup = new THREE.Group();
  scene.add(daisGroup, pillarsGroup);

  const braziers: BrazierFlameRig[] = [];
  const obstacles: Array<{ x: number; z: number; radius: number }> = [];

  const createFlameHead = (x: number, y: number, z: number, intensity: number, phase: number) => {
    const mat = new THREE.ShaderMaterial({
      uniforms: {
        uTime: { value: 0 },
        uPhase: { value: phase },
      },
      vertexShader: BRAZIER_FIRE_VERTEX,
      fragmentShader: BRAZIER_FIRE_FRAGMENT,
      transparent: true,
      blending: THREE.AdditiveBlending,
      depthWrite: false,
      side: THREE.DoubleSide,
    });
    const flameMesh = new THREE.Mesh(new THREE.PlaneGeometry(1.15, 1.45), mat);
    flameMesh.position.set(x, y + 0.58, z);

    const light = new THREE.PointLight(0xff6b24, intensity, 14.5, 1.65);
    light.position.set(x, y + 0.85, z);

    scene.add(flameMesh, light);
    braziers.push({
      light,
      flameMesh,
      baseIntensity: intensity,
      phase,
      basePos: new THREE.Vector3(x, y, z),
    });
  };

  try {
    const texLoader = new THREE.TextureLoader();
    const loadPaintedTex = (url: string, srgb = true, repeat = 1) =>
      new Promise<THREE.Texture>((resolve, reject) => {
        texLoader.load(
          url,
          (t) => {
            t.wrapS = THREE.RepeatWrapping;
            t.wrapT = THREE.RepeatWrapping;
            t.repeat.set(repeat, repeat);
            if (srgb) t.colorSpace = THREE.SRGBColorSpace;
            t.needsUpdate = true;
            resolve(t);
          },
          undefined,
          reject
        );
      });

    const [
      pillarSrc,
      archSrc,
      brazierSrc,
      daisSrc,
      obeliskSrc,
      lanternSrc,
      stoneMap,
      stoneBump,
      brassMap,
      wisteriaTex,
    ] = await Promise.all([
      loadGlb('/kaalyuga/env3d/temple_pillar.glb'),
      loadGlb('/kaalyuga/env3d/sanctum_arch.glb'),
      loadGlb('/kaalyuga/env3d/brass_brazier.glb'),
      loadGlb('/kaalyuga/env3d/war_dais.glb'),
      loadGlb('/kaalyuga/env3d/kurukshetra_obelisk.glb'),
      loadGlb('/kaalyuga/env3d/shrine_lantern.glb').catch(() => null),
      loadPaintedTex('/kaalyuga/env3d/temple_stone_albedo.png', true, 1),
      loadPaintedTex('/kaalyuga/env3d/temple_stone_bump.png', false, 1),
      loadPaintedTex('/kaalyuga/env3d/brass_patina_albedo.png', true, 1),
      loadPaintedTex('/kaalyuga/env3d/wisteria_cluster.png', true, 1),
    ]);
    wisteriaTex.wrapS = THREE.ClampToEdgeWrapping;
    wisteriaTex.wrapT = THREE.ClampToEdgeWrapping;

    const paintedStoneMat = new THREE.MeshStandardMaterial({
      map: stoneMap,
      bumpMap: stoneBump,
      bumpScale: 0.055,
      roughness: 0.84,
      metalness: 0.05,
    });
    const paintedBronzeMat = new THREE.MeshStandardMaterial({
      map: brassMap,
      roughness: 0.56,
      metalness: 0.34,
    });
    const shrinePaperMat = new THREE.MeshBasicMaterial({
      color: 0xffd088,
    });

    const applyPaintedMats = (obj: THREE.Object3D) => {
      obj.traverse((c) => {
        const m = c as THREE.Mesh;
        if (!m.isMesh) return;
        const srcMat = Array.isArray(m.material) ? m.material[0] : m.material;
        const mName = (srcMat?.name || m.name || '').toLowerCase();
        if (mName.includes('paper') || mName.includes('coal') || mName.includes('glow')) {
          m.material = shrinePaperMat;
        } else if (mName.includes('bronze') || mName.includes('brass') || mName.includes('hilt') || mName.includes('finial')) {
          m.material = paintedBronzeMat;
        } else {
          m.material = paintedStoneMat;
        }
      });
    };

    // Central raised sacrificial battle dais at northern half of arena
    const dais = daisSrc.clone(true);
    dais.position.set(0, 0, -9.2);
    dais.scale.setScalar(0.85);
    applyPaintedMats(dais);
    setShadowFlags(dais, true, true);
    daisGroup.add(dais);

    // Towering northern broken Torana gateway silhouetting Dundubhi against dusk sky
    const arch = archSrc.clone(true);
    arch.position.set(0, 0, -16.8);
    arch.scale.setScalar(1.25);
    applyPaintedMats(arch);
    setShadowFlags(arch, true, true);
    pillarsGroup.add(arch);

    const wisteriaMat = new THREE.MeshBasicMaterial({
      map: wisteriaTex,
      transparent: true,
      alphaTest: 0.14,
      side: THREE.DoubleSide,
      depthWrite: true,
    });
    const addWisteriaCanopy = (wx: number, wy: number, wz: number, scale = 2.4) => {
      for (let i = 0; i < 2; i++) {
        const card = new THREE.Mesh(new THREE.PlaneGeometry(scale, scale), wisteriaMat);
        card.position.set(wx, wy, wz);
        card.rotation.y = i === 0 ? 0.35 : 0.35 + Math.PI * 0.5;
        pillarsGroup.add(card);
      }
    };
    addWisteriaCanopy(-4.4, 7.2, -15.6, 3.0);
    addWisteriaCanopy(4.4, 7.2, -15.6, 3.0);

    // Side Sanctuary Colonnade Pillars + Hanging Wisteria clusters
    const pillarPositions: Array<[number, number, number]> = [
      [-8.8, -10.5, 0.15],
      [8.8, -10.5, -0.22],
      [-9.6, -2.2, 0.45],
      [9.6, -2.2, -0.45],
      [-8.6, 6.2, -0.18],
      [8.6, 6.2, 0.30],
    ];
    for (const [px, pz, ry] of pillarPositions) {
      const pMesh = pillarSrc.clone(true);
      pMesh.position.set(px, 0, pz);
      pMesh.rotation.y = ry;
      applyPaintedMats(pMesh);
      setShadowFlags(pMesh, true, true);
      pillarsGroup.add(pMesh);
      obstacles.push({ x: px, z: pz, radius: 1.25 });
      addWisteriaCanopy(px + (px < 0 ? 0.85 : -0.85), 4.65, pz, 2.35);
    }

    // Glowing Stone Shrine Lanterns along flanking perimeter
    if (lanternSrc) {
      const lanternPos: Array<[number, number]> = [
        [-7.4, -12.6],
        [7.4, -12.6],
        [-10.4, 2.2],
        [10.4, 2.2],
      ];
      for (const [lx, lz] of lanternPos) {
        const lan = lanternSrc.clone(true);
        lan.position.set(lx, 0, lz);
        applyPaintedMats(lan);
        setShadowFlags(lan, true, true);
        pillarsGroup.add(lan);
        obstacles.push({ x: lx, z: lz, radius: 0.72 });
      }
    }

    // Perimeter planted sword monoliths
    const obeliskPositions: Array<[number, number, number]> = [
      [-13.5, -13.5, 0.55],
      [13.5, -13.5, -0.7],
      [-14.0, 2.5, 1.15],
      [14.0, 2.5, -1.2],
      [-12.2, 11.2, 0.35],
      [12.2, 11.2, -0.45],
    ];
    for (const [ox, oz, ry] of obeliskPositions) {
      const ob = obeliskSrc.clone(true);
      ob.position.set(ox, 0, oz);
      ob.rotation.y = ry;
      ob.scale.setScalar(1.15);
      applyPaintedMats(ob);
      setShadowFlags(ob, true, true);
      pillarsGroup.add(ob);
    }

    // Flanking carved twilight sanctuary wall ruins mapped with painted masonry
    const wallMap = stoneMap.clone();
    wallMap.repeat.set(3, 1.4);
    wallMap.needsUpdate = true;
    const wallMat = new THREE.MeshStandardMaterial({
      map: wallMap,
      bumpMap: stoneBump,
      bumpScale: 0.04,
      roughness: 0.84,
      metalness: 0.06,
    });
    for (const side of [-1, 1]) {
      const wall = new THREE.Mesh(new THREE.BoxGeometry(11.5, 4.4, 1.4), wallMat);
      wall.position.set(side * 11.4, 2.2, -16.8);
      wall.castShadow = true;
      wall.receiveShadow = true;
      pillarsGroup.add(wall);

      const battlement = new THREE.Mesh(new THREE.BoxGeometry(11.9, 0.65, 1.75), wallMat);
      battlement.position.set(side * 11.4, 4.55, -16.8);
      battlement.castShadow = true;
      pillarsGroup.add(battlement);
    }

    // Lit Chola Brass Braziers throwing warm amber glow with hammered patina
    const brazierPositions: Array<[number, number, number, number]> = [
      [-5.6, -8.5, 5.4, 0.0],
      [5.6, -8.5, 5.4, 1.7],
      [-6.8, -1.2, 4.8, 3.1],
      [6.8, -1.2, 4.8, 4.4],
      [-5.6, 6.2, 4.4, 2.3],
      [5.6, 6.2, 4.4, 5.1],
    ];
    for (const [bx, bz, intensity, phase] of brazierPositions) {
      const bzMesh = brazierSrc.clone(true);
      bzMesh.position.set(bx, 0, bz);
      applyPaintedMats(bzMesh);
      setShadowFlags(bzMesh, true, true);
      pillarsGroup.add(bzMesh);
      obstacles.push({ x: bx, z: bz, radius: 0.92 });
      createFlameHead(bx, 1.12, bz, intensity, phase);
    }
  } catch (err) {
    console.warn('[SanctumScene] Fallback geometry active:', err);
  }

  // Night Storm Rain Streaks catching moonlight across courtyard
  const rainCount = isSoftwareGl ? 320 : 720;
  const rainPositions = new Float32Array(rainCount * 6);
  for (let i = 0; i < rainCount; i++) {
    const rx = (Math.random() - 0.5) * 34;
    const ry = Math.random() * 14;
    const rz = (Math.random() - 0.5) * 34;
    const idx = i * 6;
    rainPositions[idx] = rx;
    rainPositions[idx + 1] = ry;
    rainPositions[idx + 2] = rz;
    rainPositions[idx + 3] = rx - 0.09;
    rainPositions[idx + 4] = ry - 0.65;
    rainPositions[idx + 5] = rz + 0.05;
  }
  const rainGeo = new THREE.BufferGeometry();
  rainGeo.setAttribute('position', new THREE.BufferAttribute(rainPositions, 3));
  const rainMat = new THREE.LineBasicMaterial({
    color: 0x8ea9dc,
    transparent: true,
    opacity: 0.24,
    depthWrite: false,
  });
  const rainLines = new THREE.LineSegments(rainGeo, rainMat);
  scene.add(rainLines);

  // Floating Brazier Ash & Hot Embers
  const emberCount = isSoftwareGl ? 90 : 180;
  const emberPositions = new Float32Array(emberCount * 3);
  const emberSeeds = new Float32Array(emberCount * 3);
  for (let i = 0; i < emberCount; i++) {
    emberPositions[i * 3] = (Math.random() - 0.5) * 24;
    emberPositions[i * 3 + 1] = Math.random() * 6.5;
    emberPositions[i * 3 + 2] = (Math.random() - 0.5) * 24;
    emberSeeds[i * 3] = 0.6 + Math.random() * 1.4;
    emberSeeds[i * 3 + 1] = Math.random() * Math.PI * 2;
    emberSeeds[i * 3 + 2] = 0.4 + Math.random() * 0.8;
  }
  const emberGeo = new THREE.BufferGeometry();
  emberGeo.setAttribute('position', new THREE.BufferAttribute(emberPositions, 3));
  const emberMat = new THREE.PointsMaterial({
    color: 0xff7b28,
    size: 0.075,
    transparent: true,
    opacity: 0.82,
    blending: THREE.AdditiveBlending,
    depthWrite: false,
  });
  const embers = new THREE.Points(emberGeo, emberMat);
  scene.add(embers);

  // Subtle Selective HDR Bloom on hardware WebGL (skip multi-pass composer on software GL so FPS stays crisp)
  let composer: EffectComposer | null = null;
  let bloomPass: UnrealBloomPass | null = null;
  if (!isSoftwareGl) {
    try {
      composer = new EffectComposer(renderer);
      composer.addPass(new RenderPass(scene, camera));
      bloomPass = new UnrealBloomPass(
        new THREE.Vector2(width, height),
        0.20,
        0.22,
        0.92
      );
      composer.addPass(bloomPass);
      composer.addPass(new OutputPass());
    } catch {
      composer = null;
      bloomPass = null;
    }
  }

  return {
    scene,
    camera,
    renderer,
    composer,
    bloomPass,
    moonLight,
    impactLight,
    braziers,
    rainLines,
    rainPositions,
    embers,
    emberPositions,
    emberSeeds,
    daisGroup,
    pillarsGroup,
    obstacles,
    arenaRadius: 12.6,
    update: (dt: number, elapsed: number, focusPos: THREE.Vector3) => {
      skyUniforms.uTime.value = elapsed;

      // Keep shadow map tightly focused around Rudra & active combat
      moonLight.target.position.set(focusPos.x, 0, focusPos.z);
      moonLight.position.set(focusPos.x - 14, 22, focusPos.z - 16);
      moonLight.target.updateMatrixWorld();

      // Flicker braziers & billboard swirling GLSL flames cleanly toward camera
      for (const b of braziers) {
        const flicker =
          Math.sin(elapsed * 8.2 + b.phase) * 0.14 +
          Math.sin(elapsed * 15.7 + b.phase * 1.9) * 0.08;
        b.light.intensity = b.baseIntensity * (1 + flicker);
        b.flameMesh.material.uniforms.uTime.value = elapsed;
        b.flameMesh.lookAt(camera.position.x, b.flameMesh.position.y, camera.position.z);
      }

      // Decay combat hit flash light
      if (impactLight.intensity > 0.01) {
        impactLight.intensity *= Math.exp(-impactDecay * dt);
      } else {
        impactLight.intensity = 0;
      }

      // Update rain volume centered around hero
      const speedY = 17.5;
      for (let i = 0; i < rainCount; i++) {
        const idx = i * 6;
        rainPositions[idx] -= 2.4 * dt;
        rainPositions[idx + 1] -= speedY * dt;
        rainPositions[idx + 2] += 1.2 * dt;
        if (rainPositions[idx + 1] < 0) {
          rainPositions[idx] = focusPos.x + (Math.random() - 0.5) * 28;
          rainPositions[idx + 1] = 11 + Math.random() * 4;
          rainPositions[idx + 2] = focusPos.z + (Math.random() - 0.5) * 28;
        }
        rainPositions[idx + 3] = rainPositions[idx] - 0.08;
        rainPositions[idx + 4] = rainPositions[idx + 1] - 0.58;
        rainPositions[idx + 5] = rainPositions[idx + 2] + 0.04;
      }
      rainLines.geometry.attributes.position.needsUpdate = true;

      // Rise glowing embers toward storm sky
      for (let i = 0; i < emberCount; i++) {
        const idx = i * 3;
        const speed = emberSeeds[idx];
        const phase = emberSeeds[idx + 1];
        const sway = emberSeeds[idx + 2];
        emberPositions[idx] += Math.sin(elapsed * 1.9 + phase) * sway * dt;
        emberPositions[idx + 1] += speed * dt;
        emberPositions[idx + 2] += Math.cos(elapsed * 1.5 + phase) * sway * dt;
        if (emberPositions[idx + 1] > 7.5) {
          emberPositions[idx] = focusPos.x + (Math.random() - 0.5) * 22;
          emberPositions[idx + 1] = 0.25;
          emberPositions[idx + 2] = focusPos.z + (Math.random() - 0.5) * 22;
        }
      }
      embers.geometry.attributes.position.needsUpdate = true;
    },
    flashImpactLight: (pos: THREE.Vector3, colorHex: number, intensity: number, decayRate = 10) => {
      impactLight.position.set(pos.x, Math.max(1.2, pos.y + 1.0), pos.z);
      impactLight.color.setHex(colorHex);
      impactLight.intensity = intensity;
      impactDecay = decayRate;
    },
    render: () => {
      if (composer) {
        composer.render();
      } else {
        renderer.render(scene, camera);
      }
    },
    resize: (w: number, h: number) => {
      const safeW = Math.max(320, Math.round(w));
      const safeH = Math.max(240, Math.round(h));
      camera.aspect = safeW / safeH;
      camera.updateProjectionMatrix();
      renderer.setSize(safeW, safeH, false);
      if (composer) {
        composer.setSize(safeW, safeH);
      }
      if (bloomPass) {
        bloomPass.resolution.set(safeW, safeH);
      }
    },
    dispose: () => {
      skyMat.dispose();
      skyDome.geometry.dispose();
      floorMat.dispose();
      floorMesh.geometry.dispose();
      floorTex.map.dispose();
      floorTex.roughnessMap.dispose();
      floorTex.bumpMap.dispose();
      rainGeo.dispose();
      rainMat.dispose();
      emberGeo.dispose();
      emberMat.dispose();
      composer?.dispose();
      renderer.dispose();
      if (renderer.domElement.parentNode === container) {
        container.removeChild(renderer.domElement);
      }
    },
  };
}
