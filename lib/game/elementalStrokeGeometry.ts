export type ElementalStroke = 'water' | 'wind' | 'guardian';

export interface StrokeSample {
  x: number;
  y: number;
  width: number;
}

export function sampleElementalStroke(
  element: ElementalStroke,
  t: number,
  reach: number,
  lane: number,
  fromBlade = false,
): StrokeSample {
  const taper = Math.pow(Math.max(0, Math.sin(Math.PI * t)), 0.65);
  switch (element) {
    case 'water': {
      const tailLift = fromBlade ? Math.min(1, t * 3.4) : 1;
      const wave = Math.sin(t * Math.PI * 2.16 - 0.35) * reach * 0.16 * tailLift;
      const braid = Math.sin(t * Math.PI * 2.8 + lane * 1.6) * reach * 0.038;
      // Sleek tapering tail -> coiled body -> flared dragon-jaw crest -> snapping fang tip
      const dragonJaw = Math.exp(-Math.pow((t - 0.78) * 7.2, 2));
      const snoutTaper = t > 0.84 ? Math.max(0.06, 1 - (t - 0.84) / 0.16) : 1;
      const bodyWidth = Math.min(46, reach * 0.16);
      return {
        x: reach * (t - lane * 0.045 * tailLift),
        y: wave + (braid - lane * 5) * tailLift + (t * t * reach) * 0.035,
        width: (lane === 0 ? bodyWidth * taper * snoutTaper + 34 * dragonJaw : 14 * taper * snoutTaper) + 2,
      };
    }
    case 'wind': {
      const isOuterShear = lane === 1;
      const angle = (isOuterShear ? -1.10 : -1.19) + (isOuterShear ? 2.18 : 2.33) * t;
      const join = fromBlade ? Math.min(1, t / 0.46) : 1;
      const radius = reach * ((isOuterShear ? 0.38 : 0.31) + join * (2 - join) * (0.56 + 0.12 * t));
      return {
        x: Math.cos(angle) * radius,
        y: Math.sin(angle) * radius * 0.83,
        width: Math.min(isOuterShear ? 54 : 84, reach * (isOuterShear ? 0.24 : 0.37)) * taper + 1.5,
      };
    }
    case 'guardian': {
      const angle = -1.02 + t * 2.12;
      const followThrough = 0.60 + 0.48 * Math.sin(t * Math.PI * 0.69);
      return {
        x: Math.cos(angle) * reach * followThrough * (1 - lane * 0.17),
        y: Math.sin(angle) * reach * followThrough * 0.86,
        width: (lane === 0 ? 83 : 29) * taper + 2,
      };
    }
  }
}
