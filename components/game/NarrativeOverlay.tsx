'use client';

import React, { useId, useState } from 'react';
import {
  DUNDUBHI_DIALOGUE,
  FERRY_1_SCRIPT,
  getLanternLightState,
  LookObjectSpec,
  PROLOGUE_SCROLLS,
  SANJAYA_CORRECTIONS,
  SHARD_1_MEMORY_SCRIPT,
  SliceStageId,
  StoryMemoryFlags,
  VRIKODARA_DIALOGUE,
} from '@/engine/v7StoryEngine';
import { GAME_ASSETS } from '@/lib/game/assets';
import {
  ASTRA_MANIFESTATION_MATRIX,
  ASTRA_METADATA,
  CombatDifficulty,
  DIFFICULTY_MODIFIERS,
  RunSummaryStats,
} from '@/lib/game/astraEngine';

interface NarrativeOverlayProps {
  stage: SliceStageId;
  storyFlags: StoryMemoryFlags;
  activeLookModal: LookObjectSpec | null;
  isDebugMode?: boolean;
  difficulty?: CombatDifficulty;
  onChangeDifficulty?: (diff: CombatDifficulty) => void;
  lastRunSummary?: RunSummaryStats | null;
  hubBoatDrawerOpen?: boolean;
  onSetHubBoatDrawer?: (open: boolean) => void;
  onCloseLookModal: () => void;
  onAdvanceStage: (nextStage: SliceStageId, updatedFlags?: Partial<StoryMemoryFlags>) => void;
  onOpenShrine: () => void;
  onStartAct1Run: (startChamberIndex?: number) => void;
  onCompleteSlice?: () => void;
}

function VrikodaraPortrait({ alt, className }: { alt: string; className: string }) {
  const matteId = useId();
  return (
    <>
      <svg width="0" height="0" aria-hidden="true" className="absolute">
        <defs>
          <filter id={matteId} colorInterpolationFilters="sRGB">
            <feColorMatrix type="matrix" values="1 0 0 0 0  0 1 0 0 0  0 0 1 0 0  4 -4 0 1 0" />
          </filter>
        </defs>
      </svg>
      <span className={`inline-block overflow-hidden bg-[#211216] ${className}`}>
        <img
          src={GAME_ASSETS.portraits.vrikodara}
          alt={alt}
          className="h-full w-full object-cover object-top"
          style={{ filter: `url("#${matteId}")` }}
        />
      </span>
    </>
  );
}

function VrikodaraDialogue() {
  const [lineIndex, setLineIndex] = useState(0);
  const lines = VRIKODARA_DIALOGUE.preFight;
  const line = lines[lineIndex];
  return (
    <div className="space-y-3">
      <div aria-live="polite" className="flex min-h-24 items-start gap-3 border-l border-[#b96d53] py-2 pl-4 text-sm leading-relaxed text-[#f2e6d0]">
        {line.speaker.includes('RUDRA') ? (
          <img src={GAME_ASSETS.portraits.rudra} alt="" className="size-12 shrink-0 object-cover" />
        ) : (
          <VrikodaraPortrait alt="" className="size-12 shrink-0" />
        )}
        <div>
          <div className="mb-1 font-display text-[#ffba78]">{line.speaker}</div>
          <p>{line.text}</p>
        </div>
      </div>
      <div className="flex items-center gap-3 text-xs text-[#d8c6ad]">
        <button type="button" disabled={lineIndex === 0} onClick={() => setLineIndex(lineIndex - 1)}
          className="px-2 py-1 hover:text-white disabled:opacity-40">Previous</button>
        <span aria-label={`Line ${lineIndex + 1} of ${lines.length}`}>{lineIndex + 1} / {lines.length}</span>
        <button type="button" disabled={lineIndex === lines.length - 1} onClick={() => setLineIndex(lineIndex + 1)}
          className="px-2 py-1 hover:text-white disabled:opacity-40">Next</button>
      </div>
    </div>
  );
}

export function NarrativeOverlay({
  stage,
  storyFlags,
  activeLookModal,
  isDebugMode = false,
  difficulty = 'normal',
  onChangeDifficulty,
  lastRunSummary,
  hubBoatDrawerOpen,
  onSetHubBoatDrawer,
  onCloseLookModal,
  onAdvanceStage,
  onOpenShrine,
  onStartAct1Run,
  onCompleteSlice,
}: NarrativeOverlayProps) {
  const [scrollIndex, setScrollIndex] = useState(0);
  const [openingSceneStep, setOpeningSceneStep] = useState<1 | 2 | 3 | 4>(1);
  const [hillLookAttempted, setHillLookAttempted] = useState(false);
  const [brahmashiraFired, setBrahmashiraFired] = useState(false);
  const [showAstraMatrix, setShowAstraMatrix] = useState(false);
  const [localBoatDrawerOpen, setLocalBoatDrawerOpen] = useState(false);
  const [ferryChoiceId, setFerryChoiceId] = useState<'silence' | 'ask_ila' | 'apologize' | null>(
    storyFlags.ferry1Choice
  );

  const isBoatDrawerOpen = hubBoatDrawerOpen ?? localBoatDrawerOpen;
  const setBoatDrawerOpen = (open: boolean) => {
    setLocalBoatDrawerOpen(open);
    onSetHubBoatDrawer?.(open);
  };

  const lantern = getLanternLightState(storyFlags);

  // 1. In-Combat / In-World [E] LOOK Inspection Banner (Pauses nothing in simulation, pure room-tone overlay)
  if (activeLookModal) {
    return (
      <div className="fixed inset-x-0 bottom-20 z-40 flex justify-center px-4 pointer-events-auto">
        <div className="w-full max-w-2xl bg-[#0b090c]/96 border-2 border-[#d4a548] shadow-[0_18px_60px_rgba(0,0,0,0.95)] p-5 space-y-3">
          <div className="flex items-center justify-between border-b border-[#c89d46]/30 pb-2">
            <div>
              <div className="text-[10px] font-mono-num tracking-[0.25em] text-[#e6be6a] uppercase">
                {activeLookModal.subtitle} · ROOM TONE ONLY
              </div>
              <h3 className="font-display text-lg font-bold text-[#fff6e8]">
                {activeLookModal.title}
              </h3>
            </div>
            <span className="px-2.5 py-1 text-[10px] font-mono-num bg-[#1f1810] border border-[#f5c451]/50 text-[#f5c451]">
              +{activeLookModal.karmaReward} ASHEN KARMA · THREAD RECORDED ({storyFlags.looks.length}/6)
            </span>
          </div>

          <p className="text-xs md:text-sm text-[#e0d4c0] leading-relaxed italic">
            {activeLookModal.observation}
          </p>

          {activeLookModal.savitriComment && (
            <div className="p-3 bg-[#161214] border-l-2 border-[#f5b952] text-xs text-[#f5dca0] flex items-center gap-3">
              <img
                src={GAME_ASSETS.portraits.savitri}
                alt="Savitri"
                className="w-11 h-11 object-cover border border-[#f5b952]/60 shrink-0"
              />
              <div>
                <strong className="text-[#f5b952] tracking-wider uppercase mr-2">SAVITRI:</strong>
                {activeLookModal.savitriComment}
              </div>
            </div>
          )}

          <div className="flex items-center justify-between pt-1">
            <span className="text-[10px] font-mono-num text-[#9c917e]">
              {storyFlags.looks.length >= 3
                ? 'SPARROW MEMORY UNLOCKED: Enough Looks gathered to bandage the sparrow’s wing.'
                : `Look at ${Math.max(0, 3 - storyFlags.looks.length)} more artifacts to complete the Shishira thread.`}
            </span>
            <button
              type="button"
              onClick={onCloseLookModal}
              className="px-4 py-1.5 bg-[#d4a548] hover:bg-[#e5b95c] text-[#090807] font-bold text-xs tracking-wider uppercase cursor-pointer"
            >
              [E / ESC] STEP BACK
            </button>
          </div>
        </div>
      </div>
    );
  }

  if (stage === 'combat_arena') return null;

  // ==========================================================================
  // STAGE 1: THE FIVE-SCROLL PROLOGUE (Section 7)
  // ==========================================================================
  if (stage === 'prologue_scrolls') {
    const scroll = PROLOGUE_SCROLLS[scrollIndex] || PROLOGUE_SCROLLS[0];
    return (
      <div className="fixed inset-0 z-50 bg-[#070506] flex flex-col justify-between p-6 md:p-12 overflow-y-auto select-none">
        <div className="max-w-5xl w-full mx-auto flex items-center justify-between border-b border-[#c89d46]/30 pb-3">
          <div className="flex items-center gap-3">
            <span className="w-2.5 h-2.5 rotate-45 bg-[#d4a548]" />
            <span className="font-mono-num text-xs tracking-[0.26em] text-[#e6be6a] uppercase">
              PROLOGUE · {scroll.roman} · {scroll.sanskritSubtitle}
            </span>
          </div>
          <button
            type="button"
            onClick={() =>
              onAdvanceStage('vaitarani_hub', {
                prologueCompleted: true,
                openingCompleted: true,
              })
            }
            className="text-xs font-mono-num text-[#a99e8b] hover:text-[#f5c451] uppercase tracking-wider cursor-pointer"
          >
            [SKIP TO VAITARANI BOAT HUB →]
          </button>
        </div>

        <div className="max-w-5xl w-full mx-auto my-auto grid grid-cols-1 lg:grid-cols-12 gap-8 items-center py-6">
          {/* Animated Cutscene Video / Scroll Plate (cycles through all 5 cutsceneVideos) */}
          <div className="lg:col-span-6 relative border-2 border-[#c89d46]/60 bg-[#120e10] shadow-[0_20px_70px_rgba(0,0,0,0.95)] overflow-hidden">
            <img
              src={scroll.artAssetUrl}
              alt={scroll.title}
              className="w-full h-72 md:h-96 object-cover contrast-115 brightness-95"
            />
            {(() => {
              const scrollVideos = [
                GAME_ASSETS.cutsceneVideos.cloudsStarry,
                GAME_ASSETS.cutsceneVideos.cosmicManifest,
                GAME_ASSETS.cutsceneVideos.burningFortress,
                GAME_ASSETS.cutsceneVideos.cameraSpace,
                GAME_ASSETS.cutsceneVideos.rudraAmidstFire,
              ];
              const vUrl = scrollVideos[scrollIndex % scrollVideos.length];
              return (
                <video
                  key={vUrl}
                  autoPlay
                  loop
                  muted
                  playsInline
                  poster={scroll.artAssetUrl}
                  src={vUrl}
                  className="absolute inset-0 w-full h-full object-cover contrast-115 brightness-90"
                />
              );
            })()}
            <div
              className="absolute inset-0 pointer-events-none"
              style={{
                background:
                  'linear-gradient(180deg, rgba(10,8,6,0.25) 0%, rgba(10,8,6,0.1) 55%, rgba(10,8,6,0.92) 100%)',
              }}
            />
            <div className="absolute bottom-3 left-4 right-4 text-[11px] text-[#d8ccb8] italic">
              {scroll.visualDirection}
            </div>
          </div>

          {/* Scroll Narration & Script */}
          <div className="lg:col-span-6 space-y-5">
            <div>
              <div className="text-xs font-mono-num tracking-[0.28em] text-[#d4a548] uppercase">
                {scroll.roman}
              </div>
              <h2 className="font-display text-3xl md:text-4xl font-bold text-[#f7efe0] tracking-wide mt-1">
                {scroll.title}
              </h2>
            </div>

            <div className="p-4 bg-[#141012] border-l-2 border-[#d4a548] text-sm md:text-base text-[#f2e6d0] leading-relaxed flex items-start gap-3.5">
              <img
                src={GAME_ASSETS.portraits.sanjaya}
                alt="Sanjaya the Blind Chronicler"
                className="w-14 h-14 object-cover border border-[#d4a548]/65 shrink-0 mt-0.5"
              />
              <div>
                <div className="text-[10px] font-mono-num tracking-[0.22em] text-[#d4a548] uppercase mb-1">
                  SANJAYA (THE BLIND CHRONICLER)
                </div>
                {scroll.sanjayaNarration}
              </div>
            </div>

            <div className="space-y-3">
              {scroll.dialogueLines.map((line, idx) => (
                <div
                  key={idx}
                  className="p-3.5 bg-[#0e0b0d] border border-[#c89d46]/25 text-xs md:text-sm text-[#dfd3be]"
                >
                  <strong className="text-[#f5c451] font-mono-num tracking-wider uppercase mr-2">
                    {line.speaker}:
                  </strong>
                  <span>{line.text}</span>
                </div>
              ))}
            </div>

            <div className="flex flex-wrap items-center justify-between gap-3 pt-3">
              <div className="flex items-center gap-2">
                {PROLOGUE_SCROLLS.map((s, idx) => (
                  <button
                    key={s.id}
                    type="button"
                    onClick={() => setScrollIndex(idx)}
                    className={`w-8 h-2 transition-colors cursor-pointer ${
                      idx === scrollIndex ? 'bg-[#f5c451]' : 'bg-[#2a2326]'
                    }`}
                  />
                ))}
              </div>

              <div className="flex items-center gap-3">
                {scrollIndex > 0 && (
                  <button
                    type="button"
                    onClick={() => setScrollIndex((i) => Math.max(0, i - 1))}
                    className="px-4 py-2.5 bg-[#171316] border border-[#c89d46]/40 text-xs font-bold text-[#e0d4c0] uppercase tracking-wider cursor-pointer"
                  >
                    ← PREVIOUS
                  </button>
                )}
                {scrollIndex < PROLOGUE_SCROLLS.length - 1 ? (
                  <button
                    type="button"
                    onClick={() => setScrollIndex((i) => i + 1)}
                    className="px-6 py-2.5 bg-[#d4a548] hover:bg-[#e5b95c] text-[#090807] font-bold text-xs uppercase tracking-[0.16em] cursor-pointer"
                  >
                    NEXT SCROLL →
                  </button>
                ) : (
                  <button
                    type="button"
                    onClick={() => {
                      setOpeningSceneStep(1);
                      setBrahmashiraFired(false);
                      onAdvanceStage('opening_hill', {
                        prologueCompleted: true,
                      });
                    }}
                    className="px-6 py-2.5 bg-gradient-to-r from-[#b81d2a] to-[#d96b26] text-[#fff8eb] font-bold text-xs uppercase tracking-[0.16em] border border-[#f5c451] cursor-pointer"
                  >
                    ENTER THE 4-SCENE PLAYABLE OPENING →
                  </button>
                )}
              </div>
            </div>
          </div>
        </div>

        <div className="max-w-5xl w-full mx-auto text-center text-[11px] font-mono-num text-[#8f8472]">
          SECTION 7 · TEMPLE WALL SCROLLS IN DARK GOLD &amp; ASH
        </div>
      </div>
    );
  }

  // ==========================================================================
  // STAGE 2: THE 4-SCENE PLAYABLE OPENING (Section 8)
  // ==========================================================================
  if (stage === 'opening_hill') {
    const openingSceneVideos: Record<1 | 2 | 3 | 4, string> = {
      1: GAME_ASSETS.cutsceneVideos.rudraAmidstFire,
      2: GAME_ASSETS.cutsceneVideos.burningFortress,
      3: GAME_ASSETS.cutsceneVideos.cosmicManifest,
      4: GAME_ASSETS.cutsceneVideos.cloudsStarry,
    };
    const openingPosters = {
      1: GAME_ASSETS.scrolls.scroll2ChildAndMani,
      2: GAME_ASSETS.scrolls.scroll5FallOfFather,
      3: GAME_ASSETS.scrolls.scroll5FallOfFather,
      4: PROLOGUE_SCROLLS[0].artAssetUrl,
    };
    return (
      <div
        className={`fixed inset-0 z-50 flex flex-col justify-between p-6 md:p-12 overflow-y-auto transition-colors duration-700 ${
          brahmashiraFired && openingSceneStep === 2
            ? 'bg-[#f7f4eb] text-[#120e10]'
            : 'bg-[#060508] text-[#f5ebd6]'
        }`}
      >
        <img
          src={GAME_ASSETS.chambers.vaitaraniAshHub}
          alt=""
          className="fixed inset-0 w-full h-full object-cover opacity-25 pointer-events-none"
        />
        <video
          key={openingSceneVideos[openingSceneStep]}
          autoPlay
          loop
          muted
          playsInline
          poster={openingPosters[openingSceneStep]}
          src={openingSceneVideos[openingSceneStep]}
          className="fixed inset-0 w-full h-full object-cover opacity-30 pointer-events-none"
        />
        <div className="relative z-10 max-w-4xl w-full mx-auto border-b border-[#c89d46]/30 pb-3 flex flex-wrap items-center justify-between gap-2">
          <span className="font-mono-num text-xs tracking-[0.24em] text-[#d4a548] uppercase">
            SECTION 8 · 4-SCENE PLAYABLE OPENING · SCENE {openingSceneStep} OF 4
          </span>
          <div className="flex items-center gap-2">
            {[1, 2, 3, 4].map((sc) => (
              <button
                key={sc}
                type="button"
                onClick={() => {
                  setOpeningSceneStep(sc as 1 | 2 | 3 | 4);
                  setBrahmashiraFired(sc >= 3);
                }}
                className={`px-2 py-0.5 text-[10px] font-mono-num border cursor-pointer ${
                  openingSceneStep === sc
                    ? 'bg-[#d4a548] text-[#090807] border-[#ffd86b] font-bold'
                    : 'bg-[#141016] text-[#a99e8b] border-[#c89d46]/30'
                }`}
              >
                SCENE {sc}
              </button>
            ))}
          </div>
        </div>

        {openingSceneStep === 1 && (
          <div className="max-w-4xl w-full mx-auto my-auto space-y-6">
            <div className="text-xs font-mono-num tracking-[0.25em] text-[#ff7b54] uppercase">
              SCENE 1 OF 4 · HEAVEN’S GATE RAMPAGE (THE MANI AT FULL POWER)
            </div>
            <h2 className="font-display text-3xl md:text-5xl font-bold tracking-wide uppercase">
              The Boy Who Was Forged as an Astra
            </h2>
            <p className="text-sm md:text-base text-[#cfc2ae] leading-relaxed">
              With all six shards of the <strong>Mani</strong> whole in your brow, you tear
              through the outer bronze barricades on the Eighteenth Night. Every swing of your
              Bloodforged Parashu crackles with Agni, Vayu, and Vajra at once. You do not tire. You
              do not bleed. You have been taught only one truth by your father{' '}
              <strong>Kaala-Chakra</strong>: a weapon does not ask who stands behind the gate.
            </p>
            <div className="grid grid-cols-1 sm:grid-cols-3 gap-3 text-xs font-mono-num">
              <div className="p-3.5 bg-[#141016] border border-[#ff5e36]/45">
                <div className="text-[#ff8a66] font-bold">AGNEYASTRA [Q] UNLOCKED</div>
                <div className="text-[#bfb29e] mt-1">
                  Scorches the barricades into molten slag craters.
                </div>
              </div>
              <div className="p-3.5 bg-[#141016] border border-[#38bdf8]/45">
                <div className="text-[#63f2ff] font-bold">VAYAVYASTRA [E] UNLOCKED</div>
                <div className="text-[#bfb29e] mt-1">
                  Cyclone currents scatter arrows and fan the flames.
                </div>
              </div>
              <div className="p-3.5 bg-[#141016] border border-[#ffd86b]/45">
                <div className="text-[#ffd86b] font-bold">VAJRASTRA [R] UNLOCKED</div>
                <div className="text-[#bfb29e] mt-1">
                  Sky-splitting thunder shatters every bronze shield in one blow.
                </div>
              </div>
            </div>
            <div className="flex justify-end">
              <button
                type="button"
                onClick={() => setOpeningSceneStep(2)}
                className="px-6 py-2.5 bg-[#d4a548] hover:bg-[#e5b95c] text-[#090807] font-bold text-xs tracking-[0.16em] uppercase cursor-pointer"
              >
                ASCEND THE RIDGE ABOVE THE SHISHIRA (SCENE 2) →
              </button>
            </div>
          </div>
        )}

        {openingSceneStep === 2 && (
          <div className="max-w-4xl w-full mx-auto my-auto space-y-6">
            <div className="text-xs font-mono-num tracking-[0.25em] text-[#f5c451] uppercase">
              SCENE 2 OF 4 · TWO HUNDRED PACES ABOVE THE CITADEL (LOOK BLOCKED)
            </div>
            <h2 className="font-display text-3xl md:text-5xl font-bold tracking-wide uppercase">
              The Night of Ash (As Rudra Remembers It)
            </h2>

            <p className="text-sm md:text-base text-[#cfc2ae] leading-relaxed">
              Below the ridge stands a black silhouette of walls. Two hundred paces away, small
              lamps flicker in a hundred windows. A child laughs in the dark, too far to see. Beside
              you stands your father <strong>Kaala-Chakra</strong>, pointing toward the shrouded
              body of a soldier he claims is your brother Nachiketa.
            </p>

            <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
              <div className="p-4 bg-[#120f14] border border-[#c89d46]/35 space-y-2 text-xs md:text-sm text-[#f5ebd6]">
                <div>
                  <strong className="text-[#f5c451]">RUDRA:</strong> “Father? Who is inside?”
                </div>
                <div>
                  <strong className="text-[#ff7b54]">KAALA-CHAKRA:</strong> “Killers. The gods took
                  Nachiketa. Burn them all.”
                </div>
                <div>
                  <strong className="text-[#f5c451]">RUDRA:</strong> “I see lights in the windows.”
                </div>
                <div>
                  <strong className="text-[#ff7b54]">KAALA-CHAKRA:</strong> “Watchfires.”
                </div>
              </div>

              <div className="p-4 bg-[#120f14] border border-[#c89d46]/25 flex flex-col justify-between text-[#f5ebd6]">
                <div className="text-xs text-[#a99e8b]">
                  The path down the hill is two hundred paces. In the Vow ending, this path will
                  open. Tonight, Rudra is fifteen years of obedience.
                </div>

                {hillLookAttempted && (
                  <div className="my-2 p-2.5 bg-[#241316] border border-[#ff4d5e]/50 text-xs text-[#ff9ea8] font-mono-num">
                    [LOOK BLOCKED]: The path down the hill is an invisible wall. “A weapon does not
                    ask. It strikes.”
                  </div>
                )}

                <div className="flex flex-wrap items-center gap-3 pt-3">
                  <button
                    type="button"
                    onClick={() => setHillLookAttempted(true)}
                    className="px-4 py-2 bg-[#1b1820] border border-[#5a5266] text-xs font-mono-num text-[#9c917e] cursor-pointer"
                  >
                    [E] WALK DOWN &amp; LOOK (200 PACES)
                  </button>

                  <button
                    type="button"
                    onClick={() => {
                      setBrahmashiraFired(true);
                      setOpeningSceneStep(3);
                    }}
                    className="px-6 py-2.5 bg-gradient-to-r from-[#c82333] via-[#ff6a2b] to-[#fff6e0] text-[#090807] font-bold text-xs tracking-[0.16em] uppercase cursor-pointer"
                  >
                    [LMB] FIRE THE BRAHMASHIRA (WHITE FIRE) →
                  </button>
                </div>
              </div>
            </div>
          </div>
        )}

        {openingSceneStep === 3 && (
          <div className="max-w-4xl w-full mx-auto my-auto space-y-6 bg-[#0d0a0e] text-[#f5ebd6] p-8 border-2 border-[#f5c451] shadow-[0_0_90px_rgba(255,248,224,0.45)]">
            <div className="text-xs font-mono-num tracking-[0.26em] text-[#f5c451] uppercase">
              SCENE 3 OF 4 · UNWINNABLE DUEL WITH THE PRESERVER · FORTY THOUSAND SOULS
            </div>
            <h3 className="font-display text-2xl md:text-4xl font-bold text-[#fff8eb]">
              The Preserver Arrives Too Late
            </h3>
            <p className="text-sm text-[#d8ccb8] leading-relaxed">
              The Brahmashira burns the citadel into silent white ash. The Mani in your brow drinks
              all forty thousand souls at once. Through the smoke, <strong>the Preserver</strong>{' '}
              descends—calm, his hands open, never attacking, only blocking your strikes.
            </p>
            <div className="p-4 bg-[#161218] border-l-2 border-[#5ce6ff] space-y-2 text-xs md:text-sm">
              <div className="text-[#ffd86b] font-semibold">
                SUBTLE VISUAL CLUE: Behind you, Time is held for one breath. Kaala-Chakra whispers
                “Run” and falls to the ground <u>before</u> the Preserver’s hand even moves.
              </div>
              <div className="flex items-center gap-3 py-1">
                <img
                  src={GAME_ASSETS.portraits.preserver}
                  alt="The Preserver"
                  className="w-12 h-12 object-cover border border-[#5ce6ff]/60 shrink-0"
                />
                <div>
                  <strong className="text-[#5ce6ff]">THE PRESERVER:</strong> “Rudra. Go and look.”
                </div>
              </div>
              <div className="text-[#d4a548]">
                You do not hear him. You lunge. The Preserver reaches to your brow, tears the Mani
                out, and shatters it into <strong>six shards</strong> to free the souls. Instead,
                the souls cling to the shards—and to you.
              </div>
            </div>

            <div className="flex justify-end pt-2">
              <button
                type="button"
                onClick={() => setOpeningSceneStep(4)}
                className="px-7 py-3 bg-[#5ce6ff] hover:bg-[#82edff] text-[#090807] font-bold text-xs tracking-[0.18em] uppercase cursor-pointer"
              >
                FALL THREE THOUSAND YEARS INTO THE VAITARANI (SCENE 4) →
              </button>
            </div>
          </div>
        )}

        {openingSceneStep === 4 && (
          <div className="max-w-4xl w-full mx-auto my-auto space-y-6 bg-[#0b090e] text-[#f5ebd6] p-8 border-2 border-[#d4a548]">
            <div className="text-xs font-mono-num tracking-[0.26em] text-[#f5b952] uppercase">
              SCENE 4 OF 4 · AWAKENING BY SAVITRI’S LANTERN ON THE VAITARANI
            </div>
            <h3 className="font-display text-2xl md:text-4xl font-bold text-[#fff8eb]">
              The Hollow in the Brow &amp; The Suvarna Lullaby
            </h3>
            <p className="text-sm text-[#d8ccb8] leading-relaxed">
              Three thousand years pass beneath the black current. When you open your eyes, a
              single warm brass lantern sways above the prow of a ferryboat. The Mani is gone from
              your forehead; in its place is a scarred hollow that hums a three-note lullaby you
              cannot name.
            </p>
            <div className="flex justify-end">
              <button
                type="button"
                onClick={() =>
                  onAdvanceStage('vaitarani_hub', {
                    openingCompleted: true,
                  })
                }
                className="px-7 py-3 bg-[#d4a548] hover:bg-[#e5b95c] text-[#090807] font-bold text-xs tracking-[0.18em] uppercase cursor-pointer"
              >
                STEP ONTO SAVITRI’S BOAT HUB →
              </button>
            </div>
          </div>
        )}

        <div className="max-w-4xl w-full mx-auto text-center text-[11px] font-mono-num text-[#8f8472]">
          “VISHNU NEVER TOUCHED HIM. TIME WAS HELD FOR ONE BREATH SO IT LOOKED THAT WAY.”
        </div>
      </div>
    );
  }

  // ==========================================================================
  // STAGE 3: THE WALKABLE 2.5D HUB — VAITARANI SIMPLE ASH SHORE
  // ==========================================================================
  if (stage === 'vaitarani_hub' || stage === 'opening_wake') {
    const foldedPageLooked = storyFlags.looks.includes('boat_folded_page');
    return (
      <div
        data-testid="vaitarani-ash-hub"
        className="fixed inset-0 z-30 pointer-events-none flex flex-col justify-between p-4 md:p-6 select-none"
      >
        {/* Top Sanctuary Bar (Compact, non-blocking) */}
        <div className="pointer-events-auto max-w-6xl w-full mx-auto flex flex-wrap items-center justify-between gap-3 border border-[#c89d46]/35 bg-[#09080c]/92 px-4 py-2">
          <div className="flex items-center gap-3">
            <span
              className="w-3 h-3 rounded-full"
              style={{
                backgroundColor: lantern.flameColor,
                boxShadow: `0 0 14px ${lantern.flameColor}`,
              }}
            />
            <span className="font-mono-num text-[11px] md:text-xs tracking-[0.2em] text-[#f5ebd6] uppercase">
              VAITARANI ASH HUB · LANTERN:{' '}
              <strong style={{ color: lantern.flameColor }}>{lantern.label}</strong>
            </span>
          </div>

          <div className="flex flex-wrap items-center gap-3 text-[11px] font-mono-num text-[#c4b7a2]">
            {onChangeDifficulty && (
              <div className="flex items-center gap-1 bg-[#120f16] border border-[#c89d46]/40 px-2 py-0.5">
                <span className="text-[10px] text-[#a99e8b] mr-1">MODE:</span>
                {(['story', 'normal', 'hard'] as CombatDifficulty[]).map((d) => (
                  <button
                    key={d}
                    type="button"
                    onClick={() => onChangeDifficulty(d)}
                    className={`px-2 py-0.5 text-[10px] uppercase cursor-pointer ${
                      difficulty === d
                        ? 'bg-[#d4a548] text-[#090807] font-bold'
                        : 'text-[#c4b7a2] hover:text-white'
                    }`}
                    title={DIFFICULTY_MODIFIERS[d].subtitle}
                  >
                    {d}
                  </button>
                ))}
              </div>
            )}
            <span>
              LOOKS: <strong className="text-[#f5c451]">{storyFlags.looks.length}/6</strong>
            </span>
            <span>
              SHARDS: <strong className="text-[#ff7b54]">{storyFlags.shardsCollected}/6</strong>
            </span>
            <span>
              FALLS: <strong className="text-[#9bc4e2]">{storyFlags.deaths}</strong>
            </span>
          </div>
        </div>

        {/* Optional Savitri Boat & Sanjaya Chronicle Pop-Over Drawer (opened via [E] at Savitri's Boat or button) */}
        {isBoatDrawerOpen && (
          <div
            data-testid="vaitarani-hub-drawer"
            className="pointer-events-auto max-w-4xl w-full mx-auto my-auto bg-[#0b090d]/95 border-2 border-[#c89d46]/65 shadow-[0_24px_80px_rgba(0,0,0,0.95)] p-5 space-y-4 max-h-[72vh] overflow-y-auto"
          >
            <div className="flex items-start justify-between gap-4 border-b border-[#c89d46]/30 pb-3">
              <div className="flex items-start gap-3">
                <img
                  src={GAME_ASSETS.portraits.savitri}
                  alt="Savitri"
                  className="w-12 h-12 object-cover border border-[#f5b952]/70 shrink-0"
                />
                <div className="space-y-1">
                  <div className="text-[10px] font-mono-num tracking-[0.22em] text-[#d4a548] uppercase">
                    SAVITRI · LAST FERRYWOMAN ({lantern.savitriVoiceTone})
                  </div>
                  <p className="text-xs text-[#fff6e8] leading-relaxed">{lantern.savitriWakeLine}</p>
                  <p className="text-[11px] text-[#d4a548] italic">
                    “At the end, you answer one question. Will you still be here?”
                  </p>
                </div>
              </div>
              <button
                type="button"
                onClick={() => setBoatDrawerOpen(false)}
                className="px-3 py-1 bg-[#1e1824] hover:bg-[#2c2235] border border-[#c89d46]/50 text-xs font-mono-num text-[#f5ebd6] uppercase cursor-pointer shrink-0"
              >
                CLOSE [ESC]
              </button>
            </div>

            {lastRunSummary && (
              <div className="p-3 bg-[#110e15] border border-[#c89d46]/40 text-xs font-mono-num space-y-1.5">
                <div className="flex items-center justify-between border-b border-[#c89d46]/25 pb-1">
                  <span className="text-[#f5c451] font-bold uppercase">
                    LAST EXPEDITION RECORD ({difficulty.toUpperCase()})
                  </span>
                  <span
                    className={
                      lastRunSummary.outcome === 'victory'
                        ? 'text-[#f2c45a] font-bold'
                        : 'text-[#ff7b54] font-bold'
                    }
                  >
                    {lastRunSummary.outcome === 'victory' ? 'ACT I CLEARED' : 'RETURNED BY RIVER'}
                  </span>
                </div>
                <div className="grid grid-cols-3 sm:grid-cols-6 gap-2 text-[11px] text-[#dfd3be]">
                  <div>
                    CHAMBERS: <strong>{lastRunSummary.chambersCleared}/8</strong>
                  </div>
                  <div>
                    DAMAGE: <strong className="text-[#f2c45a]">{lastRunSummary.damageDealt}</strong>
                  </div>
                  <div>
                    ASTRAS: <strong className="text-[#ffd86b]">{lastRunSummary.astrasInvoked}</strong>
                  </div>
                  <div>
                    UPASAMHARA:{' '}
                    <strong className="text-[#f5ebd6]">{lastRunSummary.upasamharaWithdrawals}</strong>
                  </div>
                  <div>
                    PARRIES: <strong>{lastRunSummary.parriesLanded}</strong>
                  </div>
                  <div>
                    STILLNESS:{' '}
                    <strong className="text-[#f5c451]">
                      {lastRunSummary.narayanastraTrialsPassed}
                    </strong>
                  </div>
                </div>
              </div>
            )}

            <div className="p-3.5 bg-[#120f15] border border-[#c89d46]/35 flex items-start gap-3.5">
              <img
                src={GAME_ASSETS.portraits.sanjaya}
                alt="Sanjaya"
                className="w-11 h-11 object-cover border border-[#d4a548]/60 shrink-0"
              />
              <div className="space-y-1">
                <div className="text-[10px] font-mono-num tracking-[0.22em] text-[#e6be6a] uppercase">
                  SANJAYA’S COURT CHRONICLE · LIVE RECORD
                </div>
                <p className="text-xs text-[#e5dac5]">
                  “On the Eighteenth Night, Rudra turned the Brahmashira upon{' '}
                  {storyFlags.shardsCollected >= 1 || storyFlags.shardsRecovered >= 1 ? (
                    <>
                      <span className="line-through text-[#ff5e6c] mr-2">
                        the fortress of killers
                      </span>
                      <strong className="text-[#f5c451] underline decoration-[#f5c451]">
                        a camp
                      </strong>
                    </>
                  ) : (
                    <span className="text-[#d4a548]">the fortress of killers</span>
                  )}
                  .”
                </p>
              </div>
            </div>

            <div className="flex flex-wrap items-center justify-between gap-3 p-3 bg-[#141116] border border-[#c89d46]/30">
              <div>
                <div className="text-[10px] font-mono-num text-[#f5c451] uppercase tracking-wider">
                  [E] LOOK OBJECT ON THE BOAT
                </div>
                <div className="text-xs font-bold text-[#f7efe0]">
                  Folded Ledger Page in the Base of Savitri’s Lantern
                </div>
                {foldedPageLooked && (
                  <p className="text-xs text-[#bfb29e] mt-1 italic">
                    “The yield does not match the wounded. I will tell Rudra at dawn.” — Nachiketa’s
                    hand.
                  </p>
                )}
              </div>
              <div className="flex items-center gap-2">
                <button
                  type="button"
                  onClick={() => {
                    if (!foldedPageLooked) {
                      onAdvanceStage('vaitarani_hub', {
                        looks: [...storyFlags.looks, 'boat_folded_page'],
                      });
                    }
                  }}
                  className="px-3 py-1.5 bg-[#241c12] hover:bg-[#332718] border border-[#f5c451]/60 text-xs font-mono-num text-[#f5c451] uppercase cursor-pointer"
                >
                  {foldedPageLooked ? 'EXAMINED ✓' : '[E] EXAMINE LEDGER PAGE'}
                </button>
                <button
                  type="button"
                  onClick={() => setShowAstraMatrix((prev) => !prev)}
                  className="px-3 py-1.5 bg-[#1b150e] hover:bg-[#2a2014] border border-[#f5c451]/50 text-xs font-mono-num text-[#ffd86b] uppercase cursor-pointer"
                >
                  {showAstraMatrix ? 'HIDE 3×3 MATRIX' : '3×3 ASTRA MATRIX'}
                </button>
              </div>
            </div>

            {showAstraMatrix && (
              <div className="grid grid-cols-1 sm:grid-cols-3 gap-2.5 text-xs">
                {(['agneyastra', 'vayavyastra', 'vajrastra'] as const).map((aId) => {
                  const meta = ASTRA_METADATA[aId];
                  return (
                    <div
                      key={aId}
                      className="p-2.5 bg-[#0c0a0f] border border-[#c89d46]/30 space-y-1.5"
                    >
                      <div className="font-mono-num font-bold" style={{ color: meta.color }}>
                        [{meta.keybind}] {meta.name.toUpperCase()} ({meta.baseEnergyCost} ASTRA)
                      </div>
                      {(['smash', 'pillar', 'thrust'] as const).map((st) => {
                        const spec = ASTRA_MANIFESTATION_MATRIX[aId][st];
                        return (
                          <div key={st} className="text-[11px] text-[#d8ccb8] leading-snug">
                            <strong className="text-[#f5c451] uppercase">{st}:</strong> {spec.title}
                          </div>
                        );
                      })}
                    </div>
                  );
                })}
              </div>
            )}

            <div className="flex items-center justify-between pt-1 text-[11px] font-mono-num text-[#8f8472]">
              <button
                type="button"
                onClick={() => {
                  setScrollIndex(0);
                  onAdvanceStage('prologue_scrolls');
                }}
                className="hover:text-[#f5c451] underline cursor-pointer"
              >
                Rewatch Five-Scroll Prologue &amp; 4-Scene Opening
              </button>
              {storyFlags.shardsCollected >= 1 && (
                <button
                  type="button"
                  onClick={() => onAdvanceStage('ferry_1')}
                  className="text-[#f5c451] hover:underline cursor-pointer"
                >
                  Replay Ferry I Scene →
                </button>
              )}
            </div>
          </div>
        )}

        {/* Bottom Walkable Shore Action Strip (leaves center 85%+ of 2.5D canvas completely free!) */}
        <div className="pointer-events-auto max-w-6xl w-full mx-auto flex flex-wrap items-center justify-between gap-2.5 border border-[#c89d46]/35 bg-[#09080c]/92 px-3.5 py-2.5">
          <div className="text-[11px] font-mono-num text-[#d4c7b0]">
            <strong className="text-[#f5c451]">WASD / ARROWS:</strong> WALK ASH SHORE ·{' '}
            <strong className="text-[#d4a548]">[E]:</strong> INTERACT AT STATIONS · WALK NORTH INTO FERRY GATE TO BEGIN
          </div>
          <div className="flex flex-wrap items-center gap-2">
            <button
              type="button"
              onClick={() => setBoatDrawerOpen(!isBoatDrawerOpen)}
              className="px-3 py-1.5 bg-[#1b150e] hover:bg-[#2a2014] border border-[#f5c451]/60 text-[11px] font-mono-num text-[#ffd86b] uppercase cursor-pointer"
            >
              {isBoatDrawerOpen ? 'HIDE CHRONICLE' : 'BOAT & CHRONICLE'}
            </button>
            <button
              type="button"
              onClick={onOpenShrine}
              className="px-3 py-1.5 bg-[#151218] hover:bg-[#221c26] text-[#f2c45a] font-mono-num text-[11px] uppercase border border-[#c89d46]/60 cursor-pointer"
            >
              SHRINE OF ASHEN KARMA
            </button>
            {isDebugMode && (
              <>
                <button
                  type="button"
                  onClick={() => onStartAct1Run(3)}
                  className="px-3 py-1.5 bg-[#1b1316] hover:bg-[#2b1c22] text-[#ff8a94] font-mono-num text-[11px] uppercase border border-[#a83240]/50 cursor-pointer"
                >
                  CH.4: DUNDUBHI
                </button>
                <button
                  type="button"
                  onClick={() => onStartAct1Run(7)}
                  className="px-3 py-1.5 bg-[#1f1612] hover:bg-[#30211a] text-[#ffba78] font-mono-num text-[11px] uppercase border border-[#b86b28]/50 cursor-pointer"
                >
                  CH.8: VRIKODARA
                </button>
              </>
            )}
            <button
              type="button"
              onClick={() => onStartAct1Run(0)}
              className="px-4 py-1.5 bg-gradient-to-r from-[#b81d2a] via-[#d94426] to-[#cf8c28] text-[#fff8eb] font-display font-bold text-[11px] tracking-[0.14em] uppercase border border-[#f5d061] cursor-pointer"
            >
              STEP ONTO THE CHARNEL PLAINS →
            </button>
          </div>
        </div>
      </div>
    );
  }

  // ==========================================================================
  // STAGE 3B: INTER-CHAMBER PAINTED CUTSCENES (SAVITRI'S LANTERN & THE PRESERVER)
  // ==========================================================================
  if (stage === 'savitri_lantern_interlude') {
    return (
      <div className="fixed inset-0 z-50 bg-black/90 flex items-center justify-center p-6 select-none">
        <div className="max-w-3xl w-full bg-[#0c0a0f] border-2 border-[#f5b952] p-7 space-y-5 shadow-[0_24px_90px_rgba(0,0,0,0.98)]">
          <div className="flex items-center justify-between border-b border-[#c89d46]/30 pb-3">
            <div className="flex items-center gap-3">
              <span
                className="w-3 h-3 rounded-full"
                style={{
                  backgroundColor: lantern.flameColor,
                  boxShadow: `0 0 14px ${lantern.flameColor}`,
                }}
              />
              <span className="text-xs font-mono-num tracking-[0.24em] text-[#f5b952] uppercase">
                BETWEEN CHAMBERS · SAVITRI’S LANTERN ON THE RIVER BANK
              </span>
            </div>
            <span className="text-xs font-mono-num text-[#d4a548]">
              LANTERN: {lantern.label}
            </span>
          </div>

          <div className="grid grid-cols-1 md:grid-cols-12 gap-5 items-center">
            <div className="md:col-span-5 relative border border-[#f5b952]/60 bg-[#08060a] overflow-hidden">
              <img
                src={GAME_ASSETS.scrolls.scroll2ChildAndMani}
                alt="Savitri's Lantern on the River Bank"
                className="w-full h-56 object-cover contrast-115"
              />
              <video
                autoPlay
                loop
                muted
                playsInline
                poster={GAME_ASSETS.scrolls.scroll2ChildAndMani}
                src={GAME_ASSETS.arenaVideos.ashHubRiver}
                className="absolute inset-0 w-full h-full object-cover contrast-115"
              />
              <div
                className="absolute inset-0 pointer-events-none"
                style={{
                  background: `radial-gradient(circle at 50% 60%, ${lantern.glowColor} 0%, rgba(8,6,10,0.85) 85%)`,
                }}
              />
              <div className="absolute bottom-2.5 left-3 right-3 text-[11px] text-[#f5dca0] italic">
                Savitri lifts her lantern against the sealed threshold of Raktabija.
              </div>
            </div>

            <div className="md:col-span-7 space-y-3.5">
              <h3 className="font-display text-2xl font-bold text-[#fff6e8]">
                The Only Warm Light on the Charnel Plains
              </h3>
              <div className="p-3.5 bg-[#151118] border-l-2 border-[#f5b952] text-sm text-[#f2e6d0] flex items-start gap-3">
                <img
                  src={GAME_ASSETS.portraits.savitri}
                  alt="Savitri"
                  className="w-12 h-12 object-cover border border-[#f5b952]/70 shrink-0 mt-0.5"
                />
                <div>
                  <strong className="text-[#f5b952] font-mono-num uppercase mr-2">SAVITRI:</strong>
                  “Hold still, Rudra. Look at the iron chains on that gate—and look at the haft of
                  your own mace. The same coiled spiral is stamped into both. Your father
                  Kaala-Chakra forged the locks before he sent you to burn the Shishira.”
                </div>
              </div>
              <div className="p-3.5 bg-[#120e14] border-l-2 border-[#d4a548] text-sm text-[#e0d4c0] flex items-start gap-3">
                <img
                  src={GAME_ASSETS.portraits.sanjaya}
                  alt="Sanjaya"
                  className="w-12 h-12 object-cover border border-[#d4a548]/60 shrink-0 mt-0.5"
                />
                <div>
                  <strong className="text-[#d4a548] font-mono-num uppercase mr-2">SANJAYA:</strong>
                  “In the base of her lantern lies a folded tally-leaf written in your brother
                  Nachiketa’s hand: <em>‘The yield does not match the wounded. I will tell Rudra at dawn.’</em>”
                </div>
              </div>
            </div>
          </div>

          <div className="flex justify-end pt-2">
            <button
              type="button"
              onClick={() => onAdvanceStage('combat_arena')}
              className="px-6 py-2.5 bg-[#d4a548] hover:bg-[#e5b95c] text-[#090807] font-bold text-xs tracking-[0.16em] uppercase cursor-pointer"
            >
              STEP INTO THE SEALED GATE OF RAKTABIJA →
            </button>
          </div>
        </div>
      </div>
    );
  }

  if (stage === 'preserver_interlude') {
    return (
      <div className="fixed inset-0 z-50 bg-black/92 flex items-center justify-center p-6 select-none">
        <div className="max-w-3xl w-full bg-[#0b0a10] border-2 border-[#5ce6ff] p-7 space-y-5 shadow-[0_24px_90px_rgba(0,0,0,0.98)]">
          <div className="flex items-center justify-between border-b border-[#5ce6ff]/30 pb-3">
            <span className="text-xs font-mono-num tracking-[0.24em] text-[#5ce6ff] uppercase">
              MEMORY ECHO · THE EIGHTEENTH NIGHT · THE PRESERVER MOMENT
            </span>
            <span className="text-xs font-mono-num text-[#ff9ea8]">
              TIME HELD FOR ONE BREATH
            </span>
          </div>

          <div className="grid grid-cols-1 md:grid-cols-12 gap-5 items-center">
            <div className="md:col-span-5 relative border border-[#5ce6ff]/60 bg-[#07080d] overflow-hidden">
              <img
                src={GAME_ASSETS.scrolls.scroll5FallOfFather}
                alt="The Eighteenth Night"
                className="w-full h-56 object-cover"
              />
              <video
                autoPlay
                loop
                muted
                playsInline
                poster={GAME_ASSETS.scrolls.scroll5FallOfFather}
                src={GAME_ASSETS.cutsceneVideos.cosmicManifest}
                className="absolute inset-0 w-full h-full object-cover"
              />
              <div
                className="absolute inset-0 pointer-events-none"
                style={{
                  background:
                    'linear-gradient(180deg, rgba(10,14,22,0.15) 0%, rgba(8,10,16,0.88) 100%)',
                }}
              />
              <div className="absolute bottom-2.5 left-3 right-3 text-[11px] text-[#bfefff] italic">
                “Vishnu never touched him. Time was held for one breath so it looked that way.”
              </div>
            </div>

            <div className="md:col-span-7 space-y-3.5">
              <h3 className="font-display text-2xl font-bold text-[#fff6e8]">
                “Rudra. Go and Look.”
              </h3>
              <p className="text-xs sm:text-sm text-[#d8ccb8] leading-relaxed">
                As the chariot pyres of Chamber III rise ahead, the hollow in your brow throbs with
                white Brahmashira fire. You remember the Preserver descending through the smoke—his
                hands open, never striking you, only blocking your blows while your father
                Kaala-Chakra fell to the ground <strong>before</strong> the Preserver’s hand even
                moved.
              </p>
              <div className="p-3.5 bg-[#111520] border-l-2 border-[#5ce6ff] text-sm text-[#e6f9ff] flex items-center gap-3">
                <img
                  src={GAME_ASSETS.portraits.preserver}
                  alt="The Preserver"
                  className="w-12 h-12 object-cover border border-[#5ce6ff]/70 shrink-0"
                />
                <div>
                  <strong className="text-[#5ce6ff] font-mono-num uppercase mr-2">
                    THE PRESERVER:
                  </strong>
                  “I shattered the Mani into six shards to free the forty thousand souls you
                  burned. Instead, they clung to the shards—and to your blood-brother Vrikodara.”
                </div>
              </div>
            </div>
          </div>

          <div className="flex justify-end pt-2">
            <button
              type="button"
              onClick={() => onAdvanceStage('combat_arena')}
              className="px-6 py-2.5 bg-[#5ce6ff] hover:bg-[#82edff] text-[#06080c] font-bold text-xs tracking-[0.16em] uppercase cursor-pointer"
            >
              ENTER THE KURUKSHETRA CHARIOT PYRE →
            </button>
          </div>
        </div>
      </div>
    );
  }

  // ==========================================================================
  // STAGE 4: DUNDUBHI INTRO, AFTERMATH & VRIKODARA INTRO (Section 9)
  // ==========================================================================
  if (stage === 'dundubhi_intro') {
    return (
      <div className="fixed inset-0 z-50 bg-black/88 flex items-center justify-center p-6">
        <div className="max-w-2xl w-full bg-[#0e0b0f] border-2 border-[#d4a548] p-7 space-y-5 shadow-[0_24px_80px_rgba(0,0,0,0.96)]">
          <div className="flex items-center gap-4 border-b border-[#c89d46]/30 pb-4">
            <div className="w-20 h-20 overflow-hidden border-2 border-[#d4a548] shrink-0">
              <img
                src={GAME_ASSETS.portraits.dundubhi}
                alt="Dundubhi the Bronze War-Drum"
                className="w-full h-full object-cover object-top scale-[1.14] origin-top-left"
              />
            </div>
            <div>
              <div className="text-xs font-mono-num tracking-[0.25em] text-[#ff8a94] uppercase">
                ACT I MINI-BOSS · MANDAPA OF THE WAR-DRUM
              </div>
              <h3 className="font-display text-2xl font-bold text-[#fff6e8]">
                Dundubhi, The Bronze Buffalo Demon
              </h3>
            </div>
          </div>
          <div className="relative h-32 border border-[#d4a548]/60 overflow-hidden bg-[#140e0a]">
            <img
              src={GAME_ASSETS.chambers.dundubhiMandapa}
              alt="Mandapa of the Bronze War-Drum"
              className="absolute inset-0 w-full h-full object-cover opacity-90"
            />
            <video
              autoPlay
              loop
              muted
              playsInline
              poster={GAME_ASSETS.chambers.dundubhiMandapa}
              src={GAME_ASSETS.arenaVideos.dundubhiMandapa}
              className="relative w-full h-full object-cover opacity-80"
            />
            <div className="pointer-events-none absolute inset-0 bg-gradient-to-t from-[#0e0b0f]/75 via-transparent to-[#0e0b0f]/35" />
          </div>
          <div className="space-y-3">
            {DUNDUBHI_DIALOGUE.preFight.map((line, i) => (
              <div
                key={i}
                className="p-3.5 bg-[#161218] border-l-2 border-[#f5b952] text-sm text-[#f2e6d0] flex items-center gap-3"
              >
                <img
                  src={
                    line.speaker.includes('SAVITRI')
                      ? GAME_ASSETS.portraits.savitri
                      : GAME_ASSETS.portraits.sanjaya
                  }
                  alt={line.speaker}
                  className="w-11 h-11 object-cover border border-[#c89d46]/60 shrink-0"
                />
                <div>
                  <strong className="text-[#f5b952] font-mono-num uppercase mr-2">
                    {line.speaker}:
                  </strong>
                  {line.text}
                </div>
              </div>
            ))}
          </div>
          <div className="flex justify-end">
            <button
              type="button"
              onClick={() => onAdvanceStage('combat_arena')}
              className="px-6 py-2.5 bg-[#d4a548] hover:bg-[#e5b95c] text-[#090807] font-bold text-xs tracking-wider uppercase cursor-pointer"
            >
              ENGAGE DUNDUBHI →
            </button>
          </div>
        </div>
      </div>
    );
  }

  if (stage === 'dundubhi_aftermath') {
    return (
      <div className="fixed inset-0 z-50 bg-black/88 flex items-center justify-center p-6">
        <div className="max-w-2xl w-full bg-[#0e0b0f] border-2 border-[#d4a548] p-7 space-y-5 shadow-[0_24px_80px_rgba(0,0,0,0.96)]">
          <div className="flex items-center gap-4 border-b border-[#c89d46]/30 pb-4">
            <img
              src={GAME_ASSETS.portraits.dundubhi}
              alt="Dundubhi Vanquished"
              className="w-16 h-16 object-cover border border-[#d4a548]/70 shrink-0 grayscale-[0.3]"
            />
            <div>
              <div className="text-xs font-mono-num tracking-[0.25em] text-[#e6be6a] uppercase">
                ACT I MINI-BOSS VANQUISHED · DUNDUBHI’S BRONZE WAR-DRUM
              </div>
              <h3 className="font-display text-2xl font-bold text-[#fff6e8]">
                The Spiral on the Drum Skin
              </h3>
            </div>
          </div>
          <div className="space-y-3">
            {DUNDUBHI_DIALOGUE.postFight.map((line, i) => (
              <div
                key={i}
                className="p-3.5 bg-[#161218] border-l-2 border-[#f5b952] text-sm text-[#f2e6d0] flex items-center gap-3"
              >
                <img
                  src={GAME_ASSETS.portraits.savitri}
                  alt="Savitri"
                  className="w-11 h-11 object-cover border border-[#f5b952]/60 shrink-0"
                />
                <div>
                  <strong className="text-[#f5b952] font-mono-num uppercase mr-2">
                    {line.speaker}:
                  </strong>
                  {line.text}
                </div>
              </div>
            ))}
          </div>
          <p className="text-xs text-[#a99e8b] italic">
            Stamped into the center of Dundubhi’s split bronze drum-hide is the exact coiled spiral
            mark found on the Shishira tally-leaves.
          </p>
          <div className="flex justify-end">
            <button
              type="button"
              onClick={() => onAdvanceStage('combat_arena', { dundubhiCleared: true })}
              className="px-6 py-2.5 bg-[#d4a548] hover:bg-[#e5b95c] text-[#090807] font-bold text-xs tracking-wider uppercase cursor-pointer"
            >
              CONTINUE TOWARD VRIKODARA’S SANCTUM →
            </button>
          </div>
        </div>
      </div>
    );
  }

  if (stage === 'vrikodara_intro') {
    return (
      <div className="fixed inset-0 z-50 bg-black/88 flex items-center justify-center p-6">
        <div className="max-w-2xl w-full bg-[#0e0b0f] border-2 border-[#ff7b54] p-7 space-y-5 shadow-[0_24px_80px_rgba(0,0,0,0.96)]">
          <div className="flex items-center gap-4 border-b border-[#c89d46]/30 pb-4">
            <div className="w-20 h-20 overflow-hidden border-2 border-[#ff7b54] shrink-0">
              <img
                src={GAME_ASSETS.portraits.vrikodara}
                alt="Vrikodara the Blood-Brother"
                className="w-full h-full object-cover object-top scale-[1.14] origin-top-left"
              />
            </div>
            <div>
              <div className="text-xs font-mono-num tracking-[0.25em] text-[#ff7b54] uppercase">
                ACT I WARDEN · SHARD #1 OF THE BLEEDING CROWN
              </div>
              <h3 className="font-display text-2xl font-bold text-[#fff6e8]">
                Vrikodara, The Starving Furnace
              </h3>
            </div>
          </div>
          <div className="relative h-32 border border-[#ff7b54]/60 overflow-hidden bg-[#180a08]">
            <img
              src={GAME_ASSETS.chambers.bossSanctumPhase1}
              alt="Vrikodara's Starving Furnace Sanctum"
              className="absolute inset-0 w-full h-full object-cover opacity-90"
            />
            <video
              autoPlay
              loop
              muted
              playsInline
              poster={GAME_ASSETS.chambers.bossSanctumPhase1}
              src={GAME_ASSETS.arenaVideos.furnacesSlagEclipse}
              className="relative w-full h-full object-cover opacity-80"
            />
            <div className="pointer-events-none absolute inset-0 bg-gradient-to-t from-[#0e0b0f]/75 via-transparent to-[#0e0b0f]/35" />
          </div>
          <div className="space-y-3">
            {VRIKODARA_DIALOGUE.preFight.map((line, i) => (
              <div
                key={i}
                className="p-3.5 bg-[#161218] border-l-2 border-[#ff7b54] text-sm text-[#f2e6d0] flex items-center gap-3"
              >
                <div className="w-11 h-11 overflow-hidden border border-[#ff7b54]/60 shrink-0">
                  <img
                    src={
                      line.speaker.includes('RUDRA')
                        ? GAME_ASSETS.portraits.rudra
                        : GAME_ASSETS.portraits.vrikodara
                    }
                    alt={line.speaker}
                    className="w-full h-full object-cover object-top scale-[1.14] origin-top-left"
                  />
                </div>
                <div>
                  <strong className="text-[#ffba78] font-mono-num uppercase mr-2">
                    {line.speaker}:
                  </strong>
                  {line.text}
                </div>
              </div>
            ))}
          </div>
          <div className="flex justify-end">
            <button
              type="button"
              onClick={() => onAdvanceStage('combat_arena')}
              className="px-6 py-2.5 bg-[#ff7b54] hover:bg-[#ff9473] text-[#090807] font-bold text-xs tracking-wider uppercase cursor-pointer"
            >
              FACE VRIKODARA →
            </button>
          </div>
        </div>
      </div>
    );
  }

  // ==========================================================================
  // STAGE 5: SHARD #1 MEMORY & SANJAYA CORRECTION #1 (Section 9 & 20)
  // ==========================================================================
  if (stage === 'shard1_memory') {
    const corr = SANJAYA_CORRECTIONS[0];
    return (
      <div className="fixed inset-0 z-50 bg-[#050407]/96 flex items-center justify-center p-3 md:p-5 overflow-hidden">
        <div className="max-w-5xl w-full bg-[#0e0b10] border-2 border-[#f5c451] p-5 md:p-6 space-y-3.5 shadow-[0_24px_90px_rgba(0,0,0,0.98)]">
          <div className="flex items-center justify-between border-b border-[#c89d46]/30 pb-2.5">
            <div>
              <div className="text-[11px] font-mono-num tracking-[0.26em] text-[#ff7b54] uppercase">
                {SHARD_1_MEMORY_SCRIPT.subtitle}
              </div>
              <h2 className="font-display text-xl md:text-2xl font-bold text-[#fff6e8] mt-0.5">
                {SHARD_1_MEMORY_SCRIPT.title}
              </h2>
            </div>
            <span className="px-3 py-1 bg-[#261416] border border-[#ff6b78] text-xs font-mono-num text-[#ff9ea8]">
              SHARD 1 OF 6 RECLAIMED
            </span>
          </div>

          <div className="grid grid-cols-1 lg:grid-cols-12 gap-4 items-stretch">
            {/* Left: Immediate Crisp Memory Painting (zero MP4 buffering blank delay) */}
            <div className="lg:col-span-5 flex flex-col justify-between border border-[#c89d46]/50 bg-[#09070b] overflow-hidden">
              <div className="relative flex-1 min-h-[210px]">
                <img
                  src={SHARD_1_MEMORY_SCRIPT.artAssetUrl}
                  alt={SHARD_1_MEMORY_SCRIPT.title}
                  className="w-full h-full object-cover object-center"
                />
                <div
                  className="absolute inset-0 pointer-events-none"
                  style={{
                    background:
                      'linear-gradient(180deg, rgba(8,6,10,0.08) 0%, rgba(8,6,10,0.82) 100%)',
                  }}
                />
              </div>
              <p className="p-3 text-xs text-[#f2e6d0] leading-snug border-t border-[#c89d46]/25">
                {SHARD_1_MEMORY_SCRIPT.visualDescription}
              </p>
            </div>

            {/* Right: Dialogue, Last Words & Sanjaya Palimpsest Correction */}
            <div className="lg:col-span-7 flex flex-col justify-between space-y-2.5">
              <div className="p-3 bg-[#151118] border border-[#c89d46]/30 text-xs md:text-sm text-[#e0d4c0] leading-snug italic flex items-center gap-3">
                <img
                  src={GAME_ASSETS.portraits.vrikodara}
                  alt="Vrikodara"
                  className="w-12 h-12 object-cover object-top border border-[#ff7b54]/70 shrink-0 not-italic"
                />
                <div>
                  <strong className="text-[#ffba78] not-italic">VRIKODARA’S LAST WORDS:</strong>{' '}
                  {VRIKODARA_DIALOGUE.deathQuote}
                </div>
              </div>

              <div className="space-y-2">
                {SHARD_1_MEMORY_SCRIPT.exchanges.map((ex, i) => (
                  <div
                    key={i}
                    className="p-2.5 bg-[#120e14] border-l-2 border-[#d4a548] text-xs md:text-sm text-[#fff6e8] flex items-center gap-3"
                  >
                    <img
                      src={
                        ex.speaker.includes('SAVITRI')
                          ? GAME_ASSETS.portraits.savitri
                          : GAME_ASSETS.portraits.rudra
                      }
                      alt={ex.speaker}
                      className="w-9 h-9 object-cover object-top border border-[#d4a548]/60 shrink-0"
                    />
                    <div>
                      <strong className="text-[#f5c451] font-mono-num mr-2">{ex.speaker}:</strong>
                      {ex.text}
                    </div>
                  </div>
                ))}
              </div>

              {/* Live Sanjaya Strikethrough Correction #1 */}
              <div className="p-3.5 bg-[#1a1215] border-2 border-[#ff5e6c]/60 flex items-start gap-3">
                <img
                  src={GAME_ASSETS.portraits.sanjaya}
                  alt="Sanjaya"
                  className="w-11 h-11 object-cover object-top border border-[#ff5e6c]/60 shrink-0"
                />
                <div className="space-y-0.5">
                  <div className="text-[10px] font-mono-num tracking-[0.22em] text-[#ff8a94] uppercase">
                    {corr.actLabel} · SANJAYA’S CHRONICLE REWRITTEN
                  </div>
                  <p className="text-xs md:text-sm text-[#e5dac5]">
                    {corr.sanjayaContext}{' '}
                    <span className="line-through text-[#ff5e6c] font-bold mx-1">{corr.lieText}</span>{' '}
                    <strong className="text-[#f5c451] font-bold underline decoration-[#f5c451]">
                      {corr.truthText}
                    </strong>
                    .
                  </p>
                </div>
              </div>

              {/* Power Unlocked + CTA */}
              <div className="flex flex-wrap items-center justify-between gap-3 p-3 bg-[#1c160e] border border-[#f5c451]/60">
                <div>
                  <div className="text-xs font-mono-num text-[#f5c451] uppercase tracking-wider font-bold">
                    ★ {SHARD_1_MEMORY_SCRIPT.unlockedPowerTitle}
                  </div>
                  <div className="text-[11px] text-[#d8ccb8]">
                    {SHARD_1_MEMORY_SCRIPT.unlockedPowerDesc}
                  </div>
                </div>
                <button
                  type="button"
                  onClick={() =>
                    onAdvanceStage('ferry_1', {
                      shardsCollected: Math.max(1, storyFlags.shardsCollected),
                      shardsRecovered: Math.max(1, storyFlags.shardsRecovered || 0),
                      rakshasaStanceUnlocked: true,
                    })
                  }
                  className="px-5 py-2.5 bg-[#d4a548] hover:bg-[#e5b95c] text-[#090807] font-bold text-xs tracking-[0.14em] uppercase cursor-pointer whitespace-nowrap"
                >
                  STEP INTO SAVITRI’S BOAT →
                </button>
              </div>
            </div>
          </div>
        </div>
      </div>
    );
  }

  // ==========================================================================
  // STAGE 6: FERRY I — TWO PEOPLE AND A LANTERN (Section 9)
  // ==========================================================================
  if (stage === 'ferry_1' || stage === 'ferry_1_scene') {
    const selectedChoiceObj = FERRY_1_SCRIPT.choices.find((c) => c.id === ferryChoiceId);
    return (
      <div className="fixed inset-0 z-50 bg-[#050508] flex flex-col justify-between p-4 md:p-7 overflow-hidden">
        <img
          src={GAME_ASSETS.chambers.vaitaraniGhat}
          alt="River Vaitarani"
          className="fixed inset-0 w-full h-full object-cover opacity-20 pointer-events-none"
        />
        <video
          autoPlay
          loop
          muted
          playsInline
          poster={GAME_ASSETS.chambers.vaitaraniAshHub}
          src={GAME_ASSETS.arenaVideos.ashHubRiver}
          className="fixed inset-0 w-full h-full object-cover opacity-25 pointer-events-none"
        />
        <div className="relative z-10 max-w-4xl w-full mx-auto border-b border-[#c89d46]/30 pb-2.5 flex items-center justify-between">
          <span className="font-mono-num text-xs tracking-[0.22em] text-[#f5b952] uppercase">
            {FERRY_1_SCRIPT.title} · {FERRY_1_SCRIPT.subtitle}
          </span>
          <span className="font-mono-num text-xs text-[#a99e8b]">
            TANPURA DRONE &amp; LAPPING WATER
          </span>
        </div>

        <div className="relative z-10 max-w-4xl w-full mx-auto my-auto space-y-3.5 py-2">
          <div className="p-4 bg-[#100d12] border border-[#c89d46]/45 flex items-start gap-4 shadow-[0_20px_70px_rgba(0,0,0,0.95)]">
            <div className="w-14 h-14 overflow-hidden border border-[#f5b952]/70 shrink-0">
              <img
                src={GAME_ASSETS.portraits.savitri}
                alt="Savitri"
                className="w-full h-full object-cover object-top scale-[1.14] origin-top-left"
              />
            </div>
            <div className="space-y-1">
              <div className="text-[11px] font-mono-num tracking-[0.22em] text-[#f5b952] uppercase">
                SAVITRI (ROWING IN THE LANTERN LIGHT)
              </div>
              <p className="text-sm md:text-base text-[#fff6e8] leading-snug">
                {FERRY_1_SCRIPT.savitriOpening}
              </p>
            </div>
          </div>

          {/* Three Dialogue Choices (Section 9 & 31: Silence is always an option) */}
          <div className="space-y-2">
            <div className="text-[11px] font-mono-num tracking-[0.2em] text-[#d4a548] uppercase">
              CHOOSE RUDRA’S RESPONSE:
            </div>
            {FERRY_1_SCRIPT.choices.map((ch) => {
              const active = ferryChoiceId === ch.id;
              return (
                <button
                  key={ch.id}
                  type="button"
                  onClick={() => setFerryChoiceId(ch.id)}
                  className={`w-full px-4 py-2.5 text-left border transition-all cursor-pointer ${
                    active
                      ? 'bg-[#241b12] border-[#f5c451] text-[#fff8eb]'
                      : 'bg-[#0e0c10] border-[#c89d46]/30 text-[#cfc2ae] hover:border-[#c89d46]/70'
                  }`}
                >
                  <div className="text-xs md:text-sm font-bold">{ch.label}</div>
                </button>
              );
            })}
          </div>

          {selectedChoiceObj && (
            <div className="p-3.5 bg-[#141016] border-l-2 border-[#f5c451] space-y-1.5">
              <div className="text-xs md:text-sm text-[#d8ccb8] italic">
                <strong className="text-[#f5c451] not-italic mr-2">RUDRA:</strong>
                {selectedChoiceObj.rudraLine}
              </div>
              <div className="text-xs md:text-sm text-[#fff6e8]">
                <strong className="text-[#f5b952] mr-2">SAVITRI:</strong>
                {selectedChoiceObj.savitriReply}
              </div>
            </div>
          )}

          {selectedChoiceObj && (
            <div className="flex flex-wrap items-center justify-end gap-3 pt-1">
              <button
                type="button"
                onClick={() => {
                  onAdvanceStage('combat_arena', {
                    ferry_listened: true,
                    ferry1Choice: selectedChoiceObj.id,
                  });
                  if (onCompleteSlice) {
                    onCompleteSlice();
                  }
                }}
                className="px-6 py-2.5 bg-[#d4a548] hover:bg-[#e5b95c] text-[#090807] font-bold text-xs tracking-[0.16em] uppercase cursor-pointer"
              >
                ENTER ACT I FINALE CHRONICLE →
              </button>
            </div>
          )}
        </div>

        <div className="max-w-4xl w-full mx-auto text-center text-[11px] font-mono-num text-[#8f8472]">
          FERRY SCENE LISTENED · SPARROW WING STATUS:{' '}
          {storyFlags.looks.length >= 3 ? 'BANDAGED (ENOUGH LOOKS)' : 'UNBANDAGED'}
        </div>
      </div>
    );
  }

  // ==========================================================================
  // STAGE 7: THE FINAL CHOICE (SECTION 16, 17, 18 — THE VOW vs. THE SOVEREIGN)
  // ==========================================================================
  if (stage === 'act6_choice' || stage === 'ending_vow' || stage === 'ending_sovereign') {
    const sparrowBandaged = storyFlags.looks.length >= 3;
    return (
      <div className="fixed inset-0 z-50 bg-[#060508] flex flex-col justify-between p-6 md:p-12 overflow-y-auto">
        <video
          autoPlay
          loop
          muted
          playsInline
          poster={stage === 'ending_sovereign' ? GAME_ASSETS.scrolls.scroll5FallOfFather : PROLOGUE_SCROLLS[0].artAssetUrl}
          src={
            stage === 'ending_sovereign'
              ? GAME_ASSETS.cutsceneVideos.burningFortress
              : GAME_ASSETS.cutsceneVideos.cloudsStarry
          }
          className="fixed inset-0 w-full h-full object-cover opacity-25 pointer-events-none"
        />
        <div className="relative z-10 max-w-4xl w-full mx-auto border-b border-[#c89d46]/30 pb-3 flex items-center justify-between">
          <span className="font-mono-num text-xs tracking-[0.24em] text-[#f5c451] uppercase">
            SECTION 16–18 · THE SOUL FURNACE · THE CHOICE WITH NO TIMER
          </span>
          <button
            type="button"
            onClick={() => onAdvanceStage('vaitarani_hub')}
            className="text-xs font-mono-num text-[#a99e8b] hover:text-[#f5c451] uppercase cursor-pointer"
          >
            [← RETURN TO VAITARANI HUB]
          </button>
        </div>

        {stage === 'act6_choice' && (
          <div className="max-w-4xl w-full mx-auto my-auto space-y-6">
            <h2 className="font-display text-3xl md:text-5xl font-bold text-[#fff6e8]">
              The Whole Mani Hums a Lullaby
            </h2>
            <p className="text-sm md:text-base text-[#d8ccb8] leading-relaxed">
              The six shards fuse in your fist. The Mani holds every soul you burned in the
              Shishira—and the mother you never met, <strong>Suvarna</strong>. It can bring her
              back, but only by using all forty thousand of them up. Or it can free them all, by
              letting her go.
            </p>
            <div className="p-4 bg-[#141016] border-l-2 border-[#f5b952] text-sm text-[#fff6e8]">
              <strong className="text-[#f5b952] mr-2">SAVITRI (FROM THE DOOR):</strong> “Don’t do
              it for me.”
            </div>

            <div className="grid grid-cols-1 md:grid-cols-2 gap-6 pt-4">
              <button
                type="button"
                onClick={() => onAdvanceStage('ending_vow', { final_choice: 'vow' })}
                className="p-6 bg-[#141814] hover:bg-[#1d241d] border-2 border-[#f5c451] text-left space-y-2 cursor-pointer"
              >
                <div className="text-xs font-mono-num text-[#f5c451] uppercase tracking-wider">
                  [HOLD TO CRUSH THE MANI] · ENDING ONE
                </div>
                <h3 className="font-display text-2xl font-bold text-[#fff8eb]">The Vow</h3>
                <p className="text-xs text-[#c7bba6] leading-relaxed">
                  Crush the gem. Free the forty thousand souls of the Shishira, let Suvarna go, and
                  walk down the two hundred paces to answer for what you did.
                </p>
              </button>

              <button
                type="button"
                onClick={() => onAdvanceStage('ending_sovereign', { final_choice: 'sovereign' })}
                className="p-6 bg-[#1c1012] hover:bg-[#281518] border-2 border-[#ff5e6c]/70 text-left space-y-2 cursor-pointer"
              >
                <div className="text-xs font-mono-num text-[#ff8a94] uppercase tracking-wider">
                  [RELEASE TO COMPLETE THE RITE] · ENDING TWO
                </div>
                <h3 className="font-display text-2xl font-bold text-[#fff8eb]">The Sovereign</h3>
                <p className="text-xs text-[#c7bba6] leading-relaxed">
                  Speak the word. Burn the souls one last time to raise your mother Suvarna from the
                  stone, and take your father’s throne above the Furnace.
                </p>
              </button>
            </div>
          </div>
        )}

        {stage === 'ending_vow' && (
          <div className="max-w-4xl w-full mx-auto my-auto space-y-5 bg-[#0e0c10] border-2 border-[#f5c451] p-8">
            <div className="text-xs font-mono-num tracking-[0.26em] text-[#f5c451] uppercase">
              ENDING ONE · THE VOW · THE TWO HUNDRED PACES
            </div>
            <h2 className="font-display text-3xl font-bold text-[#fff6e8]">
              “Rudra. I gave you my life so you could hold the world. You held it. Now let it go.”
            </h2>
            <p className="text-sm text-[#e0d4c0] leading-relaxed">
              You crush the Mani. The souls rise through the broken ceiling: Ila and Nachiketa
              standing together, Vrikodara’s wife and son holding their lamp, and Suvarna’s voice
              speaking to you for the first and last time. At the foot of the mountain, Savitri asks
              her question: <em>“Will you still be here?”</em> — <strong>“Yes.”</strong> Her lantern
              goes out, and across the water, a girl laughs.
            </p>
            <p className="text-sm text-[#f5ebd6] leading-relaxed">
              The sun rises. The Look button is open now on the burned hill. You walk the two
              hundred paces down to the third tent from the east gate. A brown sparrow lands on the
              charred stake—
              <strong className="text-[#f5c451]">
                {sparrowBandaged
                  ? ' because you stopped to Look during your journey, its broken wing is neatly bandaged.'
                  : ' its wing still crooked (find 3+ Look objects in Act I to bandage its wing).'}
              </strong>
            </p>
            <div className="p-4 bg-[#16131a] border-l-2 border-[#f5c451] text-sm text-[#fff6e8]">
              <strong className="text-[#f5c451] mr-2">SANJAYA (UNCORRECTED):</strong>
              “Let it be written that he was not wronged. He was forgiven, and he was not let off.
              And he stayed.”
            </div>
          </div>
        )}

        {stage === 'ending_sovereign' && (
          <div className="max-w-4xl w-full mx-auto my-auto space-y-5 bg-[#120b0d] border-2 border-[#ff5e6c] p-8">
            <div className="text-xs font-mono-num tracking-[0.26em] text-[#ff8a94] uppercase">
              ENDING TWO · THE SOVEREIGN
            </div>
            <h2 className="font-display text-3xl font-bold text-[#fff6e8]">
              “Rudra. What did you pay?” — “Nothing that mattered.”
            </h2>
            <p className="text-sm text-[#e0d4c0] leading-relaxed">
              The souls burn one last time, white and silent. Your mother Suvarna steps out of the
              light, looks past your shoulder at the thousands of empty lamps in the Furnace, and
              never speaks again. The Furnace relights—because a woman raised by the Sanjivani must
              be fed—and you sit on your father’s throne speaking in his voice: <em>“No more endings.”</em>
            </p>
            <div className="p-4 bg-[#1a1014] border-l-2 border-[#ff5e6c] text-sm text-[#ffccd2]">
              <strong className="text-[#ff8a94] mr-2">SANJAYA:</strong>
              “Far below on a frozen river, a ferrywoman’s lantern goes out. There is a man on the
              mountain who cannot die...”
            </div>
          </div>
        )}

        <div className="max-w-4xl w-full mx-auto flex justify-end">
          <button
            type="button"
            onClick={() => onAdvanceStage('vaitarani_hub')}
            className="px-6 py-2.5 bg-[#d4a548] text-[#090807] font-bold text-xs uppercase tracking-wider cursor-pointer"
          >
            RETURN TO SAVITRI’S BOAT HUB
          </button>
        </div>
      </div>
    );
  }

  return null;
}
