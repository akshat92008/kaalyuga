// u follows the stroke, v crosses the stroke from its inner to its outer edge.
export const ELEMENTAL_CREST_GLSL = /* glsl */ `
  float brushBand(float v, float line, float width) {
    return 1.0 - smoothstep(width * 0.52, width, abs(v - line));
  }

  // The mesh fixes the sweep path. Shading moves the leading edge and thins the
  // wake without tearing the stroke's silhouette into separate shapes.
  vec4 paintOpenStrike(float u, float v) {
    float head = mix(0.36 + 0.75 * smoothstep(0.0, 0.33, uLife), 1.20, uLiveBladeTrail);
    float localAge = max(0.0, uLife - u * 0.24);
    float life = (1.0 - smoothstep(0.40, 0.84, localAge))
      * (1.0 - smoothstep(head - 0.16, head, u));
    float tipTaper = mix(1.0 - smoothstep(0.91, 1.0, u), 1.0 - smoothstep(0.986, 1.0, u), uLiveBladeTrail);
    float taper = smoothstep(0.0, mix(0.12, 0.27, uLiveBladeTrail), u) * tipTaper;
    float flow = u * 7.2 - uLife * 3.4 - uTime * uLiveBladeTrail * 2.8;
    float grain = noise2(vec2(flow, v * 4.4));
    float fine = noise2(vec2(flow * 2.4, v * 7.5));
    float isWater = step(0.5, uMode) * (1.0 - step(1.5, uMode));
    float isThunder = step(1.5, uMode) * (1.0 - step(2.5, uMode));
    float isWind = step(2.5, uMode);
    float isFire = 1.0 - step(0.5, uMode);
    float waterLace = isWater * (fine - 0.5) * 0.08;
    float scallop = sin(flow * 5.1 - v * 5.6 + grain * 3.0);
    float flameTongues = isFire * (0.12 * scallop + 0.07 * (fine - 0.5));
    float lightningSteps = isThunder * (abs(fract(u * 11.0 + floor(uLife * 5.0) * 0.37) - 0.5) - 0.25) * 0.22;
    float outer = 0.87 + (grain - 0.5) * 0.09 + waterLace + flameTongues + lightningSteps;
    float inner = 0.13 + (grain - 0.5) * 0.14 + 0.22 * smoothstep(0.18, 0.76, localAge)
      + isWind * 0.15 + isThunder * 0.08;
    float body = smoothstep(inner - 0.018, inner + 0.042, v)
      * (1.0 - smoothstep(outer - 0.01, outer + 0.032, v));
    float lip = brushBand(v, outer - 0.082, 0.095 - 0.038 * isThunder);
    float foam = isWater * brushBand(v, outer - 0.14 + waterLace, 0.068)
      * smoothstep(0.28, 0.56, fine);
    float fold = brushBand(v, 0.57 + 0.09 * sin(flow * 2.1 + grain), 0.085);
    float hotEdge = lip * (0.45 + 0.55 * smoothstep(0.28, 0.83, u))
      * (1.0 - smoothstep(0.24, 0.85, localAge));
    float bandQuant = smoothstep(0.22, 0.36, v) * 0.45 + smoothstep(0.56, 0.68, v) * 0.55;
    vec3 ink = mix(uDeepColor, uEdgeColor, bandQuant);
    float veins = brushBand(v, 0.51 + 0.16 * scallop + lightningSteps, 0.046)
      * smoothstep(0.36, 0.62, fine) * (0.78 * isFire + 0.74 * isThunder);
    vec3 col = mix(ink, uMidColor, clamp(lip * 0.78 + fold * fine * 0.46 + veins, 0.0, 1.0));
    col = mix(col, uCoreColor, clamp(hotEdge * 0.84 + foam * 0.72 + veins * 0.45, 0.0, 1.0));
    float cuttingHead = brushBand(v, 0.91, 0.064) * smoothstep(0.72, 0.985, u) * uLiveBladeTrail;
    col = mix(col, uCoreColor, cuttingHead * 0.90);
    float outerContour = brushBand(v, outer + 0.012, 0.044) * (1.0 - cuttingHead);
    float innerContour = brushBand(v, inner - 0.01, 0.040) * (1.0 - hotEdge);
    float sumiBorder = clamp(outerContour + innerContour * 0.88, 0.0, 1.0) * uInkBorder;
    col = mix(col, uInkColor, sumiBorder * 0.97);
    float bodyMask = max(max(body, cuttingHead), sumiBorder * 0.92);
    float alpha = life * taper * bodyMask * uOpacity
      * mix(1.0, 0.56 + 0.38 * lip + 0.06 * fine, isWind);
    return vec4(col * alpha, alpha);
  }

  vec4 paintElementalCrest(float u, float v) {
    float head = smoothstep(-0.10, 0.33, uLife) * 1.20;
    float reveal = 1.0 - smoothstep(head - 0.10, head, u);
    float flow = u * 8.0 - uLife * 4.0;
    float broad = noise2(vec2(flow, 2.0 + v * 2.2));
    float grain = noise2(vec2(flow * 3.5, v * 11.0));
    float curl = sin(flow * 2.4 + broad * 2.0);
    float wear = 1.0 - smoothstep(0.57, 1.0, uLife);
    float tail = smoothstep(0.0, 0.13, u);
    float cuts = smoothstep(-0.10, 0.16, u + 0.28 * grain - 1.14 * uLife + 0.42);

    float outer = 0.83 + 0.08 * curl + (grain - 0.5) * 0.032;
    float inner = 0.12 + 0.09 * broad;
    vec3 col = uDeepColor;
    if (uCrestStyle < 1.5) {
      // Sculpted Ukiyo-e Hokusai woodblock waves with ink outer rim + clawed seafoam teeth
      float muzzle = 1.0 - smoothstep(0.79, 0.98, u);
      outer = mix(outer, 0.79 + 0.11 * sin(u * 35.0), 1.0 - muzzle);
      float rollPhase = u * 23.0 - uLife * 19.0;
      float spindrift = smoothstep(0.24, 0.77, sin(rollPhase + grain * 2.7) * 0.42 + broad * 0.8);
      float foamClaws = smoothstep(0.28, 0.76, grain * 0.62 + curl * 0.27 + 0.22);
      float foam = brushBand(v, outer - 0.065, 0.060 + 0.075 * foamClaws) * (0.30 + foamClaws * 0.70);
      float fold = brushBand(v, 0.40 + 0.16 * curl, 0.032 + 0.048 * broad);
      float facet = smoothstep(0.18, 0.78, v + (broad - 0.5) * 0.24);
      float celBand1 = smoothstep(0.28, 0.32, facet);
      float celBand2 = smoothstep(0.64, 0.68, facet);
      col = mix(uDeepColor, uEdgeColor * 1.12, celBand1);
      col = mix(col, uMidColor * 1.05, clamp(celBand2 * 0.68 + fold * 0.66, 0.0, 1.0));
      col = mix(col, uInkColor, brushBand(v, outer - 0.17, 0.038) * 0.92);
      float innerFoam = brushBand(v, outer - 0.18 - 0.08 * sin(rollPhase), 0.044 + 0.036 * broad);
      col = mix(col, uCoreColor * 1.16, max(foam * (0.48 + spindrift * 0.52), innerFoam * spindrift * 0.85));
      float outerInk = brushBand(v, outer + 0.012, 0.050);
      float innerInk = brushBand(v, inner, 0.044);
      col = mix(col, uInkColor, clamp(outerInk + innerInk * 0.78, 0.0, 1.0) * 0.97);
    } else if (uCrestStyle < 2.5) {
      // Vayu: Sanemi triple-layered jade & silver wind-shear with crisp Sumi-e ink streaks
      outer = 0.89 + (broad - 0.5) * 0.07;
      inner = 0.16 + 0.09 * curl + 0.14 * broad + 0.11 * uLife;
      float razorEdge = brushBand(v, outer - 0.06, 0.092);
      float windBand = smoothstep(inner, outer, v);
      float celTier1 = smoothstep(0.30, 0.34, windBand + (grain - 0.5) * 0.12);
      float celTier2 = smoothstep(0.64, 0.68, windBand + (broad - 0.5) * 0.10);
      col = mix(uDeepColor, uEdgeColor * 1.18, celTier1);
      col = mix(col, uMidColor * 1.16, clamp(celTier2 * 0.74 + razorEdge * 0.48, 0.0, 1.0));
      float pressure = exp(-abs(u - head + 0.14) * 7.5);
      col = mix(col, uCoreColor * 1.22, razorEdge * (0.38 + 0.46 * pressure));
      // Crisp black Sumi-e ink tear-streaks slicing through the wind crescent
      float inkTear = smoothstep(0.56, 0.64, grain * 0.65 + (1.0 - windBand) * 0.45) * brushBand(v, 0.46 + 0.14 * curl, 0.074);
      float outerInk = brushBand(v, outer + 0.012, 0.052);
      float innerInk = brushBand(v, inner, 0.044);
      col = mix(col, uInkColor, clamp(inkTear * 0.94 + outerInk * 0.96 + innerInk * 0.85, 0.0, 1.0));
      float sheet = smoothstep(inner - 0.018, inner + 0.042, v) * (1.0 - smoothstep(outer - 0.01, outer + 0.032, v));
      float breath = 1.0 - smoothstep(0.36, 0.96, uLife);
      float alpha = max(sheet, outerInk * 0.92) * reveal * tail * breath * uOpacity;
      return vec4(col * alpha, alpha);
    } else {
      // A translucent spectral blade with a fractured inner edge.
      inner = 0.28 + 0.18 * broad;
      outer = 0.89 + (grain - 0.5) * 0.07;
      float spine = brushBand(v, outer - 0.075, 0.068);
      float veins = brushBand(v, 0.61 + curl * 0.12, 0.032) * smoothstep(0.30, 0.58, grain);
      col = mix(col, uEdgeColor * 1.28, smoothstep(0.36, 0.72, v));
      col = mix(col, uMidColor, veins);
      col = mix(col, uCoreColor, spine);
    }
    float coverage = smoothstep(inner - 0.025, inner + 0.038, v)
      * (1.0 - smoothstep(outer - 0.012, outer + 0.032, v));
    float alpha = coverage * reveal * tail * cuts * wear * uOpacity;
    return vec4(col * alpha, alpha);
  }
`;
