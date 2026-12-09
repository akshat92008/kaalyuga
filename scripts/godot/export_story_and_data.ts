import fs from 'node:fs';
import path from 'node:path';
import {
  PROLOGUE_SCROLLS,
  ACT1_LOOK_OBJECTS,
  SANJAYA_CORRECTIONS,
  DUNDUBHI_DIALOGUE,
  VRIKODARA_DIALOGUE,
  SHARD_1_MEMORY_SCRIPT,
  FERRY_1_SCRIPT,
} from '../../engine/v7StoryEngine';
import { VAITARANI_HUB_STATIONS } from '../../lib/game/vaitaraniHub';
import { HUB_DIALOGUE_NODES } from '../../lib/game/hubDialogues';
import { IMMORTAL_PATRONS, CELESTIAL_BOONS } from '../../lib/game/boons';

const ROOT = process.cwd();
const GODOT_DIR = path.join(ROOT, 'godot_kaliyuga');
const DATA_DIR = path.join(GODOT_DIR, 'data');
const ENV3D_SRC = path.join(ROOT, 'public/kaalyuga/env3d');
const ENV3D_DST = path.join(GODOT_DIR, 'assets/env3d');
const VFX_SRC = path.join(ROOT, 'public/kaalyuga/vfx');
const VFX_DST = path.join(GODOT_DIR, 'assets/vfx');

fs.mkdirSync(DATA_DIR, { recursive: true });
fs.mkdirSync(ENV3D_DST, { recursive: true });
fs.mkdirSync(VFX_DST, { recursive: true });

fs.writeFileSync(
  path.join(DATA_DIR, 'story_v7.json'),
  JSON.stringify(
    {
      title: 'Kaliyuga: The Bleeding Crown (Canonical v7 Story)',
      exportedAt: new Date().toISOString(),
      prologueScrolls: PROLOGUE_SCROLLS,
      act1LookObjects: ACT1_LOOK_OBJECTS,
      sanjayaCorrections: SANJAYA_CORRECTIONS,
      bossDialogues: {
        dundubhi: DUNDUBHI_DIALOGUE,
        vrikodara: VRIKODARA_DIALOGUE,
      },
      shard1Memory: SHARD_1_MEMORY_SCRIPT,
      ferry1Script: FERRY_1_SCRIPT,
    },
    null,
    2
  )
);

fs.writeFileSync(
  path.join(DATA_DIR, 'hub_v7.json'),
  JSON.stringify(
    {
      stations: VAITARANI_HUB_STATIONS,
      dialogues: HUB_DIALOGUE_NODES,
    },
    null,
    2
  )
);

fs.writeFileSync(
  path.join(DATA_DIR, 'boons_v7.json'),
  JSON.stringify(
    {
      patrons: IMMORTAL_PATRONS,
      boons: CELESTIAL_BOONS,
    },
    null,
    2
  )
);

let envCopied = 0;
if (fs.existsSync(ENV3D_SRC)) {
  for (const file of fs.readdirSync(ENV3D_SRC)) {
    if (file.endsWith('.glb') || file.endsWith('.png')) {
      fs.copyFileSync(path.join(ENV3D_SRC, file), path.join(ENV3D_DST, file));
      envCopied++;
    }
  }
}

let vfxCopied = 0;
if (fs.existsSync(VFX_SRC)) {
  for (const file of fs.readdirSync(VFX_SRC)) {
    if (file.startsWith('clean_') || file.startsWith('telegraph_')) {
      fs.copyFileSync(path.join(VFX_SRC, file), path.join(VFX_DST, file));
      vfxCopied++;
    }
  }
}

console.log(
  `[Godot Export] Wrote story_v7.json (${PROLOGUE_SCROLLS.length} scrolls, ${ACT1_LOOK_OBJECTS.length} LOOK clues, ${SANJAYA_CORRECTIONS.length} corrections), hub_v7.json (${VAITARANI_HUB_STATIONS.length} stations), boons_v7.json (${CELESTIAL_BOONS.length} boons).`
);
console.log(
  `[Godot Assets] Staged ${envCopied} modular env3d files and ${vfxCopied} clean VFX/telegraph sheets into godot_kaliyuga/assets/.`
);
