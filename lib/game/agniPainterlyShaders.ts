// The same UV convention is used for the swept weapon path and the cast:
// u runs along the stroke, v=1 is its cutting edge.
export const AGNI_PAINTERLY_GLSL = /* glsl */ `
  vec4 paintAgniBladeWake(float u, float v, vec4 brush) {
    // The hot spine follows the cutting head. The red film and detached
    // cinders live in its wake and erode from the oldest pose forward.
    float age = max(0.0, uTime - uDivineInkStart);
    float flowing = u * 8.4 - age * 2.5 + v * 0.65;
    float fold = sin(flowing * 3.14) * 0.5 + 0.5;
    float grain = noise2(vec2(u * 20.0 - age * 3.0, v * 9.0));
    float tail = smoothstep(0.025, 0.32, u);
    float head = smoothstep(0.82, 0.99, u);
    float breakup = smoothstep(uLife * 0.68 - 0.16, uLife * 0.68 + 0.14,
      u * 0.52 + grain * 0.32);
    float life = tail * breakup * (1.0 - smoothstep(0.28, 0.98, uLife)) * uOpacity;

    float lowerEdge = mix(0.22 + fold * 0.17, 0.77, head);
    float upperEdge = mix(0.79 + fold * 0.16, 1.01, head);
    float innerEdge = mix(lowerEdge, upperEdge, 0.48 + grain * 0.16);
    float body = smoothstep(lowerEdge - 0.016, lowerEdge + 0.008, v)
      * (1.0 - smoothstep(upperEdge - 0.012, upperEdge + 0.014, v));
    float ink = smoothstep(lowerEdge - 0.062, lowerEdge + 0.002, v)
      * (1.0 - smoothstep(upperEdge + 0.004, upperEdge + 0.042, v));
    float crest = 1.0 - smoothstep(0.010, 0.052, abs(v - innerEdge));
    float bladeEdge = (1.0 - smoothstep(0.010, 0.058, abs(v - mix(innerEdge, 0.98, head)))) * head;
    float drawn = brush.a * tail * (1.0 - head) * body * (0.72 + grain * 0.22);
    float alpha = max(max(body * 0.88, ink * 0.82), max(drawn * 0.72, bladeEdge)) * life;

    vec3 inkColor = vec3(0.045, 0.015, 0.025);
    vec3 red = vec3(0.92, 0.11, 0.04);
    vec3 gold = vec3(1.0, 0.72, 0.14);
    vec3 ivory = vec3(1.0, 0.97, 0.78);
    vec3 flame = mix(inkColor, red, smoothstep(0.22, 0.36, body));
    flame = mix(flame, gold, body * smoothstep(0.42, 0.62, v + grain * 0.22));
    flame = mix(flame, ivory, clamp(max(crest * 0.95, bladeEdge * 1.1), 0.0, 1.0));
    flame = mix(flame, mix(red, brush.rgb, 0.45), drawn * 0.45);
    return vec4(flame * alpha, alpha);
  }

  vec4 paintAgni(float u, float v) {
    float taper = smoothstep(0.0, 0.15, u) * (1.0 - smoothstep(0.84, 1.0, u));
    float drift = uLife * 0.52;
    float broad = noise2(vec2(u * 7.0 - drift, v * 4.0));
    float grain = noise2(vec2(u * 24.0 - drift * 2.5, v * 9.0));
    float wearGate = smoothstep(0.34, 0.96, uLife) * 0.84;
    float wear = smoothstep(wearGate - 0.22, wearGate + 0.09,
      0.26 + u * 0.39 + broad * 0.37);
    float life = (1.0 - smoothstep(0.55, 1.0, uLife)) * wear * taper * uOpacity;
    float edge = 0.78 + 0.095 * sin(u * 25.16 - uLife * 13.26 - v * 4.6 + broad * 1.65);

    if (uAgniPass > 2.5) {
      float distanceToEdge = abs(v - edge);
      float filament = 1.0 - smoothstep(0.016, 0.065, distanceToEdge);
      float shoulder = 1.0 - smoothstep(0.035, 0.115, distanceToEdge);
      float peak = 1.0 - smoothstep(0.30, 0.85, uLife);
      float alpha = (filament * 0.76 + shoulder * 0.24) * life * (0.25 + 0.75 * peak);
      vec3 color = mix(uMidColor, uCoreColor * 1.35, filament);
      return vec4(color * alpha, alpha);
    }

    if (uAgniPass > 1.5) {
      float spread = 1.0 - clamp(abs(v - 0.71) / 0.5, 0.0, 1.0);
      float border = smoothstep(0.0, 0.16, v) * (1.0 - smoothstep(0.87, 1.0, v));
      float alpha = spread * spread * life * border * 0.48;
      return vec4(uEdgeColor * alpha, alpha);
    }

    vec2 warped = vec2(u * uUvRepeat - drift * 0.62 + (broad - 0.5) * 0.14,
      clamp(1.06 - v + (broad - 0.5) * 0.17 + (grain - 0.5) * 0.09, 0.0, 1.0));
    vec4 brush = vec4(1.0, broad, 0.0, smoothstep(0.14, 0.43, v));
    if (uUseAtlas > 0.5) brush = texture2D(uAtlasTex, warped);
    // Broad vermilion mass, overlapping hooked tongues, and a hot inner fold.
    // The atlas adds grain while the connected silhouette is drawn here.
    float stream = u * 7.4 - uLife * 3.9;
    float curl = sin(stream * 3.4 - v * 6.2 + broad * 1.65);
    float lower = 0.12 + broad * 0.08 + 0.036 * curl;
    float upper = 0.74 + 0.18 * curl + (grain - 0.5) * 0.08;
    float coat = smoothstep(lower - 0.024, lower + 0.038, v)
      * (1.0 - smoothstep(upper - 0.012, upper + 0.034, v));
    float tongue = smoothstep(0.26, 0.56, brush.a + curl * 0.15);
    float drawnTongue = tongue * smoothstep(0.54, 0.72, v) * (1.0 - smoothstep(0.89, 0.98, v));
    float alpha = max(coat * (0.90 + tongue * 0.10), drawnTongue * 0.76) * life;
    float foldedLine = 0.48 + curl * 0.11 + (broad - 0.5) * 0.12;
    float hotFold = 1.0 - smoothstep(0.014, 0.095, abs(v - foldedLine));
    hotFold *= smoothstep(0.24, 0.54, brush.g * 0.55 + broad * 0.65);
    float soot = smoothstep(0.54, 0.72, broad + grain * 0.12)
      * smoothstep(0.02, 0.14, v) * (1.0 - smoothstep(0.35, 0.52, v))
      * taper * uOpacity * smoothstep(0.22, 0.54, uLife)
      * (1.0 - smoothstep(0.62, 1.0, uLife));
    float edgeBand = smoothstep(0.18, 0.30, v + brush.g * 0.16);
    vec3 flame = mix(uDeepColor, uEdgeColor * 1.28, edgeBand);
    flame = mix(flame, uMidColor * 1.44, smoothstep(0.26, 0.46, hotFold));
    flame = mix(flame, uCoreColor, hotFold * hotFold * 0.85);
    return vec4(flame * alpha + vec3(0.09, 0.045, 0.039) * soot * (1.0 - alpha),
      alpha + soot * (1.0 - alpha));
  }
`;
