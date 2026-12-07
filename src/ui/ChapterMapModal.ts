// Interactive Aethelan Continent & Astral Rift World Map Modal [Tab]:
// Displays the illustrated 16:9 world map (/art/world-map/aethelan-world-map.webp)
// with clickable region pins, unlock states, terrain tags, and a 1-click toggle
// to the classic compact chapter grid.

import './world-map.css';
import type { GameProgress } from '../story/GameProgress';
import { CHAPTERS, type ChapterId } from '../world/ChapterData';

interface MapPin {
  id: ChapterId;
  x: number;
  y: number;
  kind: 'hub' | 'story' | 'boss' | 'rift' | 'wild';
  tags: readonly string[];
}

const WORLD_PINS: readonly MapPin[] = [
  { id: 'prologue', x: 39.5, y: 87.0, kind: 'story', tags: ['石桥窄道', '浅滩', '遗迹撞柱'] },
  { id: 'wilderness', x: 32.5, y: 78.0, kind: 'wild', tags: ['80m荒野', '明雷遭遇', '野外宝箱'] },
  { id: 'hub', x: 50.2, y: 65.5, kind: 'hub', tags: ['7间可进室内', '10位NPC', '铁匠/酒馆/演武场'] },
  { id: 'hub_market', x: 44.5, y: 69.5, kind: 'hub', tags: ['商业街', '船票调查', '夜间暗巷'] },
  { id: 'hub_observatory', x: 56.5, y: 60.5, kind: 'hub', tags: ['观星露台', '圣殿前庭'] },
  { id: 'hub_vault', x: 50.5, y: 72.5, kind: 'hub', tags: ['王都地下', '旧星核密库'] },
  { id: 'act1', x: 25.5, y: 49.0, kind: 'boss', tags: ['44m火山高台', '熔岩河道', '自爆熔岩桶'] },
  { id: 'hub_outpost', x: 42.0, y: 38.0, kind: 'hub', tags: ['极北前哨', '篝火烹饪'] },
  { id: 'act2', x: 53.5, y: 34.5, kind: 'boss', tags: ['44m碎镜冰湖', '冰面滑行', '古星环'] },
  { id: 'spire', x: 61.5, y: 24.5, kind: 'rift', tags: ['域外浮岛', '无尽爬塔', '星渊悬崖'] },
  { id: 'finale', x: 71.5, y: 18.5, kind: 'rift', tags: ['域外星隙终局', '锁链浮岛', '双结局'] },
  { id: 'secret_shrine', x: 80.5, y: 50.0, kind: 'boss', tags: ['灰烬海岸秘境', '双首领试炼'] },
];

export class ChapterMapModal {
  private readonly root: HTMLDivElement;
  private open = false;
  private currentChapter: ChapterId = 'prologue';
  private selectedId: ChapterId = 'hub';
  private viewMode: 'atlas' | 'grid' = 'atlas';

  constructor(
    private readonly progress: GameProgress,
    private readonly onSelectChapter: (id: ChapterId) => void,
    private readonly onClose: () => void,
  ) {
    this.root = document.createElement('div');
    this.root.className = 'modal-overlay map-modal hidden';
    document.body.appendChild(this.root);
  }

  get isOpen(): boolean {
    return this.open;
  }

  setCurrent(id: ChapterId): void {
    this.currentChapter = id;
    this.selectedId = id;
    if (this.open) this.render();
  }

  toggle(force?: boolean): void {
    const next = force !== undefined ? force : !this.open;
    this.open = next;
    this.root.classList.toggle('hidden', !this.open);
    if (this.open) {
      this.selectedId = this.currentChapter;
      this.render();
    }
  }

  private isLocked(id: ChapterId): { locked: boolean; hint: string } {
    const ch = CHAPTERS[id];
    const clearedPrologue = this.progress.data.prologueCleared;
    const clearedAct1 = this.progress.data.act1Cleared;
    const clearedAct2 = this.progress.data.act2Cleared;
    if (ch.requiresAct2 && !clearedAct2) return { locked: true, hint: '通关第二幕后解锁' };
    if (ch.requiresAct1 && !clearedAct1) return { locked: true, hint: '通关第一幕后解锁' };
    if (ch.requiresPrologue && !clearedPrologue) return { locked: true, hint: '通关序章后解锁' };
    return { locked: false, hint: ch.subtitle };
  }

  render(): void {
    const ending = this.progress.data.endingTag;
    const bestSpire = this.progress.data.bestSpireFloor ?? 0;
    const visiblePins = WORLD_PINS.filter(
      (p) => p.id !== 'secret_shrine' || this.progress.data.secretShrineUnlocked,
    );

    const selPin = visiblePins.find((p) => p.id === this.selectedId) ?? visiblePins[0];
    const selCh = CHAPTERS[selPin.id];
    const selLock = this.isLocked(selPin.id);
    const selActive = selPin.id === this.currentChapter;

    const pinsHtml = visiblePins
      .map((pin) => {
        const ch = CHAPTERS[pin.id];
        const { locked } = this.isLocked(pin.id);
        const active = pin.id === this.currentChapter;
        const selected = pin.id === selPin.id;
        return `
          <button
            type="button"
            class="atlas-pin kind-${pin.kind} ${active ? 'is-current' : ''} ${selected ? 'is-selected' : ''} ${locked ? 'is-locked' : ''}"
            style="left:${pin.x}%;top:${pin.y}%;"
            data-pin="${pin.id}"
            title="${ch.name}"
          >
            <span class="atlas-pin-dot"></span>
            <span class="atlas-pin-label">${ch.name.split('·')[0].trim()}</span>
          </button>
        `;
      })
      .join('');

    const order: ChapterId[] = [
      'hub', 'hub_market', 'hub_observatory', 'hub_vault', 'hub_outpost',
      'wilderness', 'spire', 'prologue', 'act1', 'act2', 'finale',
    ];
    if (this.progress.data.secretShrineUnlocked) order.push('secret_shrine');

    const cards = order
      .map((id) => {
        const ch = CHAPTERS[id];
        const { locked, hint } = this.isLocked(id);
        const active = id === this.currentChapter;
        const badge =
          id === 'spire' && bestSpire > 0
            ? `· 最高第 ${bestSpire} 层`
            : id === 'finale' && ending
              ? ending === 'crown'
                ? '· 已达成结局A 晨星重光'
                : '· 已达成结局B 碎星黎明'
              : active
                ? '· 当前所在'
                : '';
        return `
          <button type="button" class="map-node ${active ? 'active' : ''} ${locked ? 'locked' : ''}" data-ch="${id}">
            <div class="mn-code">${ch.code} ${badge}</div>
            <div class="mn-name">${ch.name}</div>
            <div class="mn-sub">${locked ? hint : ch.subtitle}</div>
            <div class="mn-desc">${ch.desc}</div>
          </button>
        `;
      })
      .join('');

    const bodyHtml =
      this.viewMode === 'atlas'
        ? `
          <div class="atlas-layout">
            <div class="atlas-stage">
              <img class="atlas-img" src="/art/world-map/aethelan-world-map.webp" alt="艾瑟兰大陆与域外星隙全图" />
              <div class="atlas-region-tag" style="left:69%;top:9%;">域外战场 · 碎星裂隙</div>
              <div class="atlas-region-tag" style="left:19%;top:36%;">赤炉山脉</div>
              <div class="atlas-region-tag" style="left:48%;top:22%;">永霜圣境</div>
              <div class="atlas-region-tag" style="left:82%;top:42%;">灰烬海岸</div>
              ${pinsHtml}
            </div>
            <div class="atlas-inspector">
              <div class="ai-head">
                <div>
                  <div class="ai-code">${selCh.code}${selActive ? ' · 当前所在' : ''}</div>
                  <div class="ai-name">${selCh.name}</div>
                </div>
                <button type="button" class="ai-go-btn ${selLock.locked ? 'locked' : ''}" data-travel="${selPin.id}" ${selLock.locked ? 'disabled' : ''}>
                  ${selLock.locked ? selLock.hint : selActive ? '留在此处' : '星门跃迁出发 →'}
                </button>
              </div>
              <div class="ai-desc">${selCh.desc}</div>
              <div class="ai-tags">
                ${selPin.tags.map((t) => `<span class="ai-tag">${t}</span>`).join('')}
              </div>
            </div>
          </div>
        `
        : `<div class="map-grid">${cards}</div>`;

    this.root.innerHTML = `
      <div class="equip-shell map-shell atlas-shell">
        <div class="equip-header">
          <div class="equip-title">ASTRAL ATLAS · 艾瑟兰大陆与域外星隙</div>
          <div class="atlas-header-actions">
            <button type="button" class="atlas-mode-btn" data-toggle-view="1">
              ${this.viewMode === 'atlas' ? '切换列表视图' : '切换大陆舆图'}
            </button>
            <button type="button" class="equip-close map-close">关闭 [TAB / ESC]</button>
          </div>
        </div>
        ${bodyHtml}
      </div>
    `;

    this.root.querySelector('.map-close')?.addEventListener('click', () => {
      this.toggle(false);
      this.onClose();
    });
    this.root.querySelector('[data-toggle-view]')?.addEventListener('click', () => {
      this.viewMode = this.viewMode === 'atlas' ? 'grid' : 'atlas';
      this.render();
    });
    this.root.querySelectorAll<HTMLButtonElement>('[data-pin]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const id = btn.dataset.pin as ChapterId;
        if (this.selectedId === id && !this.isLocked(id).locked) {
          this.toggle(false);
          this.onSelectChapter(id);
          return;
        }
        this.selectedId = id;
        this.render();
      });
    });
    this.root.querySelector<HTMLButtonElement>('[data-travel]')?.addEventListener('click', (e) => {
      const id = (e.currentTarget as HTMLButtonElement).dataset.travel as ChapterId;
      if (this.isLocked(id).locked) return;
      this.toggle(false);
      this.onSelectChapter(id);
    });
    this.root.querySelectorAll<HTMLButtonElement>('.map-node[data-ch]').forEach((btn) => {
      btn.addEventListener('click', () => {
        if (btn.classList.contains('locked')) return;
        const id = btn.dataset.ch as ChapterId;
        this.toggle(false);
        this.onSelectChapter(id);
      });
    });
  }

  dispose(): void {
    this.root.remove();
  }
}
