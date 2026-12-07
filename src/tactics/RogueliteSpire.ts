// Endless Shattered Spire — Roguelite Tactics Tower Climb (无尽碎星塔).
// - 12 synergistic Tactical Blessings (Thunder / Flame / Frost / Guard)
// - Endless procedural encounter generator cycling all 4 biome palettes + Boss every 3rd floor
// - 3-Choose-1 HD-2D Blessing Picker Modal between floors!

import type { Rarity } from '../story/StoryData';
import { FORGE_PALETTE, FROST_PALETTE, RUIN_PALETTE, VOID_PALETTE, type BiomePalette } from '../world/ChapterData';
import type { ChapterEncounter, EncounterSpawn } from './TacticsTypes';

export type BlessingId =
  | 'thunder_flank'
  | 'thunder_break_sp'
  | 'thunder_haste'
  | 'flame_knockback'
  | 'flame_crit_burn'
  | 'flame_atk_up'
  | 'frost_backstab'
  | 'frost_vuln_amp'
  | 'frost_sp_start'
  | 'guard_fortress'
  | 'guard_kill_heal'
  | 'star_meteor_cd';

export interface SpireBlessing {
  id: BlessingId;
  name: string;
  school: '雷电' | '烈焰' | '霜影' | '铁壁' | '星辉';
  rarity: Rarity;
  icon: string;
  desc: string;
}

export const SPIRE_BLESSINGS: Record<BlessingId, SpireBlessing> = {
  thunder_flank: {
    id: 'thunder_flank',
    name: '雷鸣夹击',
    school: '雷电',
    rarity: 'legendary',
    icon: '⚡',
    desc: '触发「夹击追击」时额外降下天雷轰击目标，追加 +40 雷伤与 +22 削韧！',
  },
  thunder_break_sp: {
    id: 'thunder_break_sp',
    name: '碎星过载',
    school: '雷电',
    rarity: 'epic',
    icon: '🌩',
    desc: '全队任意角色触发 BREAK 破防时，团队回复 +2 SP 且全员行动条 +25！',
  },
  thunder_haste: {
    id: 'thunder_haste',
    name: '疾风雷步',
    school: '雷电',
    rarity: 'rare',
    icon: '💨',
    desc: '全队移动力 +1 格、速度 +12，抢占先手与绕背更容易！',
  },
  flame_knockback: {
    id: 'flame_knockback',
    name: '熔核冲击',
    school: '烈焰',
    rarity: 'legendary',
    icon: '💥',
    desc: '所有击退距离 +1 格，且撞柱/撞怪伤害翻倍（+90 伤 +60 削韧）！',
  },
  flame_crit_burn: {
    id: 'flame_crit_burn',
    name: '余烬爆燃',
    school: '烈焰',
    rarity: 'epic',
    icon: '🔥',
    desc: '暴击伤害倍率从 1.45× 提升至 1.85×，且暴击时附加「易伤」2 回合！',
  },
  flame_atk_up: {
    id: 'flame_atk_up',
    name: '炽火战意',
    school: '烈焰',
    rarity: 'rare',
    icon: '⚔',
    desc: '全队攻击力 +22%、暴击率 +15%！',
  },
  frost_backstab: {
    id: 'frost_backstab',
    name: '极寒影杀',
    school: '霜影',
    rarity: 'legendary',
    icon: '❄',
    desc: '任意角色背后攻击伤害额外 +50%，并推迟目标行动条 35 点！',
  },
  frost_vuln_amp: {
    id: 'frost_vuln_amp',
    name: '霜裂增幅',
    school: '霜影',
    rarity: 'epic',
    icon: '💠',
    desc: '处于「易伤」或「BREAK」状态的敌人，受到的伤害再额外 +30%！',
  },
  frost_sp_start: {
    id: 'frost_sp_start',
    name: '星辉充能',
    school: '霜影',
    rarity: 'rare',
    icon: '✦',
    desc: '每层开局 SP 直接拉满至 5/5，且每回合开始若 SP=0 自动回复 +1！',
  },
  guard_fortress: {
    id: 'guard_fortress',
    name: '晨星壁垒',
    school: '铁壁',
    rarity: 'epic',
    icon: '🛡',
    desc: '每层开战全队直接获得 65 点护盾，且过层回复提升至 45% 生命！',
  },
  guard_kill_heal: {
    id: 'guard_kill_heal',
    name: '凯旋饮血',
    school: '铁壁',
    rarity: 'rare',
    icon: '💚',
    desc: '击杀敌人时，为击杀者回复 35 HP 并获得 30 点护盾！',
  },
  star_meteor_cd: {
    id: 'star_meteor_cd',
    name: '星陨祝福',
    school: '星辉',
    rarity: 'legendary',
    icon: '☄',
    desc: '所有 3-SP 终极奥义大招的消耗永久降低为 2 SP！',
  },
};

const SPIRE_PALETTES: BiomePalette[] = [RUIN_PALETTE, FORGE_PALETTE, FROST_PALETTE, VOID_PALETTE];

export function getSpireFloorPalette(floor: number): BiomePalette {
  return SPIRE_PALETTES[(Math.max(1, floor) - 1) % SPIRE_PALETTES.length];
}

export function generateSpireEncounter(floor: number): {
  title: string;
  isBossFloor: boolean;
  encounter: ChapterEncounter;
} {
  const isBossFloor = floor % 3 === 0;
  const scaleHp = 1 + (floor - 1) * 0.14;
  const scaleAtk = 1 + (floor - 1) * 0.08;

  const enemies: EncounterSpawn[] = [];
  if (isBossFloor) {
    const bossCycle = Math.floor(floor / 3) % 4;
    const bossBp =
      bossCycle === 1
        ? 'boss_forge_lord'
        : bossCycle === 2
          ? 'boss_silas'
          : bossCycle === 3
            ? 'boss_shattered_archon'
            : 'boss_warden';
    const bossName =
      bossCycle === 1
        ? `锻造之王 · ${floor}层领主`
        : bossCycle === 2
          ? `霜影幻象 · ${floor}层领主`
          : bossCycle === 3
            ? `碎星执政官 · ${floor}层领主`
            : `碎星守卫 · ${floor}层领主`;
    const baseBossHp = bossBp === 'boss_shattered_archon' ? 480 : bossBp === 'boss_forge_lord' ? 440 : bossBp === 'boss_silas' ? 420 : 380;
    enemies.push({
      blueprintId: bossBp,
      gx: 0,
      gz: -2,
      hpOverride: Math.round(baseBossHp * scaleHp),
      atkOverride: Math.round(35 * scaleAtk),
      nameOverride: bossName,
    });
    const guardBp = floor >= 6 ? 'chained_monolith' : 'brute';
    const flankBp = floor >= 6 ? 'astral_scout' : 'caster';
    enemies.push({ blueprintId: guardBp, gx: -2, gz: -1, hpOverride: Math.round(155 * scaleHp), atkOverride: Math.round(27 * scaleAtk) });
    enemies.push({ blueprintId: guardBp, gx: 2, gz: -1, hpOverride: Math.round(155 * scaleHp), atkOverride: Math.round(27 * scaleAtk) });
    enemies.push({ blueprintId: flankBp, gx: 0, gz: -4, hpOverride: Math.round(95 * scaleHp), atkOverride: Math.round(25 * scaleAtk) });
  } else {
    const count = Math.min(6, 4 + Math.floor(floor / 3));
    const slots: Array<{ gx: number; gz: number }> = [
      { gx: -2, gz: -1 },
      { gx: 2, gz: -1 },
      { gx: 0, gz: -2 },
      { gx: -3, gz: -2 },
      { gx: 3, gz: -2 },
      { gx: 0, gz: -4 },
    ];
    for (let i = 0; i < count; i++) {
      const roll = (floor * 7 + i * 3) % 6;
      const bpId =
        floor >= 4 && roll === 5
          ? 'chained_monolith'
          : floor >= 4 && roll === 3
            ? 'astral_scout'
            : roll === 0
              ? 'brute'
              : roll === 1 || roll === 4
                ? 'caster'
                : 'grunt';
      const baseHp = bpId === 'chained_monolith' ? 185 : bpId === 'brute' ? 145 : bpId === 'astral_scout' ? 110 : bpId === 'caster' ? 80 : 95;
      const baseAtk = bpId === 'chained_monolith' ? 30 : bpId === 'astral_scout' ? 28 : bpId === 'brute' ? 27 : bpId === 'caster' ? 24 : 22;
      enemies.push({
        blueprintId: bpId,
        gx: slots[i].gx,
        gz: slots[i].gz,
        hpOverride: Math.round(baseHp * scaleHp),
        atkOverride: Math.round(baseAtk * scaleAtk),
      });
    }
  }

  return {
    title: isBossFloor ? `碎星塔 第 ${floor} 层 · BOSS 试炼` : `碎星塔 第 ${floor} 层`,
    isBossFloor,
    encounter: {
      playerSpawns: [
        { gx: -1, gz: 3 },
        { gx: 1, gz: 3 },
        { gx: -3, gz: 2 },
        { gx: 3, gz: 2 },
      ],
      enemies,
    },
  };
}

/** Picks 3 distinct random blessings not yet owned by the player. */
export function rollBlessingChoices(owned: Set<BlessingId>): SpireBlessing[] {
  const pool = Object.values(SPIRE_BLESSINGS).filter((b) => !owned.has(b.id));
  const list = pool.length >= 3 ? pool : Object.values(SPIRE_BLESSINGS);
  const shuffled = [...list].sort(() => Math.random() - 0.5);
  return shuffled.slice(0, 3);
}

/** 3-Choose-1 HD-2D Roguelite Blessing Picker Modal. */
export class BlessingModal {
  private readonly root: HTMLDivElement;
  private open = false;

  constructor(private readonly onPick: (id: BlessingId) => void) {
    this.root = document.createElement('div');
    this.root.className = 'modal-overlay blessing-modal hidden';
    document.body.appendChild(this.root);
  }

  get isOpen(): boolean {
    return this.open;
  }

  show(clearedFloor: number, choices: SpireBlessing[], owned: BlessingId[]): void {
    this.open = true;
    this.root.classList.remove('hidden');

    const ownedPills = owned
      .map((id) => SPIRE_BLESSINGS[id])
      .filter(Boolean)
      .map((b) => `<span class="bl-owned-pill">${b.icon} ${b.name}</span>`)
      .join('');

    this.root.innerHTML = `
      <div class="blessing-shell">
        <div class="bl-kicker">SHATTERED SPIRE · 第 ${clearedFloor} 层突破成功！</div>
        <div class="bl-title">选择一项「星辉祝福」进入第 ${clearedFloor + 1} 层</div>
        ${ownedPills ? `<div class="bl-owned-row">当前已拥祝福：${ownedPills}</div>` : ''}
        <div class="bl-cards">
          ${choices
            .map(
              (b) => `
            <button type="button" class="bl-card rarity-${b.rarity}" data-bid="${b.id}">
              <div class="bl-card-school">${b.school}系 · ${b.rarity.toUpperCase()}</div>
              <div class="bl-card-ico">${b.icon}</div>
              <div class="bl-card-name">${b.name}</div>
              <div class="bl-card-desc">${b.desc}</div>
              <div class="bl-card-cta">选择此祝福 ▶</div>
            </button>
          `,
            )
            .join('')}
        </div>
      </div>
    `;

    this.root.querySelectorAll<HTMLButtonElement>('.bl-card').forEach((btn) => {
      btn.addEventListener('click', () => {
        const id = btn.dataset.bid as BlessingId;
        this.close();
        this.onPick(id);
      });
    });
  }

  close(): void {
    this.open = false;
    this.root.classList.add('hidden');
  }

  dispose(): void {
    this.root.remove();
  }
}
