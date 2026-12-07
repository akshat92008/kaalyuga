// Procedural Web Audio API synthesizer for Kaalyuga: The Bleeding Crown
import {
  FoleyMaterialKind,
  computeMaterialFoleySpec,
  computeSpatialAudioPanAndGain,
} from './particleAndAudioEngine';
import { isAudioEventOnCooldown } from './audioCooldown';

class SoundEngine {
  private ctx: AudioContext | null = null;
  private swingBuffers: { light: AudioBuffer | null; heavy: AudioBuffer | null } = {
    light: null,
    heavy: null,
  };
  public muted: boolean = false;
  public musicEnabled: boolean = true;
  private musicTimer: number | null = null;

  private getContext(): AudioContext | null {
    if (this.muted || typeof window === 'undefined') return null;
    if (!this.ctx) {
      const AudioCtx = window.AudioContext || (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
      if (AudioCtx) {
        this.ctx = new AudioCtx();
      }
    }
    if (this.ctx && this.ctx.state === 'suspended') {
      this.ctx.resume().catch(() => {});
    }
    return this.ctx;
  }

  private getSwingBuffer(ctx: AudioContext, weight: 'light' | 'heavy'): AudioBuffer {
    const cached = this.swingBuffers[weight];
    if (cached && cached.sampleRate === ctx.sampleRate) {
      return cached;
    }
    const bufferSize = Math.floor(ctx.sampleRate * (weight === 'heavy' ? 0.24 : 0.12));
    const buffer = ctx.createBuffer(1, bufferSize, ctx.sampleRate);
    const data = buffer.getChannelData(0);
    for (let i = 0; i < bufferSize; i++) {
      data[i] = (Math.random() * 2 - 1) * Math.sin((i / bufferSize) * Math.PI);
    }
    this.swingBuffers[weight] = buffer;
    return buffer;
  }

  public setMuted(mute: boolean) {
    this.muted = mute;
    if (mute) {
      this.stopMusic();
    } else if (this.musicEnabled) {
      this.startMusic();
    }
  }

  public playSwing(weight: 'light' | 'heavy' = 'light', stance?: 'smash' | 'pillar' | 'thrust') {
    this.playWavSfx(
      weight === 'heavy'
        ? SoundEngine.SFX_FILES.axeHeavySwing
        : SoundEngine.SFX_FILES.slashFast,
      weight === 'heavy' ? 0.42 : 0.32,
      weight === 'heavy' ? 0.94 : 1.05
    );
    if (stance === 'pillar') {
      this.playWavSfx(SoundEngine.SFX_FILES.windBreathing, weight === 'heavy' ? 0.28 : 0.16, 1.06);
    } else if (stance === 'thrust') {
      this.playWavSfx(SoundEngine.SFX_FILES.waterElemental, weight === 'heavy' ? 0.26 : 0.15, 1.04);
    } else if (weight === 'heavy' && stance === 'smash') {
      this.playWavSfx(SoundEngine.SFX_FILES.fireSunBreathing, 0.26, 1.0);
    }
    const ctx = this.getContext();
    if (!ctx) return;
    const now = ctx.currentTime;
    const pitchVar = 0.92 + Math.random() * 0.16;

    // Reuse cached noise buffer for staff air whoosh (avoids per-swing Float32Array allocation)
    const buffer = this.getSwingBuffer(ctx, weight);
    const noise = ctx.createBufferSource();
    noise.buffer = buffer;

    const filter = ctx.createBiquadFilter();
    filter.type = 'bandpass';
    filter.frequency.setValueAtTime((weight === 'heavy' ? 320 : 540) * pitchVar, now);
    filter.frequency.exponentialRampToValueAtTime((weight === 'heavy' ? 140 : 220) * pitchVar, now + (weight === 'heavy' ? 0.22 : 0.11));
    filter.Q.value = 2.2;

    const gain = ctx.createGain();
    gain.gain.setValueAtTime(weight === 'heavy' ? 0.22 : 0.12, now);
    gain.gain.exponentialRampToValueAtTime(0.001, now + (weight === 'heavy' ? 0.24 : 0.12));

    noise.connect(filter);
    filter.connect(gain);
    gain.connect(ctx.destination);
    noise.onended = () => {
      noise.disconnect();
      filter.disconnect();
      gain.disconnect();
    };
    noise.start(now);
  }

  public playBreathingStyle(
    style: 'hinokami' | 'sun' | 'water' | 'wind' | 'thunder' | 'bronze' | 'crimson' | 'blood'
  ) {
    if (style === 'thunder') {
      this.playWavSfx(SoundEngine.SFX_FILES.lightningStrike, 0.36, 1.04);
    } else if (style === 'wind') {
      this.playWavSfx(SoundEngine.SFX_FILES.windBreathing, 0.34, 1.02);
    } else if (style === 'water') {
      this.playWavSfx(SoundEngine.SFX_FILES.waterElemental, 0.34, 1.02);
    } else if (style === 'bronze') {
      this.playWavSfx(SoundEngine.SFX_FILES.bronzeArmorHit, 0.36, 0.96);
    } else {
      this.playWavSfx(SoundEngine.SFX_FILES.fireSunBreathing, 0.34, style === 'sun' ? 1.04 : 0.98);
    }
  }

  public playHit(type: 'light' | 'heavy' | 'crit' | 'execute' = 'light') {
    if (type === 'execute') {
      this.playWavSfx(SoundEngine.SFX_FILES.weaponClash, 0.48, 0.96);
      this.playWavSfx(SoundEngine.SFX_FILES.supernaturalBurst, 0.38, 0.94);
    } else if (type === 'heavy') {
      this.playWavSfx(SoundEngine.SFX_FILES.weaponSmash, 0.44, 0.96);
      this.playWavSfx(SoundEngine.SFX_FILES.kaalyugaHit, 0.32, 0.92);
    } else if (type === 'crit') {
      this.playWavSfx(SoundEngine.SFX_FILES.heavyIronHit, 0.40, 1.04);
      this.playWavSfx(SoundEngine.SFX_FILES.kaalyugaHit, 0.30, 1.06);
    } else {
      this.playWavSfx(SoundEngine.SFX_FILES.kaalyugaHit, 0.32, 1.02);
      this.playWavSfx(SoundEngine.SFX_FILES.bloodImpact, 0.22, 1.05);
    }
    const ctx = this.getContext();
    if (!ctx) return;
    const now = ctx.currentTime;
    const pitchVar = 0.93 + Math.random() * 0.14;

    const osc = ctx.createOscillator();
    const gain = ctx.createGain();
    osc.type = type === 'light' ? 'triangle' : 'sawtooth';

    const startFreq = type === 'execute' ? 190 : type === 'heavy' ? 150 : type === 'crit' ? 240 : 125;
    const dur = type === 'execute' ? 0.38 : type === 'heavy' ? 0.26 : 0.12;

    osc.frequency.setValueAtTime(startFreq * pitchVar, now);
    osc.frequency.exponentialRampToValueAtTime(32, now + dur);

    gain.gain.setValueAtTime(type === 'light' ? 0.16 : 0.28, now);
    gain.gain.exponentialRampToValueAtTime(0.001, now + dur);

    osc.connect(gain);
    gain.connect(ctx.destination);
    osc.start(now);
    osc.stop(now + dur);

    if (type !== 'light') {
      // Deep 45Hz-68Hz Sub-Bass Seismic Rumble for Heavy Parashu Slams & Executions
      const subBass = ctx.createOscillator();
      const subGain = ctx.createGain();
      subBass.type = 'sine';
      const subDur = type === 'execute' ? 0.48 : 0.34;
      subBass.frequency.setValueAtTime(type === 'execute' ? 68 : 58, now);
      subBass.frequency.exponentialRampToValueAtTime(28, now + subDur);
      subGain.gain.setValueAtTime(type === 'execute' ? 0.38 : 0.28, now);
      subGain.gain.exponentialRampToValueAtTime(0.001, now + subDur);
      subBass.connect(subGain);
      subGain.connect(ctx.destination);
      subBass.start(now);
      subBass.stop(now + subDur);

      // Metallic bronze-iron ring overtone for Bloodforged Parashu Axe
      const ring = ctx.createOscillator();
      const ringGain = ctx.createGain();
      ring.type = 'sine';
      ring.frequency.setValueAtTime((type === 'execute' ? 580 : 440) * pitchVar, now);
      ring.frequency.exponentialRampToValueAtTime(220, now + dur * 1.2);
      ringGain.gain.setValueAtTime(0.12, now);
      ringGain.gain.exponentialRampToValueAtTime(0.001, now + dur * 1.2);
      ring.connect(ringGain);
      ringGain.connect(ctx.destination);
      ring.start(now);
      ring.stop(now + dur * 1.2);
    }
  }

  public playSpell(spell: 'immobilize' | 'parry' | 'clones' | 'gourd' | 'dodge' | 'transform') {
    if (spell === 'dodge') {
      this.playWavSfx(SoundEngine.SFX_FILES.dashFast, 0.32, 1.06);
    } else if (spell === 'parry') {
      this.playWavSfx(SoundEngine.SFX_FILES.parryPerfect, 0.44, 1.0);
    } else if (spell === 'immobilize') {
      this.playWavSfx(SoundEngine.SFX_FILES.sacredBell, 0.36, 1.02);
    } else if (spell === 'gourd') {
      this.playWavSfx(SoundEngine.SFX_FILES.boonChime, 0.38, 1.0);
    } else if (spell === 'clones') {
      this.playWavSfx(SoundEngine.SFX_FILES.waterElemental, 0.34, 1.08);
    } else if (spell === 'transform') {
      this.playWavSfx(SoundEngine.SFX_FILES.supernaturalBurst, 0.44, 0.96);
      this.playWavSfx(SoundEngine.SFX_FILES.ominousDrums, 0.32, 0.94);
    }
    const ctx = this.getContext();
    if (!ctx) return;
    const now = ctx.currentTime;

    if (spell === 'immobilize') {
      // Golden singing bowl chord (定身术)
      [528, 792, 1056].forEach((freq, idx) => {
        const osc = ctx.createOscillator();
        const gain = ctx.createGain();
        osc.type = 'sine';
        osc.frequency.setValueAtTime(freq, now + idx * 0.03);
        gain.gain.setValueAtTime(0.11 / (idx + 1), now + idx * 0.03);
        gain.gain.exponentialRampToValueAtTime(0.001, now + 0.55);
        osc.connect(gain);
        gain.connect(ctx.destination);
        osc.start(now + idx * 0.03);
        osc.stop(now + 0.56);
      });
    } else if (spell === 'parry') {
      // Rock Solid (铜头铁臂) bronze gong impact
      [220, 330, 660].forEach((freq, idx) => {
        const osc = ctx.createOscillator();
        const gain = ctx.createGain();
        osc.type = idx === 0 ? 'triangle' : 'sine';
        osc.frequency.setValueAtTime(freq, now);
        osc.frequency.exponentialRampToValueAtTime(freq * 0.85, now + 0.45);
        gain.gain.setValueAtTime(0.16 / (idx + 1), now);
        gain.gain.exponentialRampToValueAtTime(0.001, now + 0.45);
        osc.connect(gain);
        gain.connect(ctx.destination);
        osc.start(now);
        osc.stop(now + 0.46);
      });
    } else if (spell === 'clones') {
      // A Pluck of Many (身外身法) ascending pentatonic harp
      [293.66, 329.63, 392.0, 440.0, 587.33].forEach((freq, idx) => {
        const osc = ctx.createOscillator();
        const gain = ctx.createGain();
        osc.type = 'triangle';
        osc.frequency.setValueAtTime(freq, now + idx * 0.045);
        gain.gain.setValueAtTime(0.11, now + idx * 0.045);
        gain.gain.exponentialRampToValueAtTime(0.001, now + idx * 0.045 + 0.32);
        osc.connect(gain);
        gain.connect(ctx.destination);
        osc.start(now + idx * 0.045);
        osc.stop(now + idx * 0.045 + 0.34);
      });
    } else if (spell === 'gourd') {
      // Healing Gourd (九转紫金葫) warm harmonic chime
      [392, 587.33, 784].forEach((freq, idx) => {
        const osc = ctx.createOscillator();
        const gain = ctx.createGain();
        osc.type = 'sine';
        osc.frequency.setValueAtTime(freq, now + idx * 0.06);
        gain.gain.setValueAtTime(0.1, now + idx * 0.06);
        gain.gain.exponentialRampToValueAtTime(0.001, now + 0.45);
        osc.connect(gain);
        gain.connect(ctx.destination);
        osc.start(now + idx * 0.06);
        osc.stop(now + 0.46);
      });
    } else if (spell === 'dodge') {
      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      osc.type = 'sine';
      osc.frequency.setValueAtTime(360, now);
      osc.frequency.exponentialRampToValueAtTime(720, now + 0.14);
      gain.gain.setValueAtTime(0.11, now);
      gain.gain.exponentialRampToValueAtTime(0.001, now + 0.15);
      osc.connect(gain);
      gain.connect(ctx.destination);
      osc.start(now);
      osc.stop(now + 0.16);
    } else if (spell === 'transform') {
      [110, 165, 220, 440].forEach((freq, idx) => {
        const osc = ctx.createOscillator();
        const gain = ctx.createGain();
        osc.type = 'sawtooth';
        osc.frequency.setValueAtTime(freq, now);
        osc.frequency.exponentialRampToValueAtTime(freq * 1.25, now + 0.6);
        gain.gain.setValueAtTime(0.09 / (idx + 1), now);
        gain.gain.exponentialRampToValueAtTime(0.001, now + 0.62);
        osc.connect(gain);
        gain.connect(ctx.destination);
        osc.start(now);
        osc.stop(now + 0.64);
      });
    }
  }

  public playTelegraph() {
    this.playWavSfx(SoundEngine.SFX_FILES.monsterRoar, 0.24, 1.05);
    const ctx = this.getContext();
    if (!ctx) return;
    const now = ctx.currentTime;
    const osc = ctx.createOscillator();
    const gain = ctx.createGain();
    osc.type = 'sine';
    osc.frequency.setValueAtTime(220, now);
    osc.frequency.exponentialRampToValueAtTime(480, now + 0.28);
    gain.gain.setValueAtTime(0.08, now);
    gain.gain.exponentialRampToValueAtTime(0.001, now + 0.3);
    osc.connect(gain);
    gain.connect(ctx.destination);
    osc.start(now);
    osc.stop(now + 0.31);
  }

  /**
   * Distinct Vrikodara Telegraph 1: Abdominal Furnace Vacuum Pull (inward sub-bass turbine inhale)
   */
  public playVrikodaraVacuumTelegraph() {
    this.playWavSfx(SoundEngine.SFX_FILES.vrikodaraVacuum, 0.38, 0.96);
    const ctx = this.getContext();
    if (!ctx) return;
    const now = ctx.currentTime;

    const osc = ctx.createOscillator();
    const filter = ctx.createBiquadFilter();
    const gain = ctx.createGain();

    osc.type = 'sawtooth';
    osc.frequency.setValueAtTime(48, now);
    osc.frequency.exponentialRampToValueAtTime(165, now + 0.72);

    filter.type = 'bandpass';
    filter.Q.value = 3.5;
    filter.frequency.setValueAtTime(90, now);
    filter.frequency.exponentialRampToValueAtTime(540, now + 0.72);

    gain.gain.setValueAtTime(0.015, now);
    gain.gain.linearRampToValueAtTime(0.16, now + 0.55);
    gain.gain.exponentialRampToValueAtTime(0.001, now + 0.78);

    osc.connect(filter);
    filter.connect(gain);
    gain.connect(ctx.destination);

    osc.start(now);
    osc.stop(now + 0.78);
  }

  /**
   * Distinct Vrikodara Telegraph 2: Molten Slag Arc (bubbling volcanic brass rumble)
   */
  public playVrikodaraSlagTelegraph() {
    this.playWavSfx(SoundEngine.SFX_FILES.bossRoarDeep, 0.34, 0.96);
    const ctx = this.getContext();
    if (!ctx) return;
    const now = ctx.currentTime;

    const osc1 = ctx.createOscillator();
    const osc2 = ctx.createOscillator();
    const gain = ctx.createGain();

    osc1.type = 'triangle';
    osc2.type = 'square';
    osc1.frequency.setValueAtTime(72, now);
    osc1.frequency.linearRampToValueAtTime(118, now + 0.48);
    osc2.frequency.setValueAtTime(108, now);
    osc2.frequency.linearRampToValueAtTime(176, now + 0.48);

    gain.gain.setValueAtTime(0.015, now);
    gain.gain.linearRampToValueAtTime(0.14, now + 0.14);
    gain.gain.exponentialRampToValueAtTime(0.001, now + 0.52);

    osc1.connect(gain);
    osc2.connect(gain);
    gain.connect(ctx.destination);

    osc1.start(now);
    osc2.start(now);
    osc1.stop(now + 0.52);
    osc2.stop(now + 0.52);
  }

  /**
   * Distinct Vrikodara Telegraph 3: Phase 2 Eclipse Twin-Trident Sweep (metallic twin-resonance chime)
   */
  public playVrikodaraEclipseSweepTelegraph() {
    this.playWavSfx(SoundEngine.SFX_FILES.axeEnormousSwing, 0.34, 0.98);
    const ctx = this.getContext();
    if (!ctx) return;
    const now = ctx.currentTime;

    const freqs = [520, 780];
    freqs.forEach((f, idx) => {
      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      osc.type = idx === 0 ? 'sawtooth' : 'sine';
      osc.frequency.setValueAtTime(f, now + idx * 0.07);
      osc.frequency.exponentialRampToValueAtTime(f * 1.42, now + 0.45 + idx * 0.07);

      gain.gain.setValueAtTime(0.01, now + idx * 0.07);
      gain.gain.linearRampToValueAtTime(0.12, now + 0.06 + idx * 0.07);
      gain.gain.exponentialRampToValueAtTime(0.001, now + 0.52 + idx * 0.07);

      osc.connect(gain);
      gain.connect(ctx.destination);
      osc.start(now + idx * 0.07);
      osc.stop(now + 0.54 + idx * 0.07);
    });
  }

  public playGong(type: 'chamber' | 'victory' | 'defeat') {
    if (type === 'victory') {
      this.playWavSfx(SoundEngine.SFX_FILES.levelCompleted, 0.45, 1.0);
    } else if (type === 'defeat') {
      this.playWavSfx(SoundEngine.SFX_FILES.playerDefeat, 0.46, 0.96);
    } else {
      this.playWavSfx(SoundEngine.SFX_FILES.sacredBell, 0.42, 0.98);
    }
    const ctx = this.getContext();
    if (!ctx) return;
    const now = ctx.currentTime;
    const freqs =
      type === 'victory'
        ? [196, 293.66, 392, 587.33]
        : type === 'defeat'
        ? [146.83, 130.81, 98]
        : [146.83, 220, 293.66];

    freqs.forEach((f, i) => {
      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      osc.type = i === 0 ? 'triangle' : 'sine';
      osc.frequency.setValueAtTime(f, now + i * 0.08);
      gain.gain.setValueAtTime(0.14 / (i + 1), now + i * 0.08);
      gain.gain.exponentialRampToValueAtTime(0.001, now + 1.1);
      osc.connect(gain);
      gain.connect(ctx.destination);
      osc.start(now + i * 0.08);
      osc.stop(now + 1.15);
    });
  }

  public static readonly BGM_TRACKS = {
    theBleedingCrown: '/audio/repo/the_bleeding_crown.mp3',
    beforeIronGate: '/assets/aistudio/Before_the_Iron_Gate.mp3',
    mythicSanctuary: '/audio/repo/mythic_sanctuary.mp3',
    vaitaraniRealm: '/audio/repo/vaitarani_realm.mp3',
    ironChariotsOfTheSun: '/assets/aistudio/Iron_Chariots_of_the_Sun.mp3',
    mythicBattleImpact: '/audio/repo/mythic_battle_impact.mp3',
    dundubhiBossTheme: '/audio/repo/dundubhi_boss_theme.mp3',
    darkWesternRpg: '/audio/repo/dark_western_rpg.mp3',
    demonBossBattle: '/audio/repo/demon_boss_battle.mp3',
    mythicBattleChaos: '/audio/repo/mythic_battle_chaos.mp3',
    vrikodaraBossTheme: '/audio/repo/vrikodara_boss_theme.mp3',
    apocalypticClimax: '/audio/repo/apocalyptic_climax.mp3',
    godOfWarEpic: '/audio/repo/god_of_war_epic.mp3',
    pureEpicBoss: '/audio/repo/pure_epic_boss.mp3',
    whereBronzeGodsWeep: '/assets/aistudio/Where_Bronze_Gods_Weep.mp3',
    judgmentAtRuinedGate: '/assets/aistudio/Judgment_at_the_Ruined_Gate.mp3',
    mahadevaRising: '/assets/aistudio/Ma_de_va_Rising.mp3',
    titansFinalStride: '/assets/aistudio/The_Titan_s_Final_Stride.mp3',
  } as const;

  public static readonly SFX_FILES = {
    combatPunch: '/audio/sfx/mixkit-martial-arts-fast-punch-2047.wav',
    bloodImpact: '/audio/sfx/mixkit-game-blood-pop-slide-2363.wav',
    ominousDrums: '/audio/sfx/mixkit-ominous-drums-227.wav',
    levelCompleted: '/audio/sfx/mixkit-game-level-completed-2059.wav',
    playerDefeat: '/audio/sfx/mixkit-player-losing-or-failing-2042.wav',
    dodgeJump: '/audio/sfx/mixkit-player-jumping-in-a-video-game-2043.wav',
    kaalyugaHit: '/kaalyuga/audio/hit.wav',
    kaalyugaDrum: '/kaalyuga/audio/drum.wav',
    slashFast: '/audio/repo/slash_fast.wav',
    axeHeavySwing: '/audio/repo/axe_heavy_swing.wav',
    axeEnormousSwing: '/audio/repo/axe_enormous_swing.wav',
    heavyIronSwing: '/audio/repo/heavy_iron_swing.wav',
    weaponSmash: '/audio/repo/weapon_smash.wav',
    heavyIronHit: '/audio/repo/heavy_iron_hit.wav',
    weaponClash: '/audio/repo/weapon_clash.wav',
    bronzeArmorHit: '/audio/repo/bronze_armor_hit.wav',
    ancientIronBlock: '/audio/repo/ancient_iron_block.wav',
    parryPerfect: '/audio/repo/parry_perfect.wav',
    defensiveBlock: '/audio/repo/defensive_block.wav',
    lightningStrike: '/audio/repo/lightning_strike.wav',
    windBreathing: '/audio/repo/wind_breathing.wav',
    fireSunBreathing: '/audio/repo/fire_sun_breathing.wav',
    waterElemental: '/audio/repo/water_elemental.wav',
    supernaturalBurst: '/audio/repo/supernatural_burst.wav',
    dashFast: '/audio/repo/dash_fast.wav',
    warDrum: '/audio/repo/war_drum.wav',
    sacredBell: '/audio/repo/sacred_bell.wav',
    boonChime: '/audio/repo/boon_chime.wav',
    vrikodaraVacuum: '/audio/repo/vrikodara_vacuum.wav',
    monsterRoar: '/audio/repo/monster_roar.wav',
    bossRoarDeep: '/audio/repo/boss_roar_deep.wav',
    footstepWarrior: '/audio/repo/footstep_warrior.wav',
    footstepRapid: '/audio/repo/footstep_rapid.wav',
    footstepBoss: '/audio/repo/footstep_boss.wav',
    // 7 New ElevenLabs Combat, VFX & Hub SFX
    susanooSummon: '/audio/repo/sfx_susanoo_summon.mp3',
    susanooDeflect: '/audio/repo/sfx_susanoo_deflect.mp3',
    bloodDemonVine: '/audio/repo/sfx_blood_demon_vine.mp3',
    parashuHeavy: '/audio/repo/sfx_parashu_heavy.mp3',
    forgeHammer: '/audio/repo/sfx_forge_hammer.mp3',
    templeUiClick: '/audio/repo/sfx_temple_ui_click.mp3',
    ferryPortal: '/audio/repo/sfx_ferry_portal.mp3',
  } as const;

  public static readonly VOICE_CLIPS = {
    dundubhi_intro: '/audio/repo/voice_dundubhi_intro.mp3',
    dundubhi_charge: '/audio/repo/voice_dundubhi_charge.mp3',
    dundubhi_stagger: '/audio/repo/voice_dundubhi_stagger.mp3',
    dundubhi_death: '/audio/repo/voice_dundubhi_death.mp3',
    vrikodara_intro: '/audio/repo/voice_vrikodara_intro.mp3',
    vrikodara_vacuum: '/audio/repo/voice_vrikodara_vacuum.mp3',
    vrikodara_slag: '/audio/repo/voice_vrikodara_slag.mp3',
    vrikodara_phase2: '/audio/repo/voice_vrikodara_phase2.mp3',
    vrikodara_stagger: '/audio/repo/voice_vrikodara_stagger.mp3',
    vrikodara_death: '/audio/repo/voice_vrikodara_death.mp3',
    smith_welcome: '/audio/repo/voice_smith_welcome.mp3',
    smith_temper: '/audio/repo/voice_smith_temper.mp3',
    rudra_susanoo: '/audio/repo/voice_rudra_susanoo.mp3',
    rudra_heavy: '/audio/repo/voice_rudra_heavy.mp3',
    rudra_parry: '/audio/repo/voice_rudra_parry.mp3',
    rudra_execute: '/audio/repo/voice_rudra_execute.mp3',
    rudra_dash: '/audio/repo/voice_rudra_dash.mp3',
    rudra_victory: '/audio/repo/voice_rudra_victory.mp3',
    savitri_hub: '/audio/repo/voice_savitri_hub.mp3',
  } as const;

  private sfxPool: Map<string, HTMLAudioElement[]> = new Map();
  private sfxLastPlayedAt: Map<string, number> = new Map();
  private voiceLastPlayedAt: Map<string, number> = new Map();
  private activeVoiceAudio: HTMLAudioElement | null = null;
  private voiceDuckUntilMs: number = 0;

  private playWavSfx(
    url: string,
    volume: number = 0.3,
    playbackRate: number = 1.0,
    minCooldownMs: number = 45
  ) {
    if (this.muted || typeof window === 'undefined') return;
    const nowMs = performance.now();
    const lastMs = this.sfxLastPlayedAt.get(url);
    if (isAudioEventOnCooldown(lastMs, nowMs, minCooldownMs)) return;
    this.sfxLastPlayedAt.set(url, nowMs);

    try {
      let pool = this.sfxPool.get(url);
      if (!pool) {
        pool = [];
        this.sfxPool.set(url, pool);
      }
      let audio = pool.find((a) => a.paused || a.ended);
      if (!audio && pool.length < 4) {
        audio = new Audio(url);
        audio.preload = 'auto';
        pool.push(audio);
      }
      if (audio) {
        audio.currentTime = 0;
        audio.volume = Math.max(0, Math.min(1, volume));
        audio.playbackRate = Math.max(0.5, Math.min(1.6, playbackRate * (0.95 + Math.random() * 0.10)));
        audio.play().catch(() => {});
      }
    } catch {
      // Ignore audio element errors in restricted contexts
    }
  }

  public playSusanooSummon() {
    this.playWavSfx(SoundEngine.SFX_FILES.susanooSummon, 0.56, 1.0, 220);
    this.playSpell('transform');
  }

  public playSusanooDeflect() {
    this.playWavSfx(SoundEngine.SFX_FILES.susanooDeflect, 0.48, 1.02, 90);
    this.playWavSfx(SoundEngine.SFX_FILES.parryPerfect, 0.24, 1.12, 90);
  }

  public playBloodDemonArt() {
    this.playWavSfx(SoundEngine.SFX_FILES.bloodDemonVine, 0.46, 0.98, 140);
  }

  public playParashuHeavy() {
    this.playWavSfx(SoundEngine.SFX_FILES.parashuHeavy, 0.52, 0.98, 90);
  }

  public playForgeHammer() {
    this.playWavSfx(SoundEngine.SFX_FILES.forgeHammer, 0.52, 1.0, 140);
  }

  public playUiClick() {
    this.playWavSfx(SoundEngine.SFX_FILES.templeUiClick, 0.36, 1.02, 55);
  }

  public playFerryPortal() {
    this.playWavSfx(SoundEngine.SFX_FILES.ferryPortal, 0.48, 1.0, 250);
  }

  public playHeavyIronSwing() {
    this.playWavSfx(SoundEngine.SFX_FILES.heavyIronSwing, 0.44, 0.96, 110);
  }

  public playIronBlock() {
    this.playWavSfx(SoundEngine.SFX_FILES.ancientIronBlock, 0.44, 1.0, 95);
  }

  public playFootstep(kind: 'warrior' | 'rapid' | 'boss') {
    if (kind === 'boss') {
      this.playWavSfx(SoundEngine.SFX_FILES.footstepBoss, 0.34, 0.94, 340);
    } else if (kind === 'rapid') {
      this.playWavSfx(SoundEngine.SFX_FILES.footstepRapid, 0.24, 1.06, 220);
    } else {
      this.playWavSfx(SoundEngine.SFX_FILES.footstepWarrior, 0.20, 1.0, 260);
    }
  }

  /**
   * Plays a curated ElevenLabs v4 mid-battle or Hub voice bark with priority queueing,
   * spam-protection cooldown, and automatic -6 dB (0.50x) BGM ducking.
   */
  public playVoiceBark(
    key: keyof typeof SoundEngine.VOICE_CLIPS,
    options?: { priority?: 'normal' | 'high'; cooldownMs?: number; volume?: number }
  ) {
    if (this.muted || typeof window === 'undefined') return;
    const url = SoundEngine.VOICE_CLIPS[key];
    if (!url) return;

    const nowMs = performance.now();
    const cooldownMs = options?.cooldownMs ?? (key.includes('intro') || key.includes('death') ? 1500 : 3800);
    const lastMs = this.voiceLastPlayedAt.get(key);
    if (isAudioEventOnCooldown(lastMs, nowMs, cooldownMs)) return;

    const priority = options?.priority ?? (key.includes('intro') || key.includes('death') || key.includes('phase2') || key.includes('susanoo') ? 'high' : 'normal');
    if (
      this.activeVoiceAudio &&
      !this.activeVoiceAudio.paused &&
      !this.activeVoiceAudio.ended &&
      priority !== 'high'
    ) {
      return;
    }

    this.voiceLastPlayedAt.set(key, nowMs);

    try {
      if (this.activeVoiceAudio && !this.activeVoiceAudio.paused) {
        this.activeVoiceAudio.pause();
        this.activeVoiceAudio.currentTime = 0;
      }
      const audio = new Audio(url);
      audio.preload = 'auto';
      audio.volume = Math.max(0, Math.min(1, options?.volume ?? 0.86));
      this.activeVoiceAudio = audio;
      this.voiceDuckUntilMs = nowMs + 3400;

      audio.addEventListener('ended', () => {
        if (this.activeVoiceAudio === audio) {
          this.voiceDuckUntilMs = performance.now() + 260;
        }
      });
      audio.addEventListener('error', () => {
        if (this.activeVoiceAudio === audio) {
          this.voiceDuckUntilMs = 0;
        }
      });
      audio.play().catch(() => {
        this.voiceDuckUntilMs = 0;
      });
    } catch {
      this.voiceDuckUntilMs = 0;
    }
  }

  private trackDeck: Map<
    string,
    {
      audio: HTMLAudioElement;
      currentVol: number;
      targetVol: number;
      failed: boolean;
    }
  > = new Map();

  private activeTrackUrl: string = SoundEngine.BGM_TRACKS.theBleedingCrown;
  private activeBaseVolume: number = 0.4;
  private duckMultiplier: number = 1.0;
  private customBgmUrl: string | null = null;
  private faderInterval: number | null = null;
  private currentContextMode: 'title' | 'prologue' | 'shrine' | 'playing' | 'paused' | 'victory' | 'defeat' | 'look' = 'title';
  private currentChamberId: number = 1;
  private currentIsBoss: boolean = false;
  private currentBossPhase: number = 1;
  private currentSusanooActive: boolean = false;
  private unlockListenersBound: boolean = false;

  private ensureUnlockListeners() {
    if (this.unlockListenersBound || typeof window === 'undefined') return;
    this.unlockListenersBound = true;

    const unlock = () => {
      if (this.ctx && this.ctx.state === 'suspended') {
        this.ctx.resume().catch(() => {});
      }
      if (!this.muted && this.musicEnabled) {
        this.ensureTrackPlaying(this.activeTrackUrl);
      }
    };

    window.addEventListener('pointerdown', unlock, { passive: true });
    window.addEventListener('pointermove', unlock, { passive: true });
    window.addEventListener('keydown', unlock, { passive: true });
    window.addEventListener('touchstart', unlock, { passive: true });
  }

  private getOrCreateTrack(url: string) {
    let entry = this.trackDeck.get(url);
    if (!entry && typeof window !== 'undefined') {
      const audio = new Audio(url);
      audio.loop = true;
      audio.preload = 'metadata';
      audio.volume = 0;
      const newEntry = {
        audio,
        currentVol: 0,
        targetVol: 0,
        failed: false,
      };
      audio.addEventListener('error', () => {
        newEntry.failed = true;
      });
      this.trackDeck.set(url, newEntry);
      entry = newEntry;
    }
    return entry;
  }

  public preloadAllSoundtracks() {
    if (typeof window === 'undefined') return;
    this.ensureUnlockListeners();
    // Pre-register the active title/hub/chamber-1 tracks immediately; others load lazily on demand
    [
      SoundEngine.BGM_TRACKS.theBleedingCrown,
      SoundEngine.BGM_TRACKS.mythicSanctuary,
      SoundEngine.BGM_TRACKS.ironChariotsOfTheSun,
      SoundEngine.BGM_TRACKS.dundubhiBossTheme,
      SoundEngine.BGM_TRACKS.vrikodaraBossTheme,
      SoundEngine.BGM_TRACKS.godOfWarEpic,
    ].forEach((url) => {
      this.getOrCreateTrack(url);
    });
    // Pre-warm the most frequent combat & UI SFX
    [
      SoundEngine.SFX_FILES.slashFast,
      SoundEngine.SFX_FILES.parashuHeavy,
      SoundEngine.SFX_FILES.susanooSummon,
      SoundEngine.SFX_FILES.susanooDeflect,
      SoundEngine.SFX_FILES.bloodDemonVine,
      SoundEngine.SFX_FILES.templeUiClick,
      SoundEngine.SFX_FILES.forgeHammer,
    ].forEach((url) => {
      if (!this.sfxPool.has(url)) {
        const a = new Audio(url);
        a.preload = 'auto';
        this.sfxPool.set(url, [a]);
      }
    });
    this.ensureFaderLoop();
  }

  private ensureTrackPlaying(url: string) {
    if (this.muted || !this.musicEnabled || typeof window === 'undefined') return;
    const entry = this.getOrCreateTrack(url);
    if (!entry || entry.failed) return;
    if (entry.audio.paused) {
      entry.audio.volume = Math.max(0, Math.min(1, entry.currentVol));
      entry.audio.play().catch(() => {
        // Autoplay blocked until first interaction; unlock listener will start it smoothly
      });
    }
  }

  public resolveTrackForState(
    mode: 'title' | 'prologue' | 'shrine' | 'playing' | 'paused' | 'victory' | 'defeat' | 'look',
    chamberId: number,
    isBoss: boolean,
    bossPhase: number = 1,
    susanooActive: boolean = false
  ): { url: string; baseVol: number; duck: number } {
    if (this.customBgmUrl) {
      return {
        url: this.customBgmUrl,
        baseVol: 0.42,
        duck: mode === 'paused' ? 0.35 : mode === 'look' ? 0.14 : 1.0,
      };
    }

    if (mode === 'title') {
      return { url: SoundEngine.BGM_TRACKS.theBleedingCrown, baseVol: 0.42, duck: 1.0 };
    }
    if (mode === 'prologue') {
      return { url: SoundEngine.BGM_TRACKS.beforeIronGate, baseVol: 0.40, duck: 1.0 };
    }
    if (mode === 'shrine') {
      return { url: SoundEngine.BGM_TRACKS.mythicSanctuary, baseVol: 0.38, duck: 0.92 };
    }
    if (mode === 'defeat') {
      return { url: SoundEngine.BGM_TRACKS.whereBronzeGodsWeep, baseVol: 0.36, duck: 1.0 };
    }
    if (mode === 'victory') {
      return { url: SoundEngine.BGM_TRACKS.mahadevaRising, baseVol: 0.44, duck: 1.0 };
    }

    const duck = mode === 'paused' ? 0.32 : mode === 'look' ? 0.14 : 1.0;

    // Kala-Bhairava Susanoo surge temporarily swells into God of War Epic Orchestration
    if (susanooActive && mode === 'playing') {
      return { url: SoundEngine.BGM_TRACKS.godOfWarEpic, baseVol: 0.48, duck };
    }

    // Exact Curated Act I 8-Chamber Soundtrack Matrix (100% of curated repo soundtracks wired)
    if (chamberId === 2) {
      return { url: SoundEngine.BGM_TRACKS.judgmentAtRuinedGate, baseVol: 0.44, duck };
    }
    if (chamberId === 4) {
      return { url: SoundEngine.BGM_TRACKS.dundubhiBossTheme, baseVol: 0.46, duck };
    }
    if (chamberId === 6) {
      return { url: SoundEngine.BGM_TRACKS.demonBossBattle, baseVol: 0.45, duck };
    }
    if (chamberId === 8) {
      if (bossPhase >= 2) {
        return { url: SoundEngine.BGM_TRACKS.apocalypticClimax, baseVol: 0.48, duck };
      }
      return { url: SoundEngine.BGM_TRACKS.vrikodaraBossTheme, baseVol: 0.46, duck };
    }
    if (isBoss) {
      return { url: SoundEngine.BGM_TRACKS.pureEpicBoss, baseVol: 0.46, duck };
    }
    if (chamberId === 1) {
      return { url: SoundEngine.BGM_TRACKS.ironChariotsOfTheSun, baseVol: 0.42, duck };
    }
    if (chamberId === 3) {
      return { url: SoundEngine.BGM_TRACKS.mythicBattleImpact, baseVol: 0.43, duck };
    }
    if (chamberId === 5) {
      return { url: SoundEngine.BGM_TRACKS.darkWesternRpg, baseVol: 0.42, duck };
    }
    if (chamberId === 7) {
      return { url: SoundEngine.BGM_TRACKS.titansFinalStride, baseVol: 0.45, duck };
    }
    return { url: SoundEngine.BGM_TRACKS.mythicBattleChaos, baseVol: 0.42, duck };
  }

  /**
   * Smoothly transitions or ducks BGM without any abrupt stops or jarring cuts.
   */
  public syncBgmState(
    mode: 'title' | 'prologue' | 'shrine' | 'playing' | 'paused' | 'victory' | 'defeat' | 'look',
    chamberId: number = this.currentChamberId,
    isBoss: boolean = this.currentIsBoss,
    bossPhase: number = this.currentBossPhase,
    susanooActive: boolean = this.currentSusanooActive
  ) {
    this.currentContextMode = mode;
    this.currentChamberId = chamberId;
    this.currentIsBoss = isBoss;
    this.currentBossPhase = bossPhase;
    this.currentSusanooActive = susanooActive;

    this.ensureUnlockListeners();
    const resolved = this.resolveTrackForState(mode, chamberId, isBoss, bossPhase, susanooActive);
    this.activeTrackUrl = resolved.url;
    this.activeBaseVolume = resolved.baseVol;
    this.duckMultiplier = resolved.duck;

    this.trackDeck.forEach((entry, url) => {
      if (url === this.activeTrackUrl && !this.muted && this.musicEnabled) {
        entry.targetVol = this.activeBaseVolume * this.duckMultiplier;
      } else {
        entry.targetVol = 0;
      }
    });

    const activeEntry = this.getOrCreateTrack(this.activeTrackUrl);
    if (activeEntry) {
      activeEntry.targetVol =
        !this.muted && this.musicEnabled ? this.activeBaseVolume * this.duckMultiplier : 0;
    }

    if (!this.muted && this.musicEnabled) {
      this.ensureTrackPlaying(this.activeTrackUrl);
    }
    this.ensureFaderLoop();
  }

  private ensureFaderLoop() {
    if (this.faderInterval !== null || typeof window === 'undefined') return;
    // 50ms smooth equal-power crossfader + voice-bark auto-ducking (-6 dB)
    this.faderInterval = window.setInterval(() => {
      let anyActive = false;
      const nowMs = performance.now();
      const voiceDuck = nowMs < this.voiceDuckUntilMs ? 0.50 : 1.0;

      this.trackDeck.forEach((entry, url) => {
        const isTargetTrack = url === this.activeTrackUrl && !this.muted && this.musicEnabled;
        const desiredBase = isTargetTrack ? this.activeBaseVolume * this.duckMultiplier * voiceDuck : 0;

        // Seamless loop tail/head envelope so MP3 looping is never abrupt
        let loopEnvelope = 1.0;
        if (isTargetTrack && !entry.audio.paused && Number.isFinite(entry.audio.duration) && entry.audio.duration > 8) {
          const rem = entry.audio.duration - entry.audio.currentTime;
          const pos = entry.audio.currentTime;
          if (rem < 2.2) {
            loopEnvelope = Math.max(0.22, rem / 2.2);
          } else if (pos < 1.4) {
            loopEnvelope = Math.max(0.22, pos / 1.4);
          }
        }

        entry.targetVol = desiredBase * loopEnvelope;

        // Smooth equal-power feeling step (~1.5s full crossfade)
        const diff = entry.targetVol - entry.currentVol;
        if (Math.abs(diff) > 0.002) {
          const stepRate = diff > 0 ? 0.015 : 0.018;
          if (Math.abs(diff) <= stepRate) {
            entry.currentVol = entry.targetVol;
          } else {
            entry.currentVol += Math.sign(diff) * stepRate;
          }
        } else {
          entry.currentVol = entry.targetVol;
        }

        const clampedVol = Math.max(0, Math.min(1, entry.currentVol));
        entry.audio.volume = clampedVol;

        if (clampedVol > 0.002) {
          anyActive = true;
          if (isTargetTrack && entry.audio.paused && !this.muted && this.musicEnabled) {
            entry.audio.play().catch(() => {});
          }
        } else if (!isTargetTrack && !entry.audio.paused && entry.targetVol === 0) {
          entry.audio.pause();
        }
      });

      const activeEntry = this.trackDeck.get(this.activeTrackUrl);
      if (activeEntry?.failed && !this.muted && this.musicEnabled && !anyActive) {
        this.startFallbackSynth();
      }
    }, 50);
  }

  public setCustomBgmUrl(url: string | null) {
    this.customBgmUrl = url;
    this.syncBgmState(
      this.currentContextMode,
      this.currentChamberId,
      this.currentIsBoss,
      this.currentBossPhase,
      this.currentSusanooActive
    );
  }

  public toggleMusic(): boolean {
    this.musicEnabled = !this.musicEnabled;
    if (!this.musicEnabled) {
      this.stopMusic();
    } else {
      this.startMusic();
    }
    return this.musicEnabled;
  }

  public startMusic() {
    if (this.muted || !this.musicEnabled || typeof window === 'undefined') return;
    this.preloadAllSoundtracks();
    this.syncBgmState(
      this.currentContextMode,
      this.currentChamberId,
      this.currentIsBoss,
      this.currentBossPhase,
      this.currentSusanooActive
    );
  }

  private startFallbackSynth() {
    if (this.musicTimer !== null || typeof window === 'undefined') return;
    const notes = [146.83, 155.56, 174.61, 196.0, 220.0, 233.08, 261.63, 220.0];
    let step = 0;
    this.musicTimer = window.setInterval(() => {
      if (this.muted || !this.musicEnabled) return;
      const activeEntry = this.trackDeck.get(this.activeTrackUrl);
      if (activeEntry && !activeEntry.failed && !activeEntry.audio.paused) return;
      const state = document.body.dataset.state || 'title';
      if (state === 'paused') return;
      const ctx = this.getContext();
      if (!ctx) return;
      const now = ctx.currentTime;
      const isPlaying = state === 'playing';

      if (step % 2 === 0) {
        const drone = ctx.createOscillator();
        const droneGain = ctx.createGain();
        drone.type = 'triangle';
        drone.frequency.setValueAtTime(73.42, now);
        droneGain.gain.setValueAtTime(0.001, now);
        droneGain.gain.linearRampToValueAtTime(isPlaying ? 0.04 : 0.028, now + 0.22);
        droneGain.gain.exponentialRampToValueAtTime(0.0008, now + 1.55);
        drone.connect(droneGain);
        droneGain.connect(ctx.destination);
        drone.start(now);
        drone.stop(now + 1.6);
      }

      const freq = notes[step % notes.length];
      step++;
      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      osc.type = 'sine';
      osc.frequency.setValueAtTime(freq, now);
      gain.gain.setValueAtTime(0.001, now);
      gain.gain.linearRampToValueAtTime(isPlaying ? 0.028 : 0.02, now + 0.1);
      gain.gain.exponentialRampToValueAtTime(0.0008, now + 0.82);
      osc.connect(gain);
      gain.connect(ctx.destination);
      osc.start(now);
      osc.stop(now + 0.86);
    }, 820);
  }

  public stopMusic() {
    // Smoothly ramp all tracks to 0 rather than hard-cutting
    this.trackDeck.forEach((entry) => {
      entry.targetVol = 0;
      if (this.muted || !this.musicEnabled) {
        entry.currentVol = 0;
        entry.audio.volume = 0;
        entry.audio.pause();
      }
    });
    if (this.musicTimer !== null && typeof window !== 'undefined') {
      window.clearInterval(this.musicTimer);
      this.musicTimer = null;
    }
  }

  /**
   * Section 35: "The lullaby. Suvarna's tune. Solo female voice or sarangi.
   * It appears in the Mani's hum, in Ila's humming, and in the final walk."
   */
  public playSuvarnaLullaby() {
    const ctx = this.getContext();
    if (!ctx) return;
    const now = ctx.currentTime;
    const motif = [293.66, 311.13, 392.0, 349.23, 293.66];
    motif.forEach((freq, idx) => {
      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      osc.type = 'sine';
      const t0 = now + idx * 0.34;
      osc.frequency.setValueAtTime(freq, t0);
      gain.gain.setValueAtTime(0.001, t0);
      gain.gain.linearRampToValueAtTime(0.085, t0 + 0.08);
      gain.gain.exponentialRampToValueAtTime(0.001, t0 + 0.48);
      osc.connect(gain);
      gain.connect(ctx.destination);
      osc.start(t0);
      osc.stop(t0 + 0.5);
    });
  }

  /**
   * Section 35: "The drum. Dundubhi's war-drum is the first thing the player hears
   * and the last thing the Council used to call the families."
   */
  public playDundubhiWarDrum() {
    this.playWavSfx(SoundEngine.SFX_FILES.warDrum, 0.44, 0.96);
    this.playWavSfx(SoundEngine.SFX_FILES.kaalyugaDrum, 0.30, 1.0);
    const ctx = this.getContext();
    if (!ctx) return;
    const now = ctx.currentTime;
    [0, 0.24].forEach((offset, idx) => {
      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      osc.type = 'triangle';
      const start = now + offset;
      osc.frequency.setValueAtTime(idx === 0 ? 92 : 116, start);
      osc.frequency.exponentialRampToValueAtTime(42, start + 0.32);
      gain.gain.setValueAtTime(0.24, start);
      gain.gain.exponentialRampToValueAtTime(0.001, start + 0.36);
      osc.connect(gain);
      gain.connect(ctx.destination);
      osc.start(start);
      osc.stop(start + 0.38);
    });
  }

  /**
   * Section 35: "Look moments. Softly duck BGM and play resonant room tone."
   */
  public playLookRoomTone() {
    // Smoothly duck music rather than cutting it abruptly
    this.syncBgmState('look', this.currentChamberId, this.currentIsBoss);
    const ctx = this.getContext();
    if (!ctx) return;
    const now = ctx.currentTime;
    const osc = ctx.createOscillator();
    const gain = ctx.createGain();
    osc.type = 'sine';
    osc.frequency.setValueAtTime(146.83, now);
    gain.gain.setValueAtTime(0.001, now);
    gain.gain.linearRampToValueAtTime(0.038, now + 0.15);
    gain.gain.exponentialRampToValueAtTime(0.001, now + 0.95);
    osc.connect(gain);
    gain.connect(ctx.destination);
    osc.start(now);
    osc.stop(now + 1.0);
  }

  /**
   * Pillar 3: 2.5D Stereo-Panned & Distance-Attenuated Material Foley Synthesizer
   * Distinguishes Flesh Cleave, Chola Bronze Armor, Obsidian Stone, Golden Parry, and Astral Spell impacts.
   */
  public playSpatialMaterialFoley(
    material: FoleyMaterialKind,
    sourceX: number,
    sourceY: number,
    listenerX: number,
    listenerY: number,
    viewportW: number = 1440
  ) {
    const spatial = computeSpatialAudioPanAndGain({
      sourceX,
      sourceY,
      listenerX,
      listenerY,
      viewportW,
    });
    if (material === 'bronze_armor') {
      this.playWavSfx(SoundEngine.SFX_FILES.bronzeArmorHit, 0.34 * spatial.gainMultiplier, 0.98);
    } else if (material === 'golden_parry') {
      this.playWavSfx(SoundEngine.SFX_FILES.parryPerfect, 0.36 * spatial.gainMultiplier, 1.04);
    } else if (material === 'astral_spell') {
      this.playWavSfx(SoundEngine.SFX_FILES.waterElemental, 0.28 * spatial.gainMultiplier, 1.02);
    } else if (material === 'obsidian_stone') {
      this.playWavSfx(SoundEngine.SFX_FILES.defensiveBlock, 0.30 * spatial.gainMultiplier, 0.94);
    }
    const ctx = this.getContext();
    if (!ctx) return;

    const spec = computeMaterialFoleySpec(material);
    const now = ctx.currentTime;
    const pitchJitter = 0.94 + Math.random() * 0.12;

    // StereoPannerNode for 2.5D spatial combat positioning
    const panner =
      typeof ctx.createStereoPanner === 'function' ? ctx.createStereoPanner() : null;
    if (panner) {
      panner.pan.setValueAtTime(spatial.pan, now);
      panner.connect(ctx.destination);
    }
    const targetNode: AudioNode = panner ?? ctx.destination;

    // 1. Fundamental Material Body Oscillator
    const osc = ctx.createOscillator();
    const gain = ctx.createGain();
    osc.type =
      material === 'bronze_armor' || material === 'golden_parry'
        ? 'triangle'
        : material === 'flesh_cleave'
        ? 'sawtooth'
        : 'sine';
    osc.frequency.setValueAtTime(spec.fundamentalHz * pitchJitter, now);
    osc.frequency.exponentialRampToValueAtTime(
      Math.max(28, spec.subBassHz),
      now + spec.durationSec
    );
    gain.gain.setValueAtTime(0.18 * spatial.gainMultiplier, now);
    gain.gain.exponentialRampToValueAtTime(0.001, now + spec.durationSec);
    osc.connect(gain);
    gain.connect(targetNode);
    osc.start(now);
    osc.stop(now + spec.durationSec + 0.02);

    // 2. Metallic / Astral Overtone Ring
    const overtone = ctx.createOscillator();
    const overGain = ctx.createGain();
    overtone.type = 'sine';
    overtone.frequency.setValueAtTime(spec.overtoneHz * pitchJitter, now);
    overtone.frequency.exponentialRampToValueAtTime(
      spec.fundamentalHz * 0.75,
      now + spec.durationSec * 0.9
    );
    overGain.gain.setValueAtTime(
      (material === 'golden_parry' || material === 'bronze_armor' ? 0.14 : 0.07) *
        spatial.gainMultiplier,
      now
    );
    overGain.gain.exponentialRampToValueAtTime(0.001, now + spec.durationSec * 0.95);
    overtone.connect(overGain);
    overGain.connect(targetNode);
    overtone.start(now);
    overtone.stop(now + spec.durationSec);
  }
}

export const soundEngine = new SoundEngine();
