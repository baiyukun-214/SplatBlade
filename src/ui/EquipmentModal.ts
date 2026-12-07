// Stylish 3-Column JRPG Party, Equipment & High-Tier Spell Loadout Screen [C].
// - Top: 4-character party roster (locked members show mysterious ??? silhouette)
// - Left: Character anime portrait stage with rotating golden arcane ring + 5 live stat bars
// - Center: 4-slot equipment & spell paperdoll with rarity glow borders
// - Right: Inventory grid with instant click-to-equip and live stat comparison

import { GameProgress } from '../story/GameProgress';
import { CHARACTERS, ITEMS, type CharacterId, type EquipSlot, type GearItem } from '../story/StoryData';

const SLOT_META: { slot: EquipSlot; label: string }[] = [
  { slot: 'weapon', label: '主武器' },
  { slot: 'armor', label: '战甲 / 披风' },
  { slot: 'relic', label: '星核护符' },
  { slot: 'spell', label: '高阶法术 [3]' },
];

const ROSTER: CharacterId[] = ['ash', 'lyra', 'bram', 'silas'];

const PIXEL_ICON_IDS = new Set([
  'rust_greatsword', 'warden_emberblade', 'starlight_astrolabe', 'bram_warhammer',
  'armor_citadel_chainmail', 'relic_morningstar_seal', 'starlight_oath_ring', 'relic_tipsy_dice',
  'relic_stardew_vial', 'relic_star_lantern_charm', 'spell_ground_slam', 'spell_chain_lightning',
  'silas_frostblade', 'void_end_blade',
]);

function renderGearIcon(item: GearItem | null | undefined, fallback = '＋'): string {
  if (!item) return fallback;
  if (!PIXEL_ICON_IDS.has(item.id)) return item.icon;
  return `<img src="/art/icons/${item.id}.webp" alt="${item.name}" style="width:30px;height:30px;image-rendering:pixelated;object-fit:contain;vertical-align:middle;" onerror="this.replaceWith(document.createTextNode('${item.icon}'))" />`;
}

export class EquipmentModal {
  private readonly root: HTMLDivElement;
  private selectedChar: CharacterId = 'ash';
  private selectedSlot: EquipSlot = 'weapon';
  private open = false;

  constructor(
    private readonly progress: GameProgress,
    private readonly onChanged: () => void,
    private readonly onClose: () => void,
    private readonly onOpenForge?: () => void,
  ) {
    this.root = document.createElement('div');
    this.root.className = 'modal-overlay equip-modal hidden';
    document.body.appendChild(this.root);
  }

  get isOpen(): boolean {
    return this.open;
  }

  toggle(force?: boolean): void {
    const next = force !== undefined ? force : !this.open;
    this.open = next;
    this.root.classList.toggle('hidden', !this.open);
    if (this.open) this.render();
  }

  render(): void {
    const charId = this.selectedChar;
    const prof = CHARACTERS[charId];
    const unlocked = this.progress.hasPartyMember(charId);
    const stats = this.progress.computeStats(charId);

    const tabsHtml = ROSTER.map((id) => {
      const p = CHARACTERS[id];
      const has = this.progress.hasPartyMember(id);
      const active = id === charId ? 'active' : '';
      return `
        <button type="button" class="party-tab ${active} ${has ? '' : 'locked'}" data-char="${id}">
          <span class="pt-name">${has ? p.name : '???'}</span>
          <span class="pt-role">${has ? p.title : p.unlockHint}</span>
        </button>
      `;
    }).join('');

    const slotsHtml = SLOT_META.map(({ slot, label }) => {
      const item = this.progress.getEquippedItem(charId, slot);
      const active = slot === this.selectedSlot ? 'active' : '';
      const rarity = item ? item.rarity : 'empty';
      const enh = item && slot === 'weapon' ? this.progress.getWeaponLevel(item.id) : 0;
      return `
        <button type="button" class="equip-slot ${active} rarity-${rarity}" data-slot="${slot}">
          <span class="es-icon">${renderGearIcon(item)}</span>
          <span class="es-info">
            <span class="es-label">${label}</span>
            <span class="es-name">${item ? `${item.name}${enh > 0 ? ` +${enh}` : ''}` : '未装备'}</span>
          </span>
        </button>
      `;
    }).join('');

    const candidates = this.progress.data.inventory
      .map((id) => ITEMS[id])
      .filter((item): item is GearItem => !!item && item.slot === this.selectedSlot && (!item.owner || item.owner === charId));

    const equippedId = this.progress.data.loadouts[charId]?.[this.selectedSlot];
    const invHtml =
      candidates.length === 0
        ? `<div class="inv-empty">当前槽位暂无可替换的装备或法术，推进剧情击败强敌可解锁更多传说神装。</div>`
        : candidates
            .map((item) => {
              const isEq = item.id === equippedId;
              const statTags = this.formatStatTags(item);
              return `
                <button type="button" class="inv-card rarity-${item.rarity} ${isEq ? 'equipped' : ''}" data-item="${item.id}">
                  <div class="inv-head">
                    <span class="inv-icon">${renderGearIcon(item, '')}</span>
                    <span class="inv-title">${item.name}</span>
                    <span class="inv-badge">${isEq ? '已装备' : this.rarityLabel(item.rarity)}</span>
                  </div>
                  <div class="inv-tags">${statTags}</div>
                  <div class="inv-desc">${item.desc}</div>
                </button>
              `;
            })
            .join('');

    this.root.innerHTML = `
      <div class="equip-shell">
        <div class="equip-header">
          <div class="equip-title">PARTY & ARSENAL · 队伍与装备法术</div>
          <div class="party-tabs">${tabsHtml}</div>
          <button type="button" class="equip-close">关闭 [C / ESC]</button>
        </div>

        <div class="equip-grid">
          <div class="equip-stage">
            <div class="stage-portrait-box">
              <div class="arcane-ring"></div>
              ${
                unlocked
                  ? `<img class="stage-portrait" src="${prof.portrait}" alt="${prof.name}" onerror="this.classList.add('broken')" />
                     <div class="stage-fallback">${prof.name}<br/><span>${prof.title}</span></div>`
                  : `<div class="stage-locked">?<br/><span>${prof.unlockHint}</span></div>`
              }
            </div>
            <div class="stage-meta">
              <div class="stage-name">${unlocked ? `${prof.name} · ${prof.title}` : '未解锁伙伴'}</div>
              <div class="stage-role">${unlocked ? prof.role : prof.unlockHint}</div>
            </div>
            <div class="stat-bars">
              ${this.statBar('生命 HP', `${stats.maxHp}`, Math.min(100, (stats.maxHp / 220) * 100))}
              ${this.statBar('攻击 ATK', `${stats.atk}`, Math.min(100, (stats.atk / 55) * 100))}
              ${this.statBar('暴击 CRIT', `${stats.critChance}%`, Math.min(100, stats.critChance))}
              ${this.statBar('移速 SPD', `${Math.round(stats.speedMult * 100)}%`, Math.min(100, stats.speedMult * 75))}
              ${this.statBar('冷却缩减', `${Math.round((1 - stats.cdMult) * 100)}%`, Math.min(100, (1 - stats.cdMult) * 200))}
            </div>
          </div>

          <div class="equip-center">
            <div class="col-title">当前配装槽位</div>
            <div class="slot-list">${slotsHtml}</div>
            ${this.onOpenForge ? `<button type="button" class="equip-forge-btn">⚒ 星铁打铁升阶 · 持有星尘 ✦${this.progress.data.stardust}</button>` : ''}
            <div class="story-badge">
              <span>持有星尘：✦ ${this.progress.data.stardust}</span>
              <span>战果：击败强敌 ${this.progress.data.victories} 次</span>
            </div>
          </div>

          <div class="equip-right">
            <div class="col-title">行囊 · ${SLOT_META.find((s) => s.slot === this.selectedSlot)?.label}</div>
            <div class="inv-list">${invHtml}</div>
          </div>
        </div>
      </div>
    `;

    // Bind interactions
    this.root.querySelector('.equip-close')?.addEventListener('click', () => {
      this.toggle(false);
      this.onClose();
    });
    this.root.querySelector('.equip-forge-btn')?.addEventListener('click', () => {
      this.toggle(false);
      this.onOpenForge?.();
    });
    this.root.querySelectorAll<HTMLButtonElement>('.party-tab').forEach((btn) => {
      btn.addEventListener('click', () => {
        const id = btn.dataset.char as CharacterId;
        if (!this.progress.hasPartyMember(id)) return;
        this.selectedChar = id;
        this.render();
      });
    });
    this.root.querySelectorAll<HTMLButtonElement>('.equip-slot').forEach((btn) => {
      btn.addEventListener('click', () => {
        this.selectedSlot = btn.dataset.slot as EquipSlot;
        this.render();
      });
    });
    this.root.querySelectorAll<HTMLButtonElement>('.inv-card').forEach((btn) => {
      btn.addEventListener('click', () => {
        const itemId = btn.dataset.item;
        if (!itemId || !this.progress.hasPartyMember(this.selectedChar)) return;
        if (this.progress.equip(this.selectedChar, itemId)) {
          this.onChanged();
          this.render();
        }
      });
    });
  }

  dispose(): void {
    this.root.remove();
  }

  private statBar(label: string, val: string, pct: number): string {
    return `
      <div class="st-row">
        <span class="st-lbl">${label}</span>
        <div class="st-track"><div class="st-fill" style="width:${pct.toFixed(0)}%"></div></div>
        <span class="st-val">${val}</span>
      </div>
    `;
  }

  private rarityLabel(r: string): string {
    if (r === 'legendary') return '传说';
    if (r === 'epic') return '史诗';
    if (r === 'rare') return '精良';
    return '普通';
  }

  private formatStatTags(item: GearItem): string {
    const tags: string[] = [];
    if (item.stats.atk) tags.push(`攻击 +${item.stats.atk}`);
    if (item.stats.hp) tags.push(`生命 +${item.stats.hp}`);
    if (item.stats.crit) tags.push(`暴击 +${item.stats.crit}%`);
    if (item.stats.speed) tags.push(`移速 +${item.stats.speed}%`);
    if (item.stats.cdReduce) tags.push(`冷却 -${item.stats.cdReduce}%`);
    if (item.stats.dmgReduce) tags.push(`减伤 +${item.stats.dmgReduce}%`);
    return tags.map((t) => `<span class="stat-pill">${t}</span>`).join('');
  }
}
