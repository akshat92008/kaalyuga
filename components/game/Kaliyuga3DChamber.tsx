'use client';

import React, { useCallback, useEffect, useRef, useState } from 'react';
import * as THREE from 'three';
import Link from 'next/link';
import { soundEngine } from '@/lib/game/audio';
import { createSanctumWorld, type SanctumWorld } from '@/lib/game/arkham3d/sanctumScene';
import {
  loadAsuraGuard3D,
  loadDundubhiBoss3D,
  loadRudra3D,
  type EnemyRig3D,
  type RudraClipKey3D,
  type RudraRig3D,
} from '@/lib/game/arkham3d/heroAndEnemies3d';
import {
  BREATHING_STYLES,
  DemonSlayerVfx3D,
  type BreathingStyleId,
} from '@/lib/game/arkham3d/demonSlayerVfx3d';

type GamePhase = 'loading' | 'title' | 'playing' | 'boss_intro' | 'victory' | 'defeat';

interface EnemyActor {
  id: string;
  name: string;
  isBoss: boolean;
  rig: EnemyRig3D;
  pos: THREE.Vector3;
  yaw: number;
  hp: number;
  maxHp: number;
  posture: number;
  maxPosture: number;
  aiState: 'idle' | 'chase' | 'windup' | 'attack' | 'recover' | 'stagger' | 'dead';
  aiTimer: number;
  windupDur: number;
  attackFired: boolean;
  hitFlashTimer: number;
  cooldown: number;
  attackRange: number;
  damage: number;
  moveSpeed: number;
}

interface HudStateSnapshot {
  phase: GamePhase;
  hp: number;
  maxHp: number;
  stamina: number;
  maxStamina: number;
  astra: number;
  style: BreathingStyleId;
  susanooRemaining: number;
  bossName: string | null;
  bossHp: number;
  bossMaxHp: number;
  bossPosture: number;
  bossMaxPosture: number;
  canExecute: boolean;
  callout: string | null;
  comboCount: number;
  wave: 1 | 2;
  parryFlashAlpha: number;
  speedLinesAlpha: number;
}

function wrapAngle(a: number): number {
  while (a > Math.PI) a -= Math.PI * 2;
  while (a < -Math.PI) a += Math.PI * 2;
  return a;
}

function lerpAngle(a: number, b: number, t: number): number {
  return a + wrapAngle(b - a) * Math.min(1, Math.max(0, t));
}

export default function Kaliyuga3DChamber() {
  const containerRef = useRef<HTMLDivElement | null>(null);
  const [muted, setMuted] = useState(false);
  const [hud, setHud] = useState<HudStateSnapshot>({
    phase: 'loading',
    hp: 350,
    maxHp: 350,
    stamina: 100,
    maxStamina: 100,
    astra: 100,
    style: 'agni',
    susanooRemaining: 0,
    bossName: null,
    bossHp: 0,
    bossMaxHp: 1,
    bossPosture: 0,
    bossMaxPosture: 1,
    canExecute: false,
    callout: null,
    comboCount: 0,
    wave: 1,
    parryFlashAlpha: 0,
    speedLinesAlpha: 0,
  });

  const simRef = useRef<{
    world: SanctumWorld | null;
    vfx: DemonSlayerVfx3D | null;
    rudra: RudraRig3D | null;
    enemies: EnemyActor[];
    phase: GamePhase;
    wave: 1 | 2;
    elapsed: number;
    hitstop: number;
    inkFlash: number;
    speedLines: number;
    cameraShake: number;
    camYaw: number;
    camPitch: number;
    camCurrentPos: THREE.Vector3;
    camCurrentLook: THREE.Vector3;
    bossIntroTimer: number;
    player: {
      pos: THREE.Vector3;
      yaw: number;
      hp: number;
      maxHp: number;
      stamina: number;
      maxStamina: number;
      astra: number;
      style: BreathingStyleId;
      action: 'idle' | 'light' | 'heavy' | 'dodge' | 'parry' | 'execute' | 'hurt';
      actionTimer: number;
      actionDur: number;
      comboStep: 1 | 2 | 3;
      comboResetTimer: number;
      hitCommitted: boolean;
      invulnTimer: number;
      parryWindow: number;
      susanooTimer: number;
      hitFlash: number;
      dashDir: THREE.Vector3;
      swingIndex: number;
      execTarget: EnemyActor | null;
    };
    comboCount: number;
    calloutText: string | null;
    calloutTimer: number;
    keys: Set<string>;
    triggerAction: (kind: string) => void;
    restart: () => void;
  }>({
    world: null,
    vfx: null,
    rudra: null,
    enemies: [],
    phase: 'loading',
    wave: 1,
    elapsed: 0,
    hitstop: 0,
    inkFlash: 0,
    speedLines: 0,
    cameraShake: 0,
    camYaw: 0,
    camPitch: 0.28,
    camCurrentPos: new THREE.Vector3(0, 2.5, 10),
    camCurrentLook: new THREE.Vector3(0, 1.3, 0),
    bossIntroTimer: 0,
    player: {
      pos: new THREE.Vector3(0, 0, 5.2),
      yaw: Math.PI,
      hp: 350,
      maxHp: 350,
      stamina: 100,
      maxStamina: 100,
      astra: 100,
      style: 'agni',
      action: 'idle',
      actionTimer: 0,
      actionDur: 0.35,
      comboStep: 1,
      comboResetTimer: 0,
      hitCommitted: false,
      invulnTimer: 0,
      parryWindow: 0,
      susanooTimer: 0,
      hitFlash: 0,
      dashDir: new THREE.Vector3(0, 0, -1),
      swingIndex: 0,
      execTarget: null,
    },
    comboCount: 0,
    calloutText: null,
    calloutTimer: 0,
    keys: new Set<string>(),
    triggerAction: () => {},
    restart: () => {},
  });

  const startEncounter = useCallback(() => {
    const s = simRef.current;
    if (s.phase !== 'title' && s.phase !== 'victory' && s.phase !== 'defeat') return;
    if (s.phase === 'victory' || s.phase === 'defeat') {
      s.restart();
      return;
    }
    s.phase = 'playing';
    s.camYaw = 0.28;
    s.camPitch = 0.46;
    s.camCurrentPos.set(4.5, 10.8, 12.2);
    s.camCurrentLook.set(0, 1.0, 0);
    s.calloutText = 'CHAMBER I · OBSIDIAN SANCTUM';
    s.calloutTimer = 2.1;
    soundEngine.playSpell('transform');
    setHud((prev) => ({ ...prev, phase: 'playing', callout: s.calloutText }));
  }, []);

  useEffect(() => {
    const container = containerRef.current;
    if (!container) return;

    let mounted = true;
    let rafId = 0;
    const s = simRef.current;

    const resetWaveEntities = async (
      world: SanctumWorld,
      vfx: DemonSlayerVfx3D,
      guardRigs: [EnemyRig3D, EnemyRig3D],
      bossRig: EnemyRig3D
    ) => {
      for (const e of s.enemies) {
        world.scene.remove(e.rig.root);
      }
      s.enemies = [];

      const g1Pos = new THREE.Vector3(-2.6, 0, -3.2);
      const g2Pos = new THREE.Vector3(2.8, 0, -4.4);
      guardRigs[0].root.position.copy(g1Pos);
      guardRigs[0].root.visible = true;
      guardRigs[1].root.position.copy(g2Pos);
      guardRigs[1].root.visible = true;
      world.scene.add(guardRigs[0].root, guardRigs[1].root);

      // Keep Dundubhi looming on the northern sacrificial dais during Wave 1
      bossRig.root.position.set(0, 0.56, -9.2);
      bossRig.root.rotation.y = 0;
      bossRig.root.visible = true;
      world.scene.add(bossRig.root);

      s.enemies.push(
        {
          id: 'guard_skull',
          name: 'Skullbound Warlord',
          isBoss: false,
          rig: guardRigs[0],
          pos: g1Pos,
          yaw: 0,
          hp: 150,
          maxHp: 150,
          posture: 100,
          maxPosture: 100,
          aiState: 'chase',
          aiTimer: 0.4,
          windupDur: 0.68,
          attackFired: false,
          hitFlashTimer: 0,
          cooldown: 0.8,
          attackRange: 2.35,
          damage: 22,
          moveSpeed: 3.15,
        },
        {
          id: 'guard_maw',
          name: 'Infernal Maw Demon',
          isBoss: false,
          rig: guardRigs[1],
          pos: g2Pos,
          yaw: 0,
          hp: 210,
          maxHp: 210,
          posture: 130,
          maxPosture: 130,
          aiState: 'chase',
          aiTimer: 0.6,
          windupDur: 0.74,
          attackFired: false,
          hitFlashTimer: 0,
          cooldown: 1.2,
          attackRange: 2.55,
          damage: 28,
          moveSpeed: 2.95,
        },
        {
          id: 'boss_dundubhi',
          name: 'DUNDUBHI · LORD OF THE SANCTUM',
          isBoss: true,
          rig: bossRig,
          pos: new THREE.Vector3(0, 0.56, -9.2),
          yaw: 0,
          hp: 620,
          maxHp: 620,
          posture: 220,
          maxPosture: 220,
          aiState: 'idle',
          aiTimer: 0,
          windupDur: 0.72,
          attackFired: false,
          hitFlashTimer: 0,
          cooldown: 1.0,
          attackRange: 3.3,
          damage: 38,
          moveSpeed: 3.45,
        }
      );

      s.wave = 1;
      s.comboCount = 0;
      s.player.pos.set(0, 0, 5.4);
      s.player.yaw = Math.PI;
      s.player.hp = s.player.maxHp;
      s.player.stamina = s.player.maxStamina;
      s.player.astra = 100;
      s.player.action = 'idle';
      s.player.actionTimer = 0;
      s.player.susanooTimer = 0;
      s.player.execTarget = null;
      if (s.rudra) {
        s.rudra.root.position.copy(s.player.pos);
        s.rudra.root.rotation.y = s.player.yaw;
      }
      vfx.endBladeWake();
    };

    (async () => {
      const world = await createSanctumWorld(container);
      if (!mounted) {
        world.dispose();
        return;
      }
      const vfx = new DemonSlayerVfx3D(world.scene);
      s.world = world;
      s.vfx = vfx;

      const [rudraRig, guard0, guard1, dundubhiRig] = await Promise.all([
        loadRudra3D(),
        loadAsuraGuard3D(0),
        loadAsuraGuard3D(1),
        loadDundubhiBoss3D(),
      ]);
      if (!mounted) {
        vfx.dispose();
        world.dispose();
        return;
      }
      s.rudra = rudraRig;
      world.scene.add(rudraRig.root);
      await resetWaveEntities(world, vfx, [guard0, guard1], dundubhiRig);

      s.restart = () => {
        void resetWaveEntities(world, vfx, [guard0, guard1], dundubhiRig);
        s.phase = 'playing';
        s.camYaw = 0;
        s.camPitch = 0.24;
        s.calloutText = 'CHAMBER I · OBSIDIAN SANCTUM';
        s.calloutTimer = 1.8;
      };

      const isDebug =
        typeof window !== 'undefined' &&
        new URLSearchParams(window.location.search).get('debug') === '1';

      if (isDebug) {
        (window as unknown as Record<string, unknown>).__kaliyuga3dQA = {
          getState: () => ({
            phase: s.phase,
            wave: s.wave,
            playerAction: s.player.action,
            style: s.player.style,
            susanooRemaining: s.player.susanooTimer,
            enemies: s.enemies.map((e) => ({
              id: e.id,
              aiState: e.aiState,
              hp: e.hp,
              posture: e.posture,
            })),
          }),
          enterArena: () => {
            s.phase = 'playing';
            s.camYaw = 0;
            s.camPitch = 0.24;
          },
          setStyle: (style: BreathingStyleId) => {
            s.player.style = style;
            s.rudra?.setElementTint(BREATHING_STYLES[style].midHex);
          },
          triggerAction: (kind: string) => s.triggerAction(kind),
          setupParryShot: () => {
            const target = s.enemies.find((e) => e.aiState !== 'dead');
            if (!target) return;
            target.pos.copy(s.player.pos).add(new THREE.Vector3(0, 0, -2.0));
            target.aiState = 'windup';
            target.windupDur = 0.2;
            target.aiTimer = 0.04;
            target.attackFired = false;
            s.player.yaw = Math.PI;
            s.camYaw = 0;
          },
          setupSusanooShot: () => {
            for (const e of s.enemies) {
              if (!e.isBoss && e.aiState === 'dead') {
                e.hp = e.maxHp;
                e.posture = e.maxPosture;
                e.aiState = 'chase';
                e.rig.root.visible = true;
              }
            }
            const target = s.enemies.find((e) => !e.isBoss && e.aiState !== 'dead');
            if (target) {
              target.pos.copy(s.player.pos).add(new THREE.Vector3(0, 0, -2.5));
              target.hp = 500;
              target.aiState = 'idle';
              target.rig.root.position.copy(target.pos);
            }
            s.wave = 1;
            s.phase = 'playing';
            s.player.action = 'idle';
            s.player.actionTimer = 0;
            s.player.yaw = Math.PI;
            s.camYaw = 0.28;
          },
          setupExecutionShot: () => {
            const target = s.enemies.find((e) => !e.isBoss);
            if (!target) return;
            target.hp = Math.max(80, target.hp);
            target.posture = 0;
            target.aiState = 'stagger';
            target.aiTimer = 4.0;
            target.rig.root.visible = true;
            target.pos.copy(s.player.pos).add(new THREE.Vector3(0, 0, -2.1));
            s.wave = 1;
            s.phase = 'playing';
            s.player.action = 'idle';
            s.player.actionTimer = 0;
            s.player.susanooTimer = 0;
            s.player.yaw = Math.PI;
            s.camYaw = 0.28;
          },
          awakenDundubhi: () => {
            for (const e of s.enemies) {
              if (!e.isBoss) {
                e.hp = 0;
                e.aiState = 'dead';
                e.rig.root.visible = false;
              } else {
                e.pos.set(0, 0, -4.6);
                e.aiState = 'chase';
                e.rig.root.position.copy(e.pos);
              }
            }
            s.wave = 2;
            s.phase = 'playing';
            s.player.pos.set(0, 0, 1.4);
            s.player.yaw = Math.PI;
            s.camYaw = 0.28;
            s.camPitch = 0.46;
          },
        };
      }

      s.phase = 'title';
      setHud((prev) => ({ ...prev, phase: 'title' }));

      const rootVec = new THREE.Vector3();
      const tipVec = new THREE.Vector3();
      const tmpVec = new THREE.Vector3();
      const forwardVec = new THREE.Vector3();
      const rightVec = new THREE.Vector3();

      const acquireTarget = (): EnemyActor | null => {
        let best: EnemyActor | null = null;
        let bestDist = Infinity;
        for (const e of s.enemies) {
          if (e.aiState === 'dead') continue;
          if (!e.isBoss || s.wave === 2) {
            const d = e.pos.distanceTo(s.player.pos);
            if (d < bestDist) {
              bestDist = d;
              best = e;
            }
          }
        }
        return best;
      };

      const spawnAttackArc = (heavy: boolean, isExec = false, originOverride?: THREE.Vector3) => {
        if (!s.vfx || !s.world || !s.rudra) return;
        const p = s.player;
        const activeStyle: BreathingStyleId = p.susanooTimer > 0 ? 'susanoo' : p.style;
        const spec = BREATHING_STYLES[activeStyle];
        const origin = originOverride ? originOverride.clone() : p.pos.clone();
        const strikePt = p.pos
          .clone()
          .add(new THREE.Vector3(Math.sin(p.yaw) * 2.1, 0, Math.cos(p.yaw) * 2.1));

        s.vfx.spawnBreathingArt({
          origin,
          strikePos: strikePt,
          yaw: p.yaw,
          style: activeStyle,
          comboStep: p.comboStep,
          heavy,
          isExec,
        });
        s.world.flashImpactLight(
          strikePt.clone().add(new THREE.Vector3(0, 1.0, 0)),
          spec.lightHex,
          isExec ? 22 : heavy ? 16 : 9,
          8.5
        );
      };

      const applyMeleeDamage = (heavy: boolean, isExec = false) => {
        if (!s.vfx || !s.world) return;
        const p = s.player;
        const activeStyle: BreathingStyleId = p.susanooTimer > 0 ? 'susanoo' : p.style;
        const spec = BREATHING_STYLES[activeStyle];
        const reach = isExec ? 4.6 : heavy ? (activeStyle === 'varuna' ? 4.5 : 4.2) : 3.1;
        let hitAny = false;

        for (const e of s.enemies) {
          if (e.aiState === 'dead') continue;
          if (e.isBoss && s.wave !== 2) continue;
          if (isExec && p.execTarget && e !== p.execTarget) continue;

          const toEnemy = tmpVec.subVectors(e.pos, p.pos);
          toEnemy.y = 0;
          const dist = toEnemy.length();
          if (dist > reach) continue;

          const forward = new THREE.Vector3(Math.sin(p.yaw), 0, Math.cos(p.yaw));
          const dot = dist > 0.01 ? toEnemy.normalize().dot(forward) : 1;
          if (dot < (heavy || isExec ? 0.08 : 0.22) && dist > 1.35) continue;

          hitAny = true;
          const baseDmg = isExec ? 175 : heavy ? 72 : 34 + p.comboStep * 6;
          const susanooMult = p.susanooTimer > 0 ? 1.65 : 1.0;
          const finalDmg = Math.round(baseDmg * susanooMult);
          const posDmg = isExec ? 0 : heavy ? 54 : 24;

          e.hp = Math.max(0, e.hp - finalDmg);
          e.posture = Math.max(0, e.posture - posDmg);
          e.hitFlashTimer = 0.065;

          const push = new THREE.Vector3(Math.sin(p.yaw), 0, Math.cos(p.yaw));
          const pushForce = heavy && activeStyle === 'vayu' ? (e.isBoss ? 0.5 : 1.45) : e.isBoss ? 0.25 : 0.6;
          e.pos.addScaledVector(push, pushForce);

          const sparkPos = e.pos.clone().add(new THREE.Vector3(0, 1.15, 0));
          s.vfx.spawnImpactBurst(e.pos, activeStyle);
          s.vfx.spawnSparks(sparkPos, push, spec.midHex, isExec ? 26 : heavy ? 18 : 10, heavy ? 8.8 : 6.2);
          s.vfx.spawnSparks(sparkPos, push, 0xb80e18, isExec ? 14 : 6, 4.5);

          if (e.hp <= 0) {
            e.aiState = 'dead';
            e.aiTimer = 1.4;
            e.rig.setTelegraphColor(null);
            s.calloutText = e.isBoss ? 'DUNDUBHI VANQUISHED' : `${e.name.toUpperCase()} FELLED`;
            s.calloutTimer = 2.0;
          } else if (e.posture <= 0 && e.aiState !== 'stagger') {
            e.aiState = 'stagger';
            e.aiTimer = 3.2;
            e.rig.setTelegraphColor(0xffe066);
            s.calloutText = 'POSTURE SHATTERED · [F] EXECUTE';
            s.calloutTimer = 2.2;
          } else if (!e.isBoss && e.aiState !== 'stagger') {
            e.aiState = 'recover';
            e.aiTimer = 0.42;
            e.rig.setTelegraphColor(null);
          }
        }

        if (hitAny) {
          s.comboCount += 1;
          s.player.astra = Math.min(100, s.player.astra + (heavy ? 22 : 10));
          s.hitstop = isExec ? 0.12 : heavy ? 0.088 : 0.036;
          s.cameraShake = isExec ? 0.36 : heavy ? 0.22 : 0.08;
          if (isExec || heavy) s.inkFlash = isExec ? 0.085 : 0.055;
          soundEngine.playHit(isExec ? 'execute' : heavy ? 'heavy' : 'light');
        }
      };

      const triggerAction = (kind: string) => {
        if (s.phase === 'title') {
          if (kind === 'light' || kind === 'heavy') startEncounter();
          return;
        }
        if (s.phase !== 'playing') return;
        const p = s.player;

        if (kind === 'style_1') {
          p.style = 'agni';
          s.rudra?.setElementTint(BREATHING_STYLES.agni.midHex);
          soundEngine.playBreathingStyle('hinokami');
          s.calloutText = 'AGNI · HINOKAMI BREATHING';
          s.calloutTimer = 1.4;
          return;
        }
        if (kind === 'style_2') {
          p.style = 'vajra';
          s.rudra?.setElementTint(BREATHING_STYLES.vajra.midHex);
          soundEngine.playBreathingStyle('thunder');
          s.calloutText = 'VAJRA · THUNDERCLAP FLASH';
          s.calloutTimer = 1.4;
          return;
        }
        if (kind === 'style_3') {
          p.style = 'varuna';
          s.rudra?.setElementTint(BREATHING_STYLES.varuna.midHex);
          soundEngine.playBreathingStyle('water');
          s.calloutText = 'VARUNA · ABYSSAL TIDE';
          s.calloutTimer = 1.4;
          return;
        }
        if (kind === 'style_4') {
          p.style = 'vayu';
          s.rudra?.setElementTint(BREATHING_STYLES.vayu.midHex);
          soundEngine.playBreathingStyle('wind');
          s.calloutText = 'VAYU · RAZOR GALE';
          s.calloutTimer = 1.4;
          return;
        }
        if (kind === 'susanoo') {
          if (p.susanooTimer <= 0) {
            p.susanooTimer = 11.0;
            p.invulnTimer = Math.max(p.invulnTimer, 0.8);
            s.world?.flashImpactLight(p.pos, 0xff4518, 22, 5.0);
            s.vfx?.spawnParryClash(p.pos.clone().add(new THREE.Vector3(0, 1.3, 0)));
            soundEngine.playSpell('transform');
            s.calloutText = 'रौद्र · KALA-BHAIRAVA SUSANOO';
            s.calloutTimer = 2.0;
          }
          return;
        }

        // Dash & Parry cancel recovery immediately (Sekiro responsiveness)
        if (kind === 'dodge') {
          if (p.stamina < 18 || p.action === 'execute') return;
          p.stamina -= 18;
          p.action = 'dodge';
          p.actionDur = 0.34;
          p.actionTimer = 0.34;
          p.invulnTimer = 0.28;
          s.vfx?.endBladeWake();
          const dir = new THREE.Vector3();
          const camFwd = new THREE.Vector3(-Math.sin(s.camYaw), 0, -Math.cos(s.camYaw));
          const camRight = new THREE.Vector3(Math.cos(s.camYaw), 0, -Math.sin(s.camYaw));
          if (s.keys.has('KeyW') || s.keys.has('ArrowUp')) dir.add(camFwd);
          if (s.keys.has('KeyS') || s.keys.has('ArrowDown')) dir.sub(camFwd);
          if (s.keys.has('KeyD') || s.keys.has('ArrowRight')) dir.add(camRight);
          if (s.keys.has('KeyA') || s.keys.has('ArrowLeft')) dir.sub(camRight);
          if (dir.lengthSq() < 0.01) dir.set(Math.sin(p.yaw), 0, Math.cos(p.yaw));
          p.dashDir.copy(dir.normalize());
          p.yaw = Math.atan2(p.dashDir.x, p.dashDir.z);
          s.vfx?.spawnDashStreak(p.pos, p.dashDir, p.susanooTimer > 0 ? 'susanoo' : p.style);
          soundEngine.playSpell('dodge');
          return;
        }

        if (kind === 'parry') {
          if (p.action === 'execute') return;
          p.action = 'parry';
          p.actionDur = 0.38;
          p.actionTimer = 0.38;
          p.parryWindow = 0.28;
          s.vfx?.endBladeWake();
          const nearest = acquireTarget();
          if (nearest) {
            p.yaw = Math.atan2(nearest.pos.x - p.pos.x, nearest.pos.z - p.pos.z);
          }
          return;
        }

        if (kind === 'execute') {
          const broken = s.enemies.find((e) => e.aiState === 'stagger' && (!e.isBoss || s.wave === 2));
          if (!broken) return;
          p.execTarget = broken;
          const dirTo = new THREE.Vector3().subVectors(broken.pos, p.pos);
          dirTo.y = 0;
          if (dirTo.lengthSq() > 0.01) {
            dirTo.normalize();
            p.pos.copy(broken.pos).addScaledVector(dirTo, -1.75);
            p.yaw = Math.atan2(dirTo.x, dirTo.z);
          }
          p.action = 'execute';
          p.actionDur = 0.62;
          p.actionTimer = 0.62;
          p.hitCommitted = false;
          p.invulnTimer = 0.85;
          p.swingIndex += 1;
          s.vfx?.beginBladeWake(p.susanooTimer > 0 ? 'susanoo' : p.style);
          soundEngine.playSwing('heavy');
          return;
        }

        if (p.action !== 'idle' && p.actionTimer > 0.14) return;

        const target = acquireTarget();
        if (target && target.pos.distanceTo(p.pos) < 8.0) {
          p.yaw = Math.atan2(target.pos.x - p.pos.x, target.pos.z - p.pos.z);
        }

        if (kind === 'heavy') {
          p.action = 'heavy';
          p.actionDur = 0.64;
          p.actionTimer = 0.64;
          p.hitCommitted = false;
          p.swingIndex += 1;
          const glintPt = p.pos.clone().add(new THREE.Vector3(Math.sin(p.yaw) * 0.7, 1.35, Math.cos(p.yaw) * 0.7));
          s.vfx?.spawnChargeGlint(glintPt, p.susanooTimer > 0 ? 'susanoo' : p.style);
          s.vfx?.beginBladeWake(p.susanooTimer > 0 ? 'susanoo' : p.style);
          soundEngine.playTelegraph();
          soundEngine.playSwing('heavy');
          return;
        }

        if (kind === 'light') {
          p.comboStep = p.comboResetTimer > 0 ? (((p.comboStep % 3) + 1) as 1 | 2 | 3) : 1;
          p.comboResetTimer = 0.95;
          p.action = 'light';
          p.actionDur = p.comboStep === 3 ? 0.44 : 0.36;
          p.actionTimer = p.actionDur;
          p.hitCommitted = false;
          p.swingIndex += 1;
          s.vfx?.beginBladeWake(p.susanooTimer > 0 ? 'susanoo' : p.style);
          soundEngine.playSwing('light');
        }
      };

      s.triggerAction = triggerAction;

      let lastTime = performance.now();
      let hudSyncAccum = 0;

      const animate = (now: number) => {
        if (!mounted) return;
        rafId = requestAnimationFrame(animate);

        const rawDt = Math.min(0.05, Math.max(0.001, (now - lastTime) / 1000));
        lastTime = now;
        s.elapsed += rawDt;

        // Impact flashes & shakes tick even during hitstop freeze
        if (s.inkFlash > 0) s.inkFlash = Math.max(0, s.inkFlash - rawDt);
        if (s.speedLines > 0) s.speedLines = Math.max(0, s.speedLines - rawDt);
        if (s.cameraShake > 0) s.cameraShake = Math.max(0, s.cameraShake - rawDt * 1.8);
        if (s.calloutTimer > 0) {
          s.calloutTimer = Math.max(0, s.calloutTimer - rawDt);
          if (s.calloutTimer <= 0) s.calloutText = null;
        }

        let simDt = rawDt;
        if (s.hitstop > 0) {
          s.hitstop = Math.max(0, s.hitstop - rawDt);
          simDt = 0;
        }

        const p = s.player;
        if (p.invulnTimer > 0) p.invulnTimer = Math.max(0, p.invulnTimer - simDt);
        if (p.parryWindow > 0) p.parryWindow = Math.max(0, p.parryWindow - simDt);
        if (p.susanooTimer > 0) p.susanooTimer = Math.max(0, p.susanooTimer - simDt);
        if (p.hitFlash > 0) p.hitFlash = Math.max(0, p.hitFlash - rawDt);
        if (p.comboResetTimer > 0) p.comboResetTimer = Math.max(0, p.comboResetTimer - simDt);
        if (p.action === 'idle') p.stamina = Math.min(p.maxStamina, p.stamina + 26 * simDt);

        if (s.phase === 'boss_intro') {
          s.bossIntroTimer -= rawDt;
          if (s.bossIntroTimer <= 0) {
            s.phase = 'playing';
          }
        }

        // Player Movement & Combat Simulation
        if (s.phase === 'playing' && simDt > 0) {
          // Camera yaw arrow keys / Q-E optional orbit assist
          if (s.keys.has('KeyQ') && !s.keys.has('ShiftLeft')) {
            /* Q toggles Susanoo cleanly via keydown */
          }

          let moveSpeed = 0;
          if (p.action === 'idle') {
            forwardVec.set(-Math.sin(s.camYaw), 0, -Math.cos(s.camYaw));
            rightVec.set(Math.cos(s.camYaw), 0, -Math.sin(s.camYaw));
            const move = new THREE.Vector3();
            if (s.keys.has('KeyW') || s.keys.has('ArrowUp')) move.add(forwardVec);
            if (s.keys.has('KeyS') || s.keys.has('ArrowDown')) move.sub(forwardVec);
            if (s.keys.has('KeyD') || s.keys.has('ArrowRight')) move.add(rightVec);
            if (s.keys.has('KeyA') || s.keys.has('ArrowLeft')) move.sub(rightVec);
            if (move.lengthSq() > 0.001) {
              move.normalize();
              moveSpeed = 5.4;
              p.pos.addScaledVector(move, moveSpeed * simDt);
              const wantYaw = Math.atan2(move.x, move.z);
              p.yaw = lerpAngle(p.yaw, wantYaw, simDt * 12);
            }
          } else {
            p.actionTimer -= simDt;
            const norm = 1 - Math.max(0, p.actionTimer) / Math.max(0.05, p.actionDur);
            if (p.action === 'dodge') {
              p.pos.addScaledVector(p.dashDir, 11.5 * simDt);
            } else if ((p.action === 'light' || p.action === 'heavy' || p.action === 'execute') && !p.hitCommitted) {
              const threshold = p.action === 'execute' ? 0.36 : p.action === 'heavy' ? 0.30 : 0.28;
              if (norm < threshold) {
                const lunge =
                  p.action === 'heavy'
                    ? p.style === 'agni'
                      ? 5.4
                      : p.style === 'varuna'
                        ? 3.6
                        : 4.5
                    : 2.2;
                p.pos.x += Math.sin(p.yaw) * lunge * simDt;
                p.pos.z += Math.cos(p.yaw) * lunge * simDt;
              }
              if (norm >= threshold) {
                p.hitCommitted = true;
                const blinkOrigin = p.pos.clone();
                if (p.action === 'heavy' && p.style === 'vajra' && p.susanooTimer <= 0) {
                  // Thunderclap & Flash: instant forward blink-dash strike + manga speed lines
                  p.pos.x += Math.sin(p.yaw) * 3.6;
                  p.pos.z += Math.cos(p.yaw) * 3.6;
                  s.speedLines = 0.28;
                } else if (p.action === 'heavy' || p.action === 'execute') {
                  s.speedLines = p.action === 'execute' ? 0.34 : 0.22;
                }
                spawnAttackArc(p.action === 'heavy', p.action === 'execute', blinkOrigin);
                applyMeleeDamage(p.action === 'heavy', p.action === 'execute');
              }
            }
            if (p.actionTimer <= 0) {
              p.action = 'idle';
              p.execTarget = null;
              vfx.endBladeWake();
            }
          }

          // Clamp player inside Sanctum courtyard + resolve pillar collisions
          const rDist = Math.hypot(p.pos.x, p.pos.z);
          if (rDist > world.arenaRadius) {
            p.pos.x *= world.arenaRadius / rDist;
            p.pos.z *= world.arenaRadius / rDist;
          }
          for (const obs of world.obstacles) {
            const dx = p.pos.x - obs.x;
            const dz = p.pos.z - obs.z;
            const d = Math.hypot(dx, dz);
            const minR = obs.radius + 0.48;
            if (d < minR && d > 0.001) {
              p.pos.x = obs.x + (dx / d) * minR;
              p.pos.z = obs.z + (dz / d) * minR;
            }
          }
          p.pos.y = 0;

          // Update Rudra 3D Rig Animation
          rudraRig.root.position.copy(p.pos);
          rudraRig.root.rotation.y = p.yaw;
          rudraRig.setHitFlash(p.hitFlash > 0 ? 1 : 0);

          let rudraClip: RudraClipKey3D = moveSpeed > 0.2 ? 'run' : 'idle';
          let normProg: number | undefined;
          if (p.action === 'dodge') {
            rudraClip = 'dodge';
            normProg = 1 - Math.max(0, p.actionTimer) / p.actionDur;
          } else if (p.action === 'parry') {
            rudraClip = 'block';
            normProg = 1 - Math.max(0, p.actionTimer) / p.actionDur;
          } else if (p.action === 'hurt') {
            rudraClip = 'hurt';
            normProg = 1 - Math.max(0, p.actionTimer) / p.actionDur;
          } else if (p.action === 'heavy') {
            rudraClip = 'heavy';
            normProg = 1 - Math.max(0, p.actionTimer) / p.actionDur;
          } else if (p.action === 'execute') {
            rudraClip = 'cast';
            normProg = 1 - Math.max(0, p.actionTimer) / p.actionDur;
          } else if (p.action === 'light') {
            rudraClip = p.comboStep === 2 ? 'attack2' : p.comboStep === 3 ? 'attack3' : 'attack1';
            normProg = 1 - Math.max(0, p.actionTimer) / p.actionDur;
          }
          rudraRig.playState(rudraClip, normProg, simDt);

          // Sample live 3D Parashu blade segment while swinging
          if (p.action === 'light' || p.action === 'heavy' || p.action === 'execute') {
            rudraRig.getWorldBladeSegment(rootVec, tipVec);
            vfx.pushBladeWakeSample(rootVec, tipVec);
          }

          rudraRig.susanoo.update(
            simDt,
            s.elapsed,
            p.susanooTimer > 0,
            rudraClip,
            normProg,
            typeof normProg === 'number' && (p.action === 'light' || p.action === 'heavy' || p.action === 'execute')
              ? normProg
              : 0
          );

          // Update Enemy & Boss AI
          let wave1Alive = false;
          let wave2Alive = false;
          for (const e of s.enemies) {
            if (e.hitFlashTimer > 0) e.hitFlashTimer = Math.max(0, e.hitFlashTimer - rawDt);
            e.rig.setHitFlash(e.hitFlashTimer > 0 ? 1 : 0);

            if (e.aiState === 'dead') {
              e.aiTimer -= simDt;
              e.rig.playState('death', simDt);
              if (e.aiTimer <= 0) e.rig.root.visible = false;
              continue;
            }
            if (!e.isBoss) wave1Alive = true;
            else wave2Alive = true;

            // Dundubhi stays menacingly idle atop northern dais until Wave 1 guards fall
            if (e.isBoss && s.wave === 1) {
              e.rig.playState('idle', simDt);
              continue;
            }

            const toPlayer = new THREE.Vector3().subVectors(p.pos, e.pos);
            toPlayer.y = 0;
            const dist = toPlayer.length();
            const wantYaw = Math.atan2(toPlayer.x, toPlayer.z);

            if (e.aiState === 'stagger') {
              e.aiTimer -= simDt;
              e.rig.setTelegraphColor(0xffe066);
              e.rig.playState('stagger', simDt);
              if (e.aiTimer <= 0) {
                e.posture = e.maxPosture;
                e.aiState = 'chase';
                e.rig.setTelegraphColor(null);
              }
            } else if (e.aiState === 'recover') {
              e.aiTimer -= simDt;
              e.rig.playState('stagger', simDt);
              if (e.aiTimer <= 0) e.aiState = 'chase';
            } else if (e.aiState === 'windup') {
              e.aiTimer -= simDt;
              e.yaw = lerpAngle(e.yaw, wantYaw, simDt * 8);
              const windProg = 1 - Math.max(0, e.aiTimer) / Math.max(0.1, e.windupDur);
              e.rig.setTelegraphColor(0xff9b28, windProg);
              e.rig.playState('windup', simDt);
              if (e.aiTimer <= 0) {
                e.aiState = 'attack';
                e.aiTimer = 0.42;
                e.attackFired = false;
                e.rig.setTelegraphColor(0xff2c24, 1);
              }
            } else if (e.aiState === 'attack') {
              e.aiTimer -= simDt;
              e.rig.playState('attack', simDt);
              if (!e.attackFired && e.aiTimer <= 0.28) {
                e.attackFired = true;
                e.rig.setTelegraphColor(null);
                if (dist <= e.attackRange + 0.65) {
                  if (p.parryWindow > 0) {
                    // PERFECT GOLDEN DEFLECTION!
                    const clashPt = p.pos
                      .clone()
                      .add(new THREE.Vector3(Math.sin(p.yaw) * 0.9, 1.18, Math.cos(p.yaw) * 0.9));
                    vfx.spawnParryClash(clashPt);
                    world.flashImpactLight(clashPt, 0xffd25a, 24, 9);
                    s.hitstop = 0.11;
                    s.inkFlash = 0.08;
                    s.cameraShake = 0.22;
                    e.posture = Math.max(0, e.posture - 55);
                    if (e.posture <= 0) {
                      e.aiState = 'stagger';
                      e.aiTimer = 3.2;
                      s.calloutText = 'PARRY SHATTER · PRESS [F] EXECUTE';
                    } else {
                      e.aiState = 'recover';
                      e.aiTimer = 0.7;
                      s.calloutText = 'PERFECT PARRY';
                    }
                    s.calloutTimer = 1.5;
                    soundEngine.playSpell('parry');
                  } else if (p.invulnTimer <= 0 && p.susanooTimer <= 0) {
                    p.hp = Math.max(0, p.hp - e.damage);
                    if (p.action !== 'heavy' && p.action !== 'execute') {
                      p.action = 'hurt';
                      p.actionDur = 0.28;
                      p.actionTimer = 0.28;
                    }
                    p.hitFlash = 0.16;
                    s.cameraShake = 0.22;
                    soundEngine.playHit('light');
                    if (p.hp <= 0) {
                      s.phase = 'defeat';
                    }
                  }
                }
              }
              if (e.aiTimer <= 0 && e.aiState === 'attack') {
                e.aiState = 'chase';
                e.cooldown = e.isBoss ? 1.05 : 1.35;
              }
            } else {
              // Chase toward Rudra
              e.cooldown = Math.max(0, e.cooldown - simDt);
              e.yaw = lerpAngle(e.yaw, wantYaw, simDt * 7);
              if (dist > e.attackRange - 0.35) {
                toPlayer.normalize();
                e.pos.addScaledVector(toPlayer, e.moveSpeed * simDt);
                e.pos.y = THREE.MathUtils.lerp(e.pos.y, 0, Math.min(1, simDt * 4));
                e.rig.playState('run', simDt);
              } else {
                e.rig.playState('idle', simDt);
                if (e.cooldown <= 0) {
                  e.aiState = 'windup';
                  e.aiTimer = e.windupDur;
                  soundEngine.playTelegraph();
                }
              }
            }

            e.rig.root.position.copy(e.pos);
            e.rig.root.rotation.y = e.yaw;
          }

          if (s.wave === 1 && !wave1Alive && wave2Alive) {
            s.wave = 2;
            s.phase = 'boss_intro';
            s.bossIntroTimer = 1.9;
            p.action = 'idle';
            p.actionTimer = 0;
            s.calloutText = 'DUNDUBHI AWAKENS';
            s.calloutTimer = 2.4;
            const boss = s.enemies.find((e) => e.isBoss);
            if (boss) boss.rig.playState('roar', 0.016);
            soundEngine.playVoiceBark('dundubhi_intro', { priority: 'high' });
          } else if (s.wave === 2 && !wave2Alive && s.phase === 'playing') {
            s.phase = 'victory';
            s.calloutText = 'SANCTUM CONQUERED';
            s.calloutTimer = 4.0;
          }
        } else if (s.phase === 'title') {
          rudraRig.root.position.copy(p.pos);
          rudraRig.root.rotation.y = p.yaw;
          rudraRig.playState('idle', undefined, rawDt);
          for (const e of s.enemies) {
            e.rig.playState('idle', rawDt);
          }
        }

        // Camera Framing (Hades 2.5D Elevated Isometric Camera + Title / Boss / Execution sweeps)
        let targetCamPos: THREE.Vector3;
        let targetCamLook: THREE.Vector3;

        if (s.phase === 'title') {
          const orbit = Math.sin(s.elapsed * 0.28) * 0.55;
          targetCamPos = new THREE.Vector3(5.6 + orbit, 9.2, 13.8);
          targetCamLook = new THREE.Vector3(0, 1.25, -2.4);
        } else if (s.phase === 'boss_intro') {
          const boss = s.enemies.find((e) => e.isBoss);
          const bp = boss?.pos ?? new THREE.Vector3(0, 0.56, -9.2);
          targetCamPos = new THREE.Vector3(bp.x + 2.8, 4.4, bp.z + 6.8);
          targetCamLook = new THREE.Vector3(bp.x, 1.8, bp.z);
        } else if (p.action === 'execute' && p.execTarget) {
          const mid = p.pos.clone().lerp(p.execTarget.pos, 0.5);
          const sideX = Math.cos(p.yaw);
          const sideZ = -Math.sin(p.yaw);
          targetCamPos = new THREE.Vector3(mid.x + sideX * 3.8 + 1.2, 2.8, mid.z + sideZ * 3.8 + 2.6);
          targetCamLook = new THREE.Vector3(mid.x, 1.15, mid.z);
        } else {
          // Closer 2.5D Hades Isometric Combat Camera (~18-20% hero height so anime cel shading shines!)
          const actionZoom = p.action === 'heavy' || p.action === 'dodge' ? 0.88 : 1.0;
          const isoScale = (p.susanooTimer > 0 ? 1.15 : 1.0) * actionZoom;
          const sinY = Math.sin(s.camYaw);
          const cosY = Math.cos(s.camYaw);
          const horizDist = 8.4 * isoScale;
          const isoHeight = 7.6 * isoScale;
          targetCamPos = new THREE.Vector3(
            p.pos.x + sinY * horizDist,
            isoHeight,
            p.pos.z + cosY * horizDist
          );
          targetCamLook = new THREE.Vector3(
            p.pos.x - sinY * 1.15,
            0.92,
            p.pos.z - cosY * 1.15
          );
        }

        const camLerp = Math.min(1, rawDt * (s.phase === 'title' ? 3.5 : 8.5));
        s.camCurrentPos.lerp(targetCamPos, camLerp);
        s.camCurrentLook.lerp(targetCamLook, camLerp);
        world.camera.position.copy(s.camCurrentPos);
        if (s.cameraShake > 0.005) {
          world.camera.position.x += (Math.random() - 0.5) * s.cameraShake;
          world.camera.position.y += (Math.random() - 0.5) * s.cameraShake * 0.65;
        }
        world.camera.lookAt(s.camCurrentLook);

        world.update(rawDt, s.elapsed, p.pos);
        vfx.update(simDt > 0 ? simDt : rawDt * 0.15, world.camera.position);
        world.render();

        hudSyncAccum += rawDt;
        if (hudSyncAccum >= 0.08) {
          hudSyncAccum = 0;
          const boss = s.wave === 2 ? s.enemies.find((e) => e.isBoss) : null;
          const broken = s.enemies.some((e) => e.aiState === 'stagger' && (!e.isBoss || s.wave === 2));
          setHud({
            phase: s.phase,
            hp: Math.round(p.hp),
            maxHp: p.maxHp,
            stamina: Math.round(p.stamina),
            maxStamina: p.maxStamina,
            astra: Math.round(p.astra),
            style: p.style,
            susanooRemaining: p.susanooTimer,
            bossName: boss && boss.hp > 0 ? boss.name : null,
            bossHp: boss ? Math.round(boss.hp) : 0,
            bossMaxHp: boss ? boss.maxHp : 1,
            bossPosture: boss ? Math.round(boss.posture) : 0,
            bossMaxPosture: boss ? boss.maxPosture : 1,
            canExecute: broken,
            callout: s.calloutText,
            comboCount: s.comboCount,
            wave: s.wave,
            parryFlashAlpha: s.inkFlash > 0 ? 1 : 0,
            speedLinesAlpha: s.speedLines > 0 ? 1 : 0,
          });
        }
      };

      rafId = requestAnimationFrame(animate);
    })();

    const onResize = () => {
      if (!s.world || !container) return;
      s.world.resize(container.clientWidth || window.innerWidth, container.clientHeight || window.innerHeight);
    };

    const onKeyDown = (ev: KeyboardEvent) => {
      s.keys.add(ev.code);
      if (ev.code === 'KeyJ') s.triggerAction('light');
      else if (ev.code === 'KeyK') s.triggerAction('heavy');
      else if (ev.code === 'Space') {
        ev.preventDefault();
        s.triggerAction('dodge');
      } else if (ev.code === 'ShiftLeft' || ev.code === 'ShiftRight') {
        s.triggerAction('parry');
      } else if (ev.code === 'KeyF') {
        s.triggerAction('execute');
      } else if (ev.code === 'Digit1') s.triggerAction('style_1');
      else if (ev.code === 'Digit2') s.triggerAction('style_2');
      else if (ev.code === 'Digit3') s.triggerAction('style_3');
      else if (ev.code === 'Digit4') s.triggerAction('style_4');
      else if (ev.code === 'KeyQ' || ev.code === 'KeyZ') s.triggerAction('susanoo');
      else if (ev.code === 'Enter' && s.phase === 'title') startEncounter();
    };

    const onKeyUp = (ev: KeyboardEvent) => {
      s.keys.delete(ev.code);
    };

    const onMouseDown = (ev: MouseEvent) => {
      if (s.phase !== 'playing') return;
      if (ev.button === 0) s.triggerAction('light');
      else if (ev.button === 2) s.triggerAction('heavy');
    };

    const onMouseMove = (ev: MouseEvent) => {
      if (s.phase !== 'playing') return;
      if (ev.buttons === 1 || document.pointerLockElement === container) {
        s.camYaw -= ev.movementX * 0.0045;
      }
    };

    const onContext = (ev: MouseEvent) => ev.preventDefault();

    window.addEventListener('resize', onResize);
    window.addEventListener('keydown', onKeyDown);
    window.addEventListener('keyup', onKeyUp);
    container.addEventListener('mousedown', onMouseDown);
    window.addEventListener('mousemove', onMouseMove);
    container.addEventListener('contextmenu', onContext);

    return () => {
      mounted = false;
      cancelAnimationFrame(rafId);
      window.removeEventListener('resize', onResize);
      window.removeEventListener('keydown', onKeyDown);
      window.removeEventListener('keyup', onKeyUp);
      container.removeEventListener('mousedown', onMouseDown);
      window.removeEventListener('mousemove', onMouseMove);
      container.removeEventListener('contextmenu', onContext);
      s.vfx?.dispose();
      s.world?.dispose();
    };
  }, [startEncounter]);

  const activeSpec = BREATHING_STYLES[hud.susanooRemaining > 0 ? 'susanoo' : hud.style];
  const hpPct = Math.max(0, Math.min(100, (hud.hp / hud.maxHp) * 100));
  const stamPct = Math.max(0, Math.min(100, (hud.stamina / hud.maxStamina) * 100));

  return (
    <div
      className="relative w-screen h-screen overflow-hidden select-none bg-[#06070d]"
      data-testid="kaliyuga-3d-sanctum"
    >
      {/* Fullscreen Live 3D Three.js Canvas Mount */}
      <div ref={containerRef} className="w-full h-full cursor-crosshair" />

      {/* 2-Frame Demon Slayer Sumi-e Contrast Flash */}
      {hud.parryFlashAlpha > 0 && (
        <div
          className="pointer-events-none fixed inset-0 z-20"
          style={{
            background:
              'radial-gradient(circle at center, rgba(255,255,255,0.28) 0%, rgba(4,4,8,0.85) 78%)',
            mixBlendMode: 'difference',
          }}
        />
      )}

      {/* Screen-Space Manga Radial Speed Lines around outer perimeter */}
      {hud.speedLinesAlpha > 0 && (
        <div
          className="pointer-events-none fixed inset-0 z-20"
          style={{
            background:
              'repeating-conic-gradient(from 0deg at 50% 50%, rgba(255,255,255,0) 0deg 3.2deg, rgba(255,244,214,0.16) 3.2deg 3.65deg, rgba(8,6,18,0.22) 3.65deg 4.1deg)',
            maskImage: 'radial-gradient(circle at center, transparent 52%, black 96%)',
            WebkitMaskImage: 'radial-gradient(circle at center, transparent 52%, black 96%)',
          }}
        />
      )}

      {/* Subtle Atmospheric Edge Framing */}
      <div
        className="pointer-events-none fixed inset-0 z-10"
        style={{
          background:
            'radial-gradient(ellipse at center, rgba(0,0,0,0) 64%, rgba(14,16,32,0.38) 100%)',
        }}
      />

      {/* Minimal Top-Right Controls (No Boxy Yellow Clutter) */}
      <div className="fixed top-4 right-5 z-30 flex items-center gap-3 text-[11px] tracking-[0.18em] text-[#9aa4bd]">
        <button
          onClick={() => {
            setMuted((m) => {
              const next = !m;
              soundEngine.setMuted(next);
              return next;
            });
          }}
          className="px-2.5 py-1 border border-white/10 bg-black/45 hover:border-amber-500/40 hover:text-amber-200 transition"
        >
          {muted ? 'AUDIO OFF' : 'AUDIO ON'}
        </button>
        <Link
          href="/legacy"
          className="px-2.5 py-1 border border-white/10 bg-black/45 hover:border-amber-500/40 hover:text-amber-200 transition"
        >
          LEGACY 2.5D
        </Link>
      </div>

      {/* Live 3D Title Overlay */}
      {hud.phase === 'title' && (
        <div className="fixed inset-0 z-30 flex flex-col justify-between p-10 md:p-16 pointer-events-none">
          <div className="max-w-xl mt-6">
            <p className="text-[11px] tracking-[0.42em] text-amber-400/80 uppercase mb-3">
              Act I Reference Sanctum · Kurukshetra
            </p>
            <h1 className="font-serif text-5xl md:text-7xl tracking-[0.14em] text-stone-100 drop-shadow-[0_6px_28px_rgba(0,0,0,0.95)]">
              KALIYUGA
            </h1>
            <p className="text-sm md:text-base tracking-[0.34em] text-red-400/90 mt-2 uppercase">
              The Bleeding Crown
            </p>
            <p className="text-xs md:text-sm text-stone-200/95 mt-6 max-w-md leading-relaxed drop-shadow-[0_2px_10px_rgba(0,0,0,0.85)]">
              Step into the Wisteria-Twilight Courtyard. Read enemy floor sigils, deflect blades, unleash Breathing Arts, and shatter Dundubhi beneath the Dusk Eclipse.
            </p>
          </div>

          <div className="pointer-events-auto flex items-center gap-5">
            <button
              data-testid="enter-sanctum-btn"
              onClick={startEncounter}
              className="px-8 py-3.5 bg-gradient-to-r from-[#7f1612] to-[#3a0a0c] border border-amber-400/50 text-amber-100 text-xs tracking-[0.32em] uppercase hover:border-amber-300 hover:brightness-125 transition shadow-[0_0_32px_rgba(180,35,20,0.45)]"
            >
              Enter The Sanctum
            </button>
          </div>
        </div>
      )}

      {/* Sleek Sekiro / Arkham Minimal Edge HUD */}
      {(hud.phase === 'playing' || hud.phase === 'boss_intro') && (
        <>
          {/* Top-Left Prana, Stamina & Active Elemental Crest */}
          <div className="fixed top-6 left-7 z-30 pointer-events-none flex items-center gap-4">
            <div className="w-11 h-11 rounded-full border border-amber-400/45 bg-black/65 flex items-center justify-center shadow-[0_0_20px_rgba(0,0,0,0.8)]">
              <span
                className="text-base font-bold"
                style={{ color: `#${activeSpec.midHex.toString(16).padStart(6, '0')}` }}
              >
                {activeSpec.sanskrit}
              </span>
            </div>

            <div className="w-56">
              <div className="flex justify-between text-[10px] tracking-[0.24em] text-stone-300/90 mb-1">
                <span>PRANA</span>
                <span>{hud.hp}</span>
              </div>
              <div className="h-2 bg-black/75 border border-white/15 overflow-hidden">
                <div
                  className="h-full bg-gradient-to-r from-[#8c1317] via-[#c72026] to-[#ef4838] transition-all duration-100"
                  style={{ width: `${hpPct}%` }}
                />
              </div>
              <div className="h-1 bg-black/65 mt-1.5 overflow-hidden">
                <div
                  className="h-full bg-amber-300/80 transition-all duration-75"
                  style={{ width: `${stamPct}%` }}
                />
              </div>
              <div className="mt-1.5 text-[10px] tracking-[0.24em] text-stone-400/85">
                {activeSpec.label}
                {hud.susanooRemaining > 0 && (
                  <span className="ml-2 text-amber-300">{hud.susanooRemaining.toFixed(1)}s</span>
                )}
              </div>
            </div>
          </div>

          {/* Boss Sekiro-Style Centered Thin HP + Posture Bar */}
          {hud.bossName && (
            <div className="fixed top-6 left-1/2 -translate-x-1/2 z-30 pointer-events-none w-[min(460px,78vw)] text-center">
              <p className="text-[11px] tracking-[0.34em] text-stone-200/95 mb-1.5 uppercase drop-shadow">
                {hud.bossName}
              </p>
              <div className="h-1.5 bg-black/80 border border-white/15 overflow-hidden">
                <div
                  className="h-full bg-gradient-to-r from-[#7f1215] to-[#e02d26] transition-all duration-150"
                  style={{ width: `${Math.max(0, (hud.bossHp / hud.bossMaxHp) * 100)}%` }}
                />
              </div>
              <div className="h-1 bg-black/70 mt-1 flex justify-center">
                <div
                  className="h-full bg-amber-400 transition-all duration-100"
                  style={{
                    width: `${Math.max(
                      0,
                      ((hud.bossMaxPosture - hud.bossPosture) / hud.bossMaxPosture) * 100
                    )}%`,
                  }}
                />
              </div>
            </div>
          )}

          {/* Dynamic Center Combat Callout or Execution Prompt */}
          {(hud.canExecute || hud.callout) && (
            <div className="fixed top-24 left-1/2 -translate-x-1/2 z-30 pointer-events-none text-center">
              {hud.canExecute ? (
                <div className="px-4 py-1 border border-amber-400/60 bg-black/70 text-amber-200 text-xs tracking-[0.32em] uppercase">
                  [F] Execute Broken Foe
                </div>
              ) : (
                <div className="text-xs tracking-[0.35em] text-stone-200/85 uppercase drop-shadow-[0_2px_10px_rgba(0,0,0,0.95)]">
                  {hud.callout}
                </div>
              )}
            </div>
          )}

          {/* Quiet Translucent Bottom Key Legend */}
          <div className="fixed bottom-4 left-1/2 -translate-x-1/2 z-30 pointer-events-none text-[10px] tracking-[0.22em] text-stone-400/75 whitespace-nowrap bg-black/35 px-4 py-1.5 border border-white/5">
            WASD Move · LMB/J Strike · RMB/K Heavy · SHIFT Parry · SPACE Dash · 1-4 Style · Q Bhairava · F Execute
          </div>
        </>
      )}

      {/* Victory / Defeat Clean Outcome */}
      {(hud.phase === 'victory' || hud.phase === 'defeat') && (
        <div className="fixed inset-0 z-40 flex flex-col items-center justify-center bg-black/72 backdrop-blur-[2px]">
          <p className="text-xs tracking-[0.38em] text-amber-400/80 uppercase mb-2">
            Kurukshetra Trial
          </p>
          <h2 className="font-serif text-4xl md:text-6xl tracking-[0.18em] text-stone-100 mb-6">
            {hud.phase === 'victory' ? 'SANCTUM CLEANSED' : 'CROWN SHATTERED'}
          </h2>
          <button
            onClick={() => simRef.current.restart()}
            className="px-7 py-3 border border-amber-400/50 bg-[#521012]/80 text-amber-100 text-xs tracking-[0.3em] uppercase hover:brightness-125 transition"
          >
            Fight Again
          </button>
        </div>
      )}
    </div>
  );
}
