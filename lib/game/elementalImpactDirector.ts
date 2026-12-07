/**
 * Phase 1: one restrained heavy-release composition per elemental identity.
 * All geometry stays around the weapon strike point, never an unrelated fullscreen burst.
 * Uses the existing pooled WebGL effect renderer instead of creating another canvas.
 */
import type { WebglDemonSlayerVfxOverlay, DemonSlayerVfxPalette } from './webglDemonSlayerVfx';

import type { ArenaBladeSample } from './bladeTrailSampler';

export type HeavyElement = 'agni' | 'varuna' | 'vayu' | 'vajra' | 'guardian';

type HeavyEffectMethod =
  | 'spawnAgniCrescent'
  | 'spawnWaterDragon'
  | 'spawnWindGaleSweep'
  | 'spawnThunderZigzag'
  | 'spawnSlashRibbon'
  | 'spawnSparkBurst';

export type HeavyEffectSink = Pick<WebglDemonSlayerVfxOverlay, HeavyEffectMethod>;

export interface HeavyReleaseInput {
  x: number;
  y: number;
  angle: number;
  radius: number;
  energyOrbs?: number;
  element: HeavyElement;
  blade?: Pick<ArenaBladeSample, 'rootX' | 'rootY' | 'tipX' | 'tipY'>;
  useBladeFlame?: boolean;
}

export interface HeavyReleaseProfile {
  element: HeavyElement;
  palette: DemonSlayerVfxPalette;
  radius: number;
  reach: number;
  sparks: number;
  duration: number;
}

function clamp(value: number, low: number, high: number): number {
  return Number.isFinite(value) ? Math.min(high, Math.max(low, value)) : low;
}

export function heavyElementFromStance(
  stance: string,
  guardianActive = false
): HeavyElement {
  if (guardianActive) return 'guardian';
  if (stance === 'pillar') return 'vayu';
  if (stance === 'thrust') return 'vajra';
  if (stance === 'water' || stance === 'varuna') return 'varuna';
  return 'agni';
}

export function resolveHeavyReleaseProfile(input: HeavyReleaseInput): HeavyReleaseProfile {
  const orbBoost = clamp(input.energyOrbs ?? 0, 0, 4);
  const radius = clamp(input.radius, 155, 295) + orbBoost * 14;
  const palette: Record<HeavyElement, DemonSlayerVfxPalette> = {
    agni: 'hinokami',
    varuna: 'water',
    vayu: 'wind',
    vajra: 'thunder',
    guardian: 'blood',
  };
  return {
    element: input.element,
    palette: palette[input.element],
    radius,
    reach: radius * (input.element === 'vajra' ? 1.82 : 1.28),
    sparks: Math.round(clamp(18 + orbBoost * 3, 18, 30)),
    duration: input.element === 'guardian' ? 0.78 : 0.68,
  };
}

/**
 * Full-frame Ufotable heavy elemental release per element:
 * Hinokami fire cyclone, Hokusai clawed-seafoam tidal surge, razor emerald vacuum gale,
 * blazing forked plasma thunderbolt, and crimson guardian sweep.
 */
export function spawnHeavyElementalRelease(
  fx: HeavyEffectSink | null | undefined,
  input: HeavyReleaseInput
): HeavyReleaseProfile {
  const profile = resolveHeavyReleaseProfile(input);
  if (!fx) return profile;

  const x = Number.isFinite(input.x) ? input.x : 0;
  const y = Number.isFinite(input.y) ? input.y : 0;
  const angle = Number.isFinite(input.angle) ? input.angle : 0;
  const { radius, reach, palette, duration } = profile;
  const blade = input.blade;
  const launchX = blade ? x + clamp(blade.tipX - x, -76, 76) : x;
  const launchY = blade ? y + clamp(blade.tipY - y, -96, 38) : y - 19;
  const pivotX = blade ? x + clamp(blade.rootX - x, -32, 32) * 0.62 : x;
  const pivotY = blade ? y - 18 + clamp(blade.rootY - (y - 18), -38, 38) * 0.62 : y - 18;
  switch (input.element) {
    case 'agni':
      fx.spawnAgniCrescent({
        x: pivotX, y: pivotY, angle, radius: clamp(radius * 0.69, 128, 187),
        duration: 0.50, fromBlade: Boolean(blade),
        bladeStroke: input.useBladeFlame && blade ? blade : undefined,
      });
      break;
    case 'varuna':
      fx.spawnWaterDragon({
        x: launchX, y: launchY, angle, radius: radius * 0.77, duration: 0.64, fromBlade: Boolean(blade),
      });
      break;
    case 'vayu':
      fx.spawnWindGaleSweep({
        x: pivotX, y: pivotY, angle, radius: radius * 0.92, duration: 0.60, fromBlade: Boolean(blade),
      });
      break;
    case 'vajra': {
      const boltReach = clamp(reach, 158, 315);
      fx.spawnThunderZigzag({
        x1: blade ? launchX : x - Math.cos(angle) * 25,
        y1: blade ? launchY : y - 22 - Math.sin(angle) * 15,
        x2: x + Math.cos(angle) * boltReach,
        y2: y - 22 + Math.sin(angle) * boltReach * 0.78,
        width: 13, duration: 0.37, palette, focused: true, withFloorRing: true,
      });
      break;
    }
    case 'guardian':
      fx.spawnSlashRibbon({
        x, y: y - 34, angle, radius: clamp(radius, 155, 215), spinRate: 0.65,
        palette, duration, tiltX: 0.42, spectralGuardian: true,
      });
      fx.spawnSparkBurst({
        x: x + Math.cos(angle) * 38, y: y - 30 + Math.sin(angle) * 22,
        count: profile.sparks, speed: 340, palette,
      });
      break;
  }
  return profile;
}
