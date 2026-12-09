import * as THREE from 'three';

export type BreathingStyleId = 'steel' | 'agni' | 'vajra' | 'varuna' | 'vayu' | 'susanoo';

export interface StylePaletteSpec {
  id: BreathingStyleId;
  label: string;
  sanskrit: string;
  coreHex: number;
  midHex: number;
  edgeHex: number;
  lightHex: number;
  inkHex: number;
}

export const BREATHING_STYLES: Record<BreathingStyleId, StylePaletteSpec> = {
  steel: {
    id: 'steel',
    label: 'ASURA STEEL',
    sanskrit: 'खड्ग',
    coreHex: 0xffffff,
    midHex: 0xaec2de,
    edgeHex: 0x3b4a66,
    lightHex: 0x8fb4ff,
    inkHex: 0x06070d,
  },
  agni: {
    id: 'agni',
    label: 'AGNI · HINOKAMI',
    sanskrit: 'अग्नि',
    coreHex: 0xfff4c2,
    midHex: 0xff9d2e,
    edgeHex: 0xd92514,
    lightHex: 0xff621a,
    inkHex: 0x090203,
  },
  vajra: {
    id: 'vajra',
    label: 'VAJRA · THUNDER',
    sanskrit: 'वज्र',
    coreHex: 0xffffff,
    midHex: 0xffe45e,
    edgeHex: 0x2662ff,
    lightHex: 0x6ba6ff,
    inkHex: 0x050816,
  },
  varuna: {
    id: 'varuna',
    label: 'VARUNA · ABYSS TIDE',
    sanskrit: 'वरुण',
    coreHex: 0xf0fbff,
    midHex: 0x38d9ff,
    edgeHex: 0x1044b8,
    lightHex: 0x32a8ff,
    inkHex: 0x04091a,
  },
  vayu: {
    id: 'vayu',
    label: 'VAYU · GALE',
    sanskrit: 'वायु',
    coreHex: 0xe8fff5,
    midHex: 0x4ef0a6,
    edgeHex: 0x117a54,
    lightHex: 0x3be096,
    inkHex: 0x040f0a,
  },
  susanoo: {
    id: 'susanoo',
    label: 'KALA-BHAIRAVA',
    sanskrit: 'रौद्र',
    coreHex: 0xffe48c,
    midHex: 0xe6292e,
    edgeHex: 0x45060f,
    lightHex: 0xff4028,
    inkHex: 0x060103,
  },
};

const FLIPBOOK_VERTEX = /* glsl */ `
  varying vec2 vUv;
  void main() {
    vUv = uv;
    gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
  }
`;

const FLIPBOOK_FRAGMENT = /* glsl */ `
  uniform sampler2D uMap;
  uniform float uCols;
  uniform float uRows;
  uniform float uCell;
  uniform float uOpacity;
  uniform float uBoost;
  uniform vec3 uTint;
  varying vec2 vUv;

  void main() {
    float col = mod(floor(uCell), uCols);
    float row = floor(floor(uCell) / uCols);
    // Inset slightly inside each grid cell to avoid edge bleeding
    vec2 padUv = vec2(0.025, 0.025) + vUv * vec2(0.95, 0.94);
    float texU = (col + padUv.x) / uCols;
    float texV = 1.0 - (row + (1.0 - padUv.y)) / uRows;
    vec4 tex = texture2D(uMap, vec2(texU, texV));
    if (tex.a <= 0.04) discard;
    vec3 rgb = tex.rgb * uTint * uBoost;
    gl_FragColor = vec4(rgb, tex.a * uOpacity);
  }
`;

interface StyleAtlasSet {
  slashes: THREE.Texture | null;
  vortex: THREE.Texture | null;
  shock: THREE.Texture | null;
  arc: THREE.Texture | null;
}

interface ActiveFlipbook {
  mesh: THREE.Mesh<THREE.BufferGeometry, THREE.ShaderMaterial>;
  life: number;
  maxLife: number;
  startCell: number;
  endCell: number;
  spinY: number;
  spinZ: number;
  startScale: number;
  endScale: number;
  billboard: boolean;
  vel?: THREE.Vector3;
}

interface ActiveSpark {
  mesh: THREE.Mesh;
  vel: THREE.Vector3;
  life: number;
  maxLife: number;
  gravity: number;
}

interface ActiveBolt {
  group: THREE.Group;
  mats: THREE.MeshBasicMaterial[];
  geos: THREE.BufferGeometry[];
  life: number;
  maxLife: number;
}

interface ActiveGroundCrack {
  mesh: THREE.Mesh<THREE.BufferGeometry, THREE.ShaderMaterial>;
  life: number;
  maxLife: number;
}

export class DemonSlayerVfx3D {
  private scene: THREE.Scene;
  private flipbooks: ActiveFlipbook[] = [];
  private sparks: ActiveSpark[] = [];
  private bolts: ActiveBolt[] = [];
  private cracks: ActiveGroundCrack[] = [];

  private atlases: Partial<Record<BreathingStyleId, StyleAtlasSet>> = {};
  private parryTex: THREE.Texture | null = null;
  private hitTex: THREE.Texture | null = null;

  private wakeSamples: Array<{ root: THREE.Vector3; tip: THREE.Vector3 }> = [];
  private wakeMesh: THREE.Mesh<THREE.BufferGeometry, THREE.MeshBasicMaterial>;
  private wakeGeo: THREE.BufferGeometry;
  private wakePosBuf = new Float32Array(28 * 2 * 3);
  private wakeUvBuf = new Float32Array(28 * 2 * 2);
  private wakeActive = false;
  private wakeFade = 0;

  private sharedQuadGeo = new THREE.PlaneGeometry(1, 1);
  private sharedSparkGeo = new THREE.OctahedronGeometry(0.065, 0);

  constructor(scene: THREE.Scene) {
    this.scene = scene;
    this.wakeGeo = new THREE.BufferGeometry();
    this.wakeGeo.setAttribute('position', new THREE.BufferAttribute(this.wakePosBuf, 3));
    this.wakeGeo.setAttribute('uv', new THREE.BufferAttribute(this.wakeUvBuf, 2));
    const idx: number[] = [];
    for (let i = 0; i < 27; i++) {
      const b = i * 2;
      idx.push(b, b + 1, b + 2, b + 1, b + 3, b + 2);
    }
    this.wakeGeo.setIndex(idx);
    this.wakeGeo.setDrawRange(0, 0);

    const wakeMat = new THREE.MeshBasicMaterial({
      color: 0xff8c2b,
      transparent: true,
      opacity: 0.55,
      blending: THREE.AdditiveBlending,
      depthWrite: false,
      side: THREE.DoubleSide,
    });
    this.wakeMesh = new THREE.Mesh(this.wakeGeo, wakeMat);
    this.wakeMesh.frustumCulled = false;
    scene.add(this.wakeMesh);

    this.preloadPaintedAtlases();
  }

  private preloadPaintedAtlases(): void {
    const loader = new THREE.TextureLoader();
    const loadTex = (url: string): THREE.Texture => {
      const t = loader.load(url);
      t.colorSpace = THREE.SRGBColorSpace;
      t.minFilter = THREE.LinearFilter;
      t.magFilter = THREE.LinearFilter;
      t.wrapS = THREE.ClampToEdgeWrapping;
      t.wrapT = THREE.ClampToEdgeWrapping;
      return t;
    };

    const agniSet: StyleAtlasSet = {
      slashes: loadTex('/kaalyuga/vfx/clean_parashu_slashes_3x3.png'),
      vortex: loadTex('/kaalyuga/vfx/clean_molten_slag_4x2.png'),
      shock: loadTex('/kaalyuga/vfx/clean_shockwave_4x2.png'),
      arc: loadTex('/kaalyuga/vfx/clean_blood_slash_8x1.png'),
    };
    this.atlases.agni = agniSet;
    this.atlases.steel = agniSet;

    for (const st of ['varuna', 'vajra', 'vayu', 'susanoo'] as const) {
      this.atlases[st] = {
        slashes: loadTex(`/kaalyuga/vfx/ds_${st}_slashes_3x3.png`),
        vortex: loadTex(`/kaalyuga/vfx/ds_${st}_vortex_4x2.png`),
        shock: loadTex(`/kaalyuga/vfx/ds_${st}_shock_4x2.png`),
        arc: loadTex(`/kaalyuga/vfx/ds_${st}_arc_8x1.png`),
      };
    }

    this.parryTex = loadTex('/kaalyuga/vfx/clean_parry_sparks_4x2.png');
    this.hitTex = loadTex('/kaalyuga/vfx/clean_damage_hit_8x1.png');
  }

  private spawnFlipbook(opts: {
    tex: THREE.Texture | null;
    cols: number;
    rows: number;
    startCell: number;
    endCell: number;
    pos: THREE.Vector3;
    rot?: THREE.Euler;
    width: number;
    height: number;
    duration: number;
    startScale?: number;
    endScale?: number;
    spinY?: number;
    spinZ?: number;
    boost?: number;
    tintHex?: number;
    billboard?: boolean;
    vel?: THREE.Vector3;
  }): void {
    if (!opts.tex) return;
    const mat = new THREE.ShaderMaterial({
      uniforms: {
        uMap: { value: opts.tex },
        uCols: { value: opts.cols },
        uRows: { value: opts.rows },
        uCell: { value: opts.startCell },
        uOpacity: { value: 1.0 },
        uBoost: { value: opts.boost ?? 1.18 },
        uTint: { value: new THREE.Color(opts.tintHex ?? 0xffffff) },
      },
      vertexShader: FLIPBOOK_VERTEX,
      fragmentShader: FLIPBOOK_FRAGMENT,
      transparent: true,
      blending: THREE.NormalBlending, // Preserves dark Sumi-e brush ink outlines!
      depthWrite: false,
      side: THREE.DoubleSide,
    });

    const mesh = new THREE.Mesh(this.sharedQuadGeo, mat);
    mesh.position.copy(opts.pos);
    mesh.scale.set(opts.width * (opts.startScale ?? 1), opts.height * (opts.startScale ?? 1), 1);
    if (opts.rot) mesh.rotation.copy(opts.rot);
    mesh.frustumCulled = false;
    mesh.renderOrder = 10;

    this.scene.add(mesh);
    this.flipbooks.push({
      mesh,
      life: 0,
      maxLife: opts.duration,
      startCell: opts.startCell,
      endCell: opts.endCell,
      spinY: opts.spinY ?? 0,
      spinZ: opts.spinZ ?? 0,
      startScale: opts.startScale ?? 1,
      endScale: opts.endScale ?? 1.08,
      billboard: opts.billboard ?? false,
      vel: opts.vel,
    });
  }

  public beginBladeWake(style: BreathingStyleId): void {
    this.wakeSamples.length = 0;
    this.wakeActive = true;
    this.wakeFade = 1;
    const spec = BREATHING_STYLES[style];
    this.wakeMesh.material.color.setHex(spec.midHex);
    this.wakeMesh.material.opacity = 0.0;
    this.wakeGeo.setDrawRange(0, 0);
  }

  public pushBladeWakeSample(root: THREE.Vector3, tip: THREE.Vector3): void {
    if (!this.wakeActive) return;
    const last = this.wakeSamples[this.wakeSamples.length - 1];
    if (last && last.tip.distanceTo(tip) < 0.08) return;
    this.wakeSamples.push({ root: root.clone(), tip: tip.clone() });
    if (this.wakeSamples.length >= 2 && Math.random() > 0.35) {
      const tangent = tip.clone().sub(last ? last.tip : root);
      this.spawnSparks(tip, tangent, this.wakeMesh.material.color.getHex(), 1, 4.2);
    }
  }

  public endBladeWake(): void {
    this.wakeActive = false;
  }

  private rebuildWakeGeometry(): void {
    const n = this.wakeSamples.length;
    if (n < 2) {
      this.wakeGeo.setDrawRange(0, 0);
      return;
    }
    const maxPts = Math.min(28, n * 2);
    for (let i = 0; i < maxPts; i++) {
      const u = i / Math.max(1, maxPts - 1);
      const f = u * (n - 1);
      const s = Math.min(n - 2, Math.floor(f));
      const t = f - s;
      const a = this.wakeSamples[s];
      const b = this.wakeSamples[s + 1];
      const rx = a.root.x + (b.root.x - a.root.x) * t;
      const ry = a.root.y + (b.root.y - a.root.y) * t;
      const rz = a.root.z + (b.root.z - a.root.z) * t;
      const tx = a.tip.x + (b.tip.x - a.tip.x) * t;
      const ty = a.tip.y + (b.tip.y - a.tip.y) * t;
      const tz = a.tip.z + (b.tip.z - a.tip.z) * t;

      const taper = Math.sin(Math.min(1, u) * Math.PI * 0.5);
      const bx = rx + (tx - rx) * (1 - 0.85 * taper);
      const by = ry + (ty - ry) * (1 - 0.85 * taper);
      const bz = rz + (tz - rz) * (1 - 0.85 * taper);

      const pOff = i * 6;
      this.wakePosBuf[pOff] = bx;
      this.wakePosBuf[pOff + 1] = by;
      this.wakePosBuf[pOff + 2] = bz;
      this.wakePosBuf[pOff + 3] = tx;
      this.wakePosBuf[pOff + 4] = ty;
      this.wakePosBuf[pOff + 5] = tz;

      const uvOff = i * 4;
      this.wakeUvBuf[uvOff] = u;
      this.wakeUvBuf[uvOff + 1] = 0;
      this.wakeUvBuf[uvOff + 2] = u;
      this.wakeUvBuf[uvOff + 3] = 1;
    }
    this.wakeGeo.attributes.position.needsUpdate = true;
    this.wakeGeo.attributes.uv.needsUpdate = true;
    this.wakeGeo.setDrawRange(0, (maxPts - 1) * 6);
  }

  /**
   * Unmistakable hand-painted Demon Slayer Breathing Arts using alpha-inked
   * ukiyo-e flipbooks, crashing impact pillars, swirling element cyclones,
   * and jagged lightning conduits.
   */
  public spawnBreathingArt(opts: {
    origin: THREE.Vector3;
    strikePos: THREE.Vector3;
    yaw: number;
    style: BreathingStyleId;
    comboStep: number;
    heavy: boolean;
    isExec?: boolean;
  }): void {
    const atlas = this.atlases[opts.style] || this.atlases.agni!;
    const spec = BREATHING_STYLES[opts.style];
    const big = opts.heavy || Boolean(opts.isExec);
    const forward = new THREE.Vector3(Math.sin(opts.yaw), 0, Math.cos(opts.yaw));
    const slashCenter = opts.origin.clone().addScaledVector(forward, big ? 1.5 : 1.35);
    slashCenter.y = 1.08;

    // 1. Wide painted calligraphy cleave sheet sweeping cleanly in 3D space
    const rotA = new THREE.Euler(
      -Math.PI * 0.42 + (opts.comboStep === 2 ? 0.28 : -0.18),
      opts.yaw + (opts.comboStep === 2 ? -0.4 : 0.4),
      opts.comboStep === 2 ? -0.45 : 0.35,
      'YXZ'
    );
    this.spawnFlipbook({
      tex: atlas.slashes,
      cols: 3,
      rows: 3,
      startCell: 0,
      endCell: 2,
      pos: slashCenter,
      rot: rotA,
      width: big ? 4.8 : 3.6,
      height: big ? 3.2 : 2.35,
      duration: big ? 0.42 : 0.30,
      startScale: 0.9,
      endScale: 1.18,
      spinZ: opts.comboStep === 2 ? -1.4 : 1.4,
      boost: 1.24,
    });

    // Crisp 8-frame crescent brushstroke follow-through tilted diagonally
    this.spawnFlipbook({
      tex: atlas.arc,
      cols: 8,
      rows: 1,
      startCell: 2,
      endCell: 7,
      pos: slashCenter.clone().add(new THREE.Vector3(0, 0.2, 0)),
      rot: new THREE.Euler(-Math.PI * 0.32, opts.yaw, opts.comboStep === 2 ? 0.5 : -0.5, 'YXZ'),
      width: big ? 4.2 : 3.2,
      height: big ? 3.0 : 2.2,
      duration: big ? 0.40 : 0.28,
      startScale: 0.95,
      endScale: 1.15,
      boost: 1.25,
    });

    if (!big) {
      this.spawnSparks(
        opts.strikePos.clone().add(new THREE.Vector3(0, 1.0, 0)),
        forward,
        spec.midHex,
        10,
        7.2
      );
      return;
    }

    // HEAVY BREATHING ART / EXECUTION — Element-Specific Signature Choreography!
    this.spawnGroundCrack(opts.strikePos, spec.midHex, opts.isExec ? 2.4 : 1.85);
    this.spawnSparks(
      opts.strikePos.clone().add(new THREE.Vector3(0, 1.0, 0)),
      new THREE.Vector3(0, 1, 0),
      spec.coreHex,
      opts.isExec ? 28 : 20,
      10.0
    );

    if (opts.style === 'agni' || opts.style === 'susanoo') {
      // Hinokami / Kala-Bhairava Flame Cyclone Ring + Erupting Inked Fire Pillar
      this.spawnFlipbook({
        tex: atlas.slashes,
        cols: 3,
        rows: 3,
        startCell: 6,
        endCell: 8,
        pos: opts.origin.clone().add(new THREE.Vector3(0, 0.32, 0)),
        rot: new THREE.Euler(-Math.PI * 0.5, 0, opts.yaw),
        width: opts.isExec ? 6.0 : 5.2,
        height: opts.isExec ? 6.0 : 5.2,
        duration: 0.52,
        startScale: 0.85,
        endScale: 1.25,
        spinZ: 2.2,
        boost: 1.22,
      });
      this.spawnFlipbook({
        tex: atlas.slashes,
        cols: 3,
        rows: 3,
        startCell: 3,
        endCell: 5,
        pos: opts.strikePos.clone().add(new THREE.Vector3(0, 1.75, 0)),
        width: 4.0,
        height: 4.0,
        duration: 0.48,
        startScale: 0.88,
        endScale: 1.15,
        billboard: true,
        boost: 1.24,
      });
      this.spawnFlipbook({
        tex: atlas.vortex,
        cols: 4,
        rows: 2,
        startCell: 4,
        endCell: 7,
        pos: opts.strikePos.clone().add(new THREE.Vector3(0, 1.85, 0)),
        width: 3.6,
        height: 4.2,
        duration: 0.50,
        startScale: 0.85,
        endScale: 1.22,
        billboard: true,
        boost: 1.22,
      });
    } else if (opts.style === 'vajra') {
      // Thunderclap & Flash — jagged 3D lightning + crisp painted shockwave burst + pillar bolt
      const startPt = opts.origin.clone().add(new THREE.Vector3(0, 1.05, 0));
      const endPt = opts.strikePos.clone().add(new THREE.Vector3(0, 1.05, 0));
      this.spawnLightningBolt(startPt, endPt, 'vajra');
      this.spawnLightningBolt(
        startPt.clone().add(new THREE.Vector3(0, 0.4, 0)),
        endPt.clone().add(new THREE.Vector3(0, -0.2, 0)),
        'vajra'
      );
      this.spawnFlipbook({
        tex: atlas.slashes,
        cols: 3,
        rows: 3,
        startCell: 3,
        endCell: 5,
        pos: endPt.clone().add(new THREE.Vector3(0, 0.75, 0)),
        width: 4.2,
        height: 4.4,
        duration: 0.46,
        startScale: 0.9,
        endScale: 1.2,
        billboard: true,
        boost: 1.28,
      });
      this.spawnFlipbook({
        tex: atlas.shock,
        cols: 4,
        rows: 2,
        startCell: 0,
        endCell: 7,
        pos: endPt.clone().setY(0.45),
        rot: new THREE.Euler(-Math.PI * 0.5, 0, 0),
        width: 5.0,
        height: 5.0,
        duration: 0.44,
        startScale: 0.75,
        endScale: 1.35,
        boost: 1.26,
      });
    } else if (opts.style === 'varuna') {
      // Constant Flux Water Dragon — swirling painted cobalt vortex + seafoam ocean cyclone
      this.spawnFlipbook({
        tex: atlas.vortex,
        cols: 4,
        rows: 2,
        startCell: 0,
        endCell: 3,
        pos: opts.strikePos.clone().add(new THREE.Vector3(0, 0.45, 0)),
        rot: new THREE.Euler(-Math.PI * 0.44, 0, opts.yaw),
        width: 5.4,
        height: 5.4,
        duration: 0.54,
        startScale: 0.85,
        endScale: 1.28,
        spinZ: 2.5,
        boost: 1.22,
      });
      this.spawnFlipbook({
        tex: atlas.slashes,
        cols: 3,
        rows: 3,
        startCell: 6,
        endCell: 8,
        pos: opts.origin.clone().add(new THREE.Vector3(0, 0.55, 0)),
        rot: new THREE.Euler(-Math.PI * 0.48, 0, 0),
        width: 5.0,
        height: 5.0,
        duration: 0.50,
        startScale: 0.88,
        endScale: 1.22,
        spinZ: -2.0,
        boost: 1.22,
      });
      this.spawnWaterFoamCrests(opts.strikePos, opts.yaw, spec.midHex, spec.coreHex, 14);
    } else if (opts.style === 'vayu') {
      // Dust Whirlwind Cutter — triple jagged emerald wind-claw shockwaves + tearing vortex
      this.spawnFlipbook({
        tex: atlas.vortex,
        cols: 4,
        rows: 2,
        startCell: 0,
        endCell: 3,
        pos: opts.strikePos.clone().add(new THREE.Vector3(0, 0.9, 0)),
        rot: new THREE.Euler(-Math.PI * 0.36, opts.yaw, 0),
        width: 5.2,
        height: 5.2,
        duration: 0.52,
        startScale: 0.82,
        endScale: 1.30,
        spinZ: 3.0,
        boost: 1.24,
      });
      this.spawnFlipbook({
        tex: atlas.shock,
        cols: 4,
        rows: 2,
        startCell: 1,
        endCell: 6,
        pos: opts.strikePos.clone().add(new THREE.Vector3(0, 0.4, 0)),
        rot: new THREE.Euler(-Math.PI * 0.5, 0, opts.yaw),
        width: 5.6,
        height: 5.6,
        duration: 0.48,
        startScale: 0.8,
        endScale: 1.32,
        boost: 1.22,
      });
      this.spawnFlipbook({
        tex: atlas.slashes,
        cols: 3,
        rows: 3,
        startCell: 3,
        endCell: 5,
        pos: opts.strikePos.clone().add(new THREE.Vector3(0, 1.65, 0)),
        width: 4.0,
        height: 4.0,
        duration: 0.50,
        startScale: 0.9,
        endScale: 1.18,
        billboard: true,
        boost: 1.22,
      });
    }
  }

  public spawnChargeGlint(pos: THREE.Vector3, style: BreathingStyleId): void {
    const spec = BREATHING_STYLES[style];
    this.spawnFlipbook({
      tex: this.parryTex,
      cols: 4,
      rows: 2,
      startCell: 0,
      endCell: 1,
      pos: pos.clone(),
      width: 1.4,
      height: 1.4,
      duration: 0.18,
      startScale: 0.65,
      endScale: 1.25,
      billboard: true,
      tintHex: spec.coreHex,
      boost: 1.35,
    });
  }

  public spawnDashStreak(pos: THREE.Vector3, dir: THREE.Vector3, style: BreathingStyleId): void {
    const spec = BREATHING_STYLES[style];
    const atlas = this.atlases[style] || this.atlases.agni!;
    this.spawnFlipbook({
      tex: atlas.arc,
      cols: 8,
      rows: 1,
      startCell: 4,
      endCell: 7,
      pos: pos.clone().add(new THREE.Vector3(0, 0.8, 0)),
      rot: new THREE.Euler(-Math.PI * 0.42, Math.atan2(dir.x, dir.z), 0),
      width: 2.6,
      height: 1.8,
      duration: 0.24,
      startScale: 0.9,
      endScale: 1.15,
      boost: 1.2,
    });
    this.spawnSparks(
      pos.clone().add(new THREE.Vector3(0, 0.9, 0)),
      dir.clone().negate(),
      spec.midHex,
      10,
      5.8
    );
  }

  public spawnImpactBurst(pos: THREE.Vector3, style: BreathingStyleId): void {
    const spec = BREATHING_STYLES[style];
    this.spawnFlipbook({
      tex: this.hitTex,
      cols: 8,
      rows: 1,
      startCell: 1,
      endCell: 6,
      pos: pos.clone().add(new THREE.Vector3(0, 1.05, 0)),
      width: 2.3,
      height: 2.3,
      duration: 0.24,
      startScale: 0.85,
      endScale: 1.22,
      billboard: true,
      tintHex: spec.midHex,
      boost: 1.28,
    });
  }

  public spawnLightningBolt(start: THREE.Vector3, end: THREE.Vector3, style: BreathingStyleId = 'vajra'): void {
    const spec = BREATHING_STYLES[style];
    const group = new THREE.Group();
    const mats: THREE.MeshBasicMaterial[] = [];
    const geos: THREE.BufferGeometry[] = [];

    const buildChain = (from: THREE.Vector3, to: THREE.Vector3, radius: number, colorHex: number) => {
      const segs = 10;
      const pts: THREE.Vector3[] = [];
      for (let i = 0; i <= segs; i++) {
        const t = i / segs;
        const p = new THREE.Vector3().lerpVectors(from, to, t);
        if (i > 0 && i < segs) {
          const amp = 0.55 * Math.sin(t * Math.PI);
          p.x += (Math.random() - 0.5) * amp * 2.1;
          p.y += (Math.random() - 0.35) * amp * 1.4;
          p.z += (Math.random() - 0.5) * amp * 2.1;
        }
        pts.push(p);
      }
      const curve = new THREE.CatmullRomCurve3(pts, false, 'centripetal', 0.1);
      const geo = new THREE.TubeGeometry(curve, 18, radius, 5, false);
      const mat = new THREE.MeshBasicMaterial({
        color: colorHex,
        transparent: true,
        opacity: 1,
        blending: THREE.AdditiveBlending,
        depthWrite: false,
      });
      geos.push(geo);
      mats.push(mat);
      group.add(new THREE.Mesh(geo, mat));
      return pts;
    };

    const mainPts = buildChain(start, end, 0.055, spec.coreHex);
    buildChain(start, end, 0.11, spec.edgeHex);
    if (mainPts.length > 5) {
      const forkStart = mainPts[3];
      const forkEnd = mainPts[7].clone().add(new THREE.Vector3((Math.random() - 0.5) * 2.4, 0.65, (Math.random() - 0.5) * 2.4));
      buildChain(forkStart, forkEnd, 0.032, spec.midHex);
    }

    this.scene.add(group);
    this.bolts.push({ group, mats, geos, life: 0, maxLife: 0.38 });
  }

  public spawnSparks(pos: THREE.Vector3, dir: THREE.Vector3, colorHex: number, count = 16, speed = 7.5): void {
    for (let i = 0; i < count; i++) {
      const mat = new THREE.MeshBasicMaterial({
        color: colorHex,
        transparent: true,
        opacity: 1,
        blending: THREE.AdditiveBlending,
        depthWrite: false,
      });
      const m = new THREE.Mesh(this.sharedSparkGeo, mat);
      m.position.copy(pos);
      m.scale.set(0.65, 0.65, 3.2);
      const vel = dir
        .clone()
        .normalize()
        .add(new THREE.Vector3((Math.random() - 0.5) * 1.6, Math.random() * 1.1, (Math.random() - 0.5) * 1.6))
        .normalize()
        .multiplyScalar(speed * (0.55 + Math.random() * 0.9));
      m.lookAt(pos.clone().add(vel));
      this.scene.add(m);
      this.sparks.push({
        mesh: m,
        vel,
        life: 0,
        maxLife: 0.24 + Math.random() * 0.22,
        gravity: 9.5,
      });
    }
  }

  public spawnWaterFoamCrests(
    pos: THREE.Vector3,
    yaw: number,
    midHex: number,
    coreHex: number,
    count = 12
  ): void {
    for (let i = 0; i < count; i++) {
      const ang = yaw - 1.3 + (i / Math.max(1, count - 1)) * 2.6;
      const dir = new THREE.Vector3(Math.sin(ang), 0.75 + Math.random() * 0.6, Math.cos(ang));
      const p = pos.clone().add(new THREE.Vector3(Math.sin(ang) * 0.65, 0.55, Math.cos(ang) * 0.65));
      this.spawnSparks(p, dir, i % 2 === 0 ? coreHex : midHex, 2, 6.8);
    }
  }

  public spawnParryClash(pos: THREE.Vector3): void {
    this.spawnSparks(pos, new THREE.Vector3(0, 1, 0), 0xffe47a, 24, 10.5);
    this.spawnFlipbook({
      tex: this.parryTex,
      cols: 4,
      rows: 2,
      startCell: 0,
      endCell: 3,
      pos: pos.clone(),
      width: 3.1,
      height: 3.1,
      duration: 0.32,
      startScale: 0.85,
      endScale: 1.32,
      billboard: true,
      boost: 1.35,
    });
    this.spawnFlipbook({
      tex: this.parryTex,
      cols: 4,
      rows: 2,
      startCell: 4,
      endCell: 7,
      pos: pos.clone().add(new THREE.Vector3(0, 0.15, 0)),
      width: 3.4,
      height: 2.2,
      duration: 0.28,
      startScale: 0.8,
      endScale: 1.25,
      billboard: true,
      boost: 1.28,
    });
  }

  public spawnGroundCrack(pos: THREE.Vector3, colorHex: number, scale = 1.6): void {
    const geo = new THREE.PlaneGeometry(2.6 * scale, 2.6 * scale);
    const mat = new THREE.ShaderMaterial({
      uniforms: {
        uLife: { value: 0 },
        uColor: { value: new THREE.Color(colorHex) },
      },
      vertexShader: FLIPBOOK_VERTEX,
      fragmentShader: /* glsl */ `
        uniform float uLife;
        uniform vec3 uColor;
        varying vec2 vUv;
        void main() {
          vec2 p = (vUv - 0.5) * 2.0;
          float r = length(p);
          if (r > 1.0) discard;
          float ang = atan(p.y, p.x);
          float sector = 6.2831853 / 5.0;
          float localA = mod(ang + sector * 0.5, sector) - sector * 0.5;
          float zig = (abs(fract(r * 4.5 + floor((ang + 3.14159) / sector) * 0.37) - 0.5) - 0.25) * 0.085;
          float fissure = (1.0 - smoothstep(0.004, 0.018, abs(r * sin(localA) + zig)))
            * step(0.06, r) * (1.0 - smoothstep(0.45, 0.88, r));
          float soot = exp(-r * r * 22.0) * 0.22;
          float fade = 1.0 - smoothstep(0.45, 1.0, uLife);
          float alpha = clamp((soot + fissure * 0.82) * fade, 0.0, 0.86);
          if (alpha <= 0.02) discard;
          vec3 col = mix(uColor * 0.55, uColor * 1.25, fissure);
          gl_FragColor = vec4(col, alpha);
        }
      `,
      transparent: true,
      depthWrite: false,
      side: THREE.DoubleSide,
    });
    const mesh = new THREE.Mesh(geo, mat);
    mesh.position.set(pos.x, 0.025, pos.z);
    mesh.rotation.x = -Math.PI * 0.5;
    mesh.rotation.z = Math.random() * Math.PI * 2;
    this.scene.add(mesh);
    this.cracks.push({ mesh, life: 0, maxLife: 0.9 });
  }

  public update(dt: number, cameraPos?: THREE.Vector3): void {
    if (!this.wakeActive && this.wakeFade > 0) {
      this.wakeFade = Math.max(0, this.wakeFade - dt * 6.5);
      this.wakeMesh.material.opacity = 0.48 * this.wakeFade;
      if (this.wakeFade <= 0.01) {
        this.wakeSamples.length = 0;
        this.wakeGeo.setDrawRange(0, 0);
      }
    }

    for (let i = this.flipbooks.length - 1; i >= 0; i--) {
      const f = this.flipbooks[i];
      f.life += dt;
      const norm = f.life / f.maxLife;
      if (norm >= 1) {
        this.scene.remove(f.mesh);
        f.mesh.material.dispose();
        this.flipbooks.splice(i, 1);
      } else {
        const span = Math.max(0, f.endCell - f.startCell);
        const cell = f.startCell + Math.min(span, Math.floor(norm * (span + 0.99)));
        f.mesh.material.uniforms.uCell.value = cell;
        f.mesh.material.uniforms.uOpacity.value = 1.0 - Math.pow(Math.max(0, norm - 0.55) / 0.45, 1.5);
        if (f.billboard && cameraPos) {
          f.mesh.lookAt(cameraPos);
        } else {
          f.mesh.rotation.y += f.spinY * dt;
          f.mesh.rotation.z += f.spinZ * dt;
        }
        const s = f.startScale + (f.endScale - f.startScale) * norm;
        const baseW = f.mesh.scale.x / Math.max(0.01, (f.startScale + (f.endScale - f.startScale) * Math.max(0, (f.life - dt) / f.maxLife)));
        const baseH = f.mesh.scale.y / Math.max(0.01, (f.startScale + (f.endScale - f.startScale) * Math.max(0, (f.life - dt) / f.maxLife)));
        f.mesh.scale.x = baseW * s;
        f.mesh.scale.y = baseH * s;
        if (f.vel) f.mesh.position.addScaledVector(f.vel, dt);
      }
    }

    for (let i = this.bolts.length - 1; i >= 0; i--) {
      const b = this.bolts[i];
      b.life += dt;
      const norm = b.life / b.maxLife;
      if (norm >= 1) {
        this.scene.remove(b.group);
        b.geos.forEach((g) => g.dispose());
        b.mats.forEach((m) => m.dispose());
        this.bolts.splice(i, 1);
      } else {
        const op = 1 - Math.pow(norm, 1.6);
        for (const m of b.mats) m.opacity = op;
      }
    }

    for (let i = this.sparks.length - 1; i >= 0; i--) {
      const sp = this.sparks[i];
      sp.life += dt;
      const norm = sp.life / sp.maxLife;
      if (norm >= 1) {
        this.scene.remove(sp.mesh);
        (sp.mesh.material as THREE.Material).dispose();
        this.sparks.splice(i, 1);
      } else {
        sp.vel.y -= sp.gravity * dt;
        sp.mesh.position.addScaledVector(sp.vel, dt);
        sp.mesh.lookAt(sp.mesh.position.clone().add(sp.vel));
        (sp.mesh.material as THREE.MeshBasicMaterial).opacity = 1 - norm;
      }
    }

    for (let i = this.cracks.length - 1; i >= 0; i--) {
      const c = this.cracks[i];
      c.life += dt;
      const norm = c.life / c.maxLife;
      if (norm >= 1) {
        this.scene.remove(c.mesh);
        c.mesh.geometry.dispose();
        c.mesh.material.dispose();
        this.cracks.splice(i, 1);
      } else {
        c.mesh.material.uniforms.uLife.value = norm;
      }
    }
  }

  public dispose(): void {
    this.flipbooks.forEach((f) => {
      this.scene.remove(f.mesh);
      f.mesh.material.dispose();
    });
    this.bolts.forEach((b) => {
      this.scene.remove(b.group);
      b.geos.forEach((g) => g.dispose());
      b.mats.forEach((m) => m.dispose());
    });
    this.sparks.forEach((sp) => {
      this.scene.remove(sp.mesh);
      (sp.mesh.material as THREE.Material).dispose();
    });
    this.cracks.forEach((c) => {
      this.scene.remove(c.mesh);
      c.mesh.geometry.dispose();
      c.mesh.material.dispose();
    });
    this.scene.remove(this.wakeMesh);
    this.wakeGeo.dispose();
    this.wakeMesh.material.dispose();
    this.sharedQuadGeo.dispose();
    this.sharedSparkGeo.dispose();
  }
}
