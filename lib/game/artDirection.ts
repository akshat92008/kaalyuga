import type { MeruQualityTier } from '@/engine/ue5GraphicsEngine';
import type { DemonSlayerVfxPalette } from './webglDemonSlayerVfx';

/**
 * Authoritative Kaliyuga: The Bleeding Crown visual identity palette.
 * Locked six-color core across characters, environments, VFX, and UI:
 * Obsidian, Ash, Blood Crimson, Antique Bronze, Bone White, Ember Orange.
 */
export const KALIYUGA_PALETTE = {
  obsidian: '#08070b',
  obsidianInk: '#0e090c',
  ashDeep: '#242129',
  ashStone: '#4b4752',
  ashDust: '#8b837b',
  bloodCrimson: '#9f1821',
  bloodBright: '#e62e38',
  antiqueBronze: '#c8963e',
  antiqueBronzeBright: '#e8bc66',
  boneWhite: '#f3ead8',
  boneHighlight: '#fff8ea',
  emberOrange: '#ff6a22',
  emberGold: '#ffb347',
} as const;

export const ELEMENT_SPECTRUM = {
  agni: {
    coreHex: 0xfff8e6,
    midHex: 0xffa832,
    edgeHex: 0xff4514,
    deepHex: 0x61100a,
    inkHex: 0x120605,
    css: '#ff6a22',
  },
  vayu: {
    coreHex: 0xf4fff9,
    midHex: 0x6ee7b7,
    edgeHex: 0x10b981,
    deepHex: 0x064e3b,
    inkHex: 0x05140e,
    css: '#34d399',
  },
  vajra: {
    coreHex: 0xffffff,
    midHex: 0xfde047,
    edgeHex: 0x6366f1,
    deepHex: 0x1e1b4b,
    inkHex: 0x09081a,
    css: '#fde047',
  },
  varuna: {
    coreHex: 0xf8feff,
    midHex: 0x67e8f9,
    edgeHex: 0x0284c7,
    deepHex: 0x0b2a57,
    inkHex: 0x061021,
    css: '#38bdf8',
  },
  guardian: {
    coreHex: 0xffe4b8,
    midHex: 0xff4438,
    edgeHex: 0xb51224,
    deepHex: 0x38060d,
    inkHex: 0x120507,
    css: '#e62e38',
  },
} as const;

export type SurfaceMaterialClass =
  | 'skin'
  | 'antique_bronze'
  | 'crimson_cloth'
  | 'obsidian_stone'
  | 'bone_horn'
  | 'dark_hair';

export interface SurfaceMaterialProfile {
  kind: SurfaceMaterialClass;
  tintHex: number;
  emissiveHex: number;
  emissiveIntensity: number;
  rimColorHex: number;
  rimStrength: number;
  rimPower: number;
  roughnessScalar: number;
}

export const MATERIAL_PROFILES: Record<SurfaceMaterialClass, SurfaceMaterialProfile> = {
  skin: {
    kind: 'skin',
    tintHex: 0xfff3e4,
    emissiveHex: 0x3b1f18,
    emissiveIntensity: 0.24,
    rimColorHex: 0xffb366,
    rimStrength: 0.62,
    rimPower: 2.4,
    roughnessScalar: 0.85,
  },
  antique_bronze: {
    kind: 'antique_bronze',
    tintHex: 0xf7deb0,
    emissiveHex: 0x422a12,
    emissiveIntensity: 0.28,
    rimColorHex: 0xffcf70,
    rimStrength: 0.92,
    rimPower: 1.75,
    roughnessScalar: 0.42,
  },
  crimson_cloth: {
    kind: 'crimson_cloth',
    tintHex: 0xf0c9cc,
    emissiveHex: 0x380c12,
    emissiveIntensity: 0.22,
    rimColorHex: 0xff6247,
    rimStrength: 0.66,
    rimPower: 2.3,
    roughnessScalar: 0.92,
  },
  obsidian_stone: {
    kind: 'obsidian_stone',
    tintHex: 0xd6d2dc,
    emissiveHex: 0x16141e,
    emissiveIntensity: 0.16,
    rimColorHex: 0xa69eb0,
    rimStrength: 0.54,
    rimPower: 2.0,
    roughnessScalar: 0.72,
  },
  bone_horn: {
    kind: 'bone_horn',
    tintHex: 0xfff6e6,
    emissiveHex: 0x2c2019,
    emissiveIntensity: 0.24,
    rimColorHex: 0xffe4bc,
    rimStrength: 0.82,
    rimPower: 1.9,
    roughnessScalar: 0.58,
  },
  dark_hair: {
    kind: 'dark_hair',
    tintHex: 0xded6dc,
    emissiveHex: 0x141016,
    emissiveIntensity: 0.14,
    rimColorHex: 0xffa857,
    rimStrength: 0.74,
    rimPower: 2.1,
    roughnessScalar: 0.68,
  },
};

export function classifyMeshMaterialClass(meshName: string): SurfaceMaterialClass {
  const lower = (meshName || '').toLowerCase();
  if (/hair|mane|beard|brow|scalp/.test(lower)) return 'dark_hair';
  if (/horn|ivory|tusk|skull|bone|teeth|fang/.test(lower)) return 'bone_horn';
  if (/armor|pauldrons|bracer|greave|belt|buckle|metal|gold|bronze|brass|blade|axe|trident|mace|shield/.test(lower)) {
    return 'antique_bronze';
  }
  if (/cloth|cape|robe|dhoti|loin|wrap|sash|skirt|banner/.test(lower)) return 'crimson_cloth';
  if (/stone|rock|slate|obsidian|pillar|drum/.test(lower)) return 'obsidian_stone';
  return 'skin';
}

export interface ChamberAtmosphereSpec {
  chamberId: number;
  ambientTintHex: number;
  ambientTintRgba: string;
  keyLightHex: number;
  rimAccentHex: number;
  smokeDensity: number;
  emberDensity: number;
  vignetteOpacity: number;
  corruptionWhisperThreshold: number;
}

export const ACT1_CHAMBER_ATMOSPHERES: Record<number, ChamberAtmosphereSpec> = {
  0: {
    chamberId: 0,
    ambientTintHex: 0x3b4860,
    ambientTintRgba: 'rgba(18, 22, 34, 0.22)',
    keyLightHex: 0xe6d6bc,
    rimAccentHex: 0xffb347,
    smokeDensity: 0.35,
    emberDensity: 0.25,
    vignetteOpacity: 0.36,
    corruptionWhisperThreshold: 2,
  },
  1: {
    chamberId: 1,
    ambientTintHex: 0x4b4440,
    ambientTintRgba: 'rgba(20, 17, 19, 0.16)',
    keyLightHex: 0xeddcc8,
    rimAccentHex: 0xff9e44,
    smokeDensity: 0.45,
    emberDensity: 0.4,
    vignetteOpacity: 0.34,
    corruptionWhisperThreshold: 2,
  },
  4: {
    chamberId: 4,
    ambientTintHex: 0x5c241d,
    ambientTintRgba: 'rgba(26, 10, 12, 0.20)',
    keyLightHex: 0xffcf99,
    rimAccentHex: 0xff3b22,
    smokeDensity: 0.65,
    emberDensity: 0.72,
    vignetteOpacity: 0.42,
    corruptionWhisperThreshold: 1,
  },
  8: {
    chamberId: 8,
    ambientTintHex: 0x451814,
    ambientTintRgba: 'rgba(22, 8, 9, 0.24)',
    keyLightHex: 0xffb478,
    rimAccentHex: 0xff281c,
    smokeDensity: 0.78,
    emberDensity: 0.85,
    vignetteOpacity: 0.46,
    corruptionWhisperThreshold: 1,
  },
};

export function resolveChamberAtmosphere(chamberIndexZeroBased: number): ChamberAtmosphereSpec {
  const oneBased = chamberIndexZeroBased < 0 ? 0 : chamberIndexZeroBased + 1;
  if (ACT1_CHAMBER_ATMOSPHERES[oneBased]) return ACT1_CHAMBER_ATMOSPHERES[oneBased];
  if (oneBased >= 5 && oneBased <= 7) {
    return {
      chamberId: oneBased,
      ambientTintHex: 0x423a46,
      ambientTintRgba: 'rgba(18, 16, 22, 0.18)',
      keyLightHex: 0xe6d3c4,
      rimAccentHex: 0xe68b3e,
      smokeDensity: 0.55,
      emberDensity: 0.5,
      vignetteOpacity: 0.38,
      corruptionWhisperThreshold: 2,
    };
  }
  return ACT1_CHAMBER_ATMOSPHERES[1];
}

export function resolveSpriteBakeSize(
  tier: MeruQualityTier,
  isSoftwareGl: boolean
): number {
  if (isSoftwareGl) return 320;
  if (tier === 'ultra') return 512;
  if (tier === 'high') return 448;
  return 352;
}

export function elementalPaletteToBounceHex(palette: DemonSlayerVfxPalette | string): number {
  switch (palette) {
    case 'water':
      return ELEMENT_SPECTRUM.varuna.edgeHex;
    case 'wind':
      return ELEMENT_SPECTRUM.vayu.edgeHex;
    case 'thunder':
      return ELEMENT_SPECTRUM.vajra.midHex;
    case 'blood':
      return ELEMENT_SPECTRUM.guardian.edgeHex;
    default:
      return ELEMENT_SPECTRUM.agni.edgeHex;
  }
}
