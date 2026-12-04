// Pre-Battle Party Deployment & Roster Selection Modal (战前编队 / 出战选人).
// 100% data-driven from HERO_ROSTER — automatically supports unlimited future characters!

import type { GameProgress } from '../story/GameProgress';
import type { ChapterConfig } from '../world/ChapterData';
import { CHAPTER_ENCOUNTERS, ENEMY_ROSTER, HERO_ROSTER } from './TacticsRoster';
import type { UnitBlueprint } from './TacticsTypes';

export interface DeployModalCallbacks {
  onDeploy: (selectedHeroIds: string[]) => void;
  onOpenEquip: () => void;
  onCancelToHub: () => void;
}

export class DeployModal {
  private readonly root: HTMLDivElement;
  private readonly headerTitle: HTMLDivElement;
  private readonly enemySummary: HTMLDivElement;
  private readonly squadBar: HTMLDivElement;
  private readonly rosterGrid: HTMLDivElement;
  private readonly inspector: HTMLDivElement;
  private readonly deployBtn: HTMLButtonElement;
  private readonly unlockAllChk: HTMLInputElement;

  private open = false;
  private maxSlots = 4;
  private selectedIds: string[] = [];
  private inspectId = 'ash';
  private lockedExcludeId: string | null = null;
  private unlockAllPreview = false;

  constructor(
    private readonly progress: GameProgress,
    private readonly cb: DeployModalCallbacks,
  ) {
    this.root = document.createElement('div');
    this.root.className = 'modal-overlay deploy-modal hidden';
    this.root.innerHTML = `
      <div class="deploy-shell">
        <div class="deploy-header">
          <div>
            <div class="deploy-kicker">TACTICAL DEPLOYMENT · 战前出征编队</div>
            <div class="deploy-title"></div>
          </div>
          <div class="deploy-enemy-summary"></div>
          <label class="deploy-trial-toggle" title="勾选后可自由体验全部角色出战（方便多角色测试）">
            <input type="checkbox" class="deploy-unlock-chk" />
            <span>全角色自由编队</span>
          </label>
        </div>

        <div class="deploy-body">
          <div class="deploy-left">
            <div class="deploy-section-title">出战顺位（点击箭头调整站位，点击头像取消）</div>
            <div class="deploy-squad-bar"></div>
            <div class="deploy-section-title">角色名册（支持无限扩展新角色 · 点击上阵/下阵）</div>
            <div class="deploy-roster-grid"></div>
          </div>
          <div class="deploy-inspector"></div>
        </div>

        <div class="deploy-footer">
          <button type="button" class="end-btn secondary deploy-hub-btn">返回晨星王都</button>
          <button type="button" class="end-btn secondary deploy-equip-btn">整备装备 [C]</button>
          <button type="button" class="end-btn deploy-go-btn">⚔ 全军出击 · 开始战棋 [ENTER]</button>
        </div>
      </div>
    `;

    this.headerTitle = this.root.querySelector('.deploy-title')!;
    this.enemySummary = this.root.querySelector('.deploy-enemy-summary')!;
    this.squadBar = this.root.querySelector('.deploy-squad-bar')!;
    this.rosterGrid = this.root.querySelector('.deploy-roster-grid')!;
    this.inspector = this.root.querySelector('.deploy-inspector')!;
    this.deployBtn = this.root.querySelector('.deploy-go-btn')!;
    this.unlockAllChk = this.root.querySelector('.deploy-unlock-chk')!;

    this.unlockAllChk.addEventListener('change', () => {
      this.unlockAllPreview = this.unlockAllChk.checked;
      this.render();
    });
    this.root.querySelector('.deploy-hub-btn')?.addEventListener('click', () => {
      this.close();
      this.cb.onCancelToHub();
    });
    this.root.querySelector('.deploy-equip-btn')?.addEventListener('click', () => {
      this.cb.onOpenEquip();
    });
    this.deployBtn.addEventListener('click', () => {
      if (this.selectedIds.length === 0) return;
      const out = [...this.selectedIds];
      this.close();
      this.cb.onDeploy(out);
    });

    document.body.appendChild(this.root);
  }

  get isOpen(): boolean {
    return this.open;
  }

  showForChapter(cfg: ChapterConfig): void {
    const enc = CHAPTER_ENCOUNTERS[cfg.id] ?? CHAPTER_ENCOUNTERS.prologue!;
    this.maxSlots = enc.playerSpawns.length;
    this.lockedExcludeId = cfg.id === 'act2' ? 'silas' : null;
    this.headerTitle.textContent = `${cfg.code} · ${cfg.name}`;

    // Enemy summary pills
    const bossNames = enc.enemies
      .map((e) => e.nameOverride ?? ENEMY_ROSTER[e.blueprintId]?.name ?? e.blueprintId)
      .slice(0, 4);
    this.enemySummary.innerHTML = `<span class="dep-en-lbl">敌方配置 (${enc.enemies.length}名)：</span>${bossNames.join(' · ')}`;

    // Default squad: forced heroes + unlocked party up to maxSlots
    const defaults: string[] = [];
    for (const id of [...(enc.forcedHeroes ?? ['ash']), ...this.progress.data.unlockedParty]) {
      if (HERO_ROSTER[id] && id !== this.lockedExcludeId && !defaults.includes(id)) {
        defaults.push(id);
      }
      if (defaults.length >= this.maxSlots) break;
    }
    this.selectedIds = defaults.length > 0 ? defaults : ['ash'];
    this.inspectId = this.selectedIds[0];

    this.open = true;
    this.root.classList.remove('hidden');
    this.render();
  }

  confirmIfOpen(): void {
    if (!this.open || this.selectedIds.length === 0) return;
    const out = [...this.selectedIds];
    this.close();
    this.cb.onDeploy(out);
  }

  close(): void {
    this.open = false;
    this.root.classList.add('hidden');
  }

  private isUnlocked(id: string): boolean {
    if (this.unlockAllPreview) return true;
    if (id === 'ash' || id === 'lyra') return true;
    return this.progress.data.unlockedParty.includes(id as 'ash' | 'lyra' | 'bram' | 'silas') || this.selectedIds.includes(id);
  }

  private render(): void {
    // 1. Deployed Squad Slots
    let slotsHtml = '';
    for (let i = 0; i < this.maxSlots; i++) {
      const id = this.selectedIds[i];
      const bp = id ? HERO_ROSTER[id] : null;
      if (bp) {
        const av = bp.portrait
          ? `<img src="${bp.portrait}" alt="${bp.name}" />`
          : `<span style="background:${bp.accentColor}">${bp.name.slice(0, 1)}</span>`;
        slotsHtml += `
          <div class="dep-slot filled" data-slot="${i}" data-id="${bp.id}" style="border-color:${bp.accentColor}">
            <div class="dep-slot-num">位次 ${i + 1}</div>
            <div class="dep-slot-av">${av}</div>
            <div class="dep-slot-name">${bp.name}</div>
            <div class="dep-slot-arrows">
              <button type="button" class="dep-arr" data-move="-1" data-idx="${i}" ${i === 0 ? 'disabled' : ''}>◀</button>
              <button type="button" class="dep-arr" data-move="1" data-idx="${i}" ${i === this.selectedIds.length - 1 ? 'disabled' : ''}>▶</button>
            </div>
          </div>
        `;
      } else {
        slotsHtml += `
          <div class="dep-slot empty">
            <div class="dep-slot-num">位次 ${i + 1}</div>
            <div class="dep-slot-empty-txt">空位</div>
          </div>
        `;
      }
    }
    this.squadBar.innerHTML = slotsHtml;

    this.squadBar.querySelectorAll<HTMLButtonElement>('.dep-arr').forEach((btn) => {
      btn.addEventListener('click', (e) => {
        e.stopPropagation();
        const idx = Number(btn.dataset.idx);
        const dir = Number(btn.dataset.move);
        const swap = idx + dir;
        if (swap < 0 || swap >= this.selectedIds.length) return;
        const tmp = this.selectedIds[idx];
        this.selectedIds[idx] = this.selectedIds[swap];
        this.selectedIds[swap] = tmp;
        this.render();
      });
    });

    this.squadBar.querySelectorAll<HTMLElement>('.dep-slot.filled').forEach((el) => {
      el.addEventListener('click', () => {
        const id = el.dataset.id!;
        this.inspectId = id;
        if (this.selectedIds.length > 1) {
          this.selectedIds = this.selectedIds.filter((x) => x !== id);
        }
        this.render();
      });
    });

    // 2. Full Hero Roster Grid
    const allHeroes = Object.values(HERO_ROSTER);
    this.rosterGrid.innerHTML = allHeroes
      .map((bp: UnitBlueprint) => {
        const excluded = bp.id === this.lockedExcludeId;
        const unlocked = !excluded && this.isUnlocked(bp.id);
        const deployedIdx = this.selectedIds.indexOf(bp.id);
        const deployed = deployedIdx >= 0;
        const inspected = this.inspectId === bp.id;
        const av = bp.portrait
          ? `<img src="${bp.portrait}" alt="${bp.name}" />`
          : `<div class="dep-card-fallback" style="background:${bp.accentColor}">${bp.name.slice(0, 1)}</div>`;
        const badge = excluded
          ? '<span class="dep-badge warn">本关敌方首领</span>'
          : deployed
            ? `<span class="dep-badge on">已上阵 #${deployedIdx + 1}</span>`
            : unlocked
              ? '<span class="dep-badge">待命</span>'
              : '<span class="dep-badge lock">未解锁</span>';
        return `
          <button type="button" class="dep-hero-card ${deployed ? 'deployed' : ''} ${inspected ? 'inspected' : ''} ${!unlocked ? 'locked' : ''}"
                  data-hero="${bp.id}" style="--hero-accent:${bp.accentColor}">
            <div class="dep-card-av">${av}</div>
            <div class="dep-card-meta">
              <div class="dep-card-name">${bp.name} ${badge}</div>
              <div class="dep-card-role">${bp.role}</div>
              <div class="dep-card-mini">HP ${bp.stats.maxHp} · ATK ${bp.stats.atk} · MOV ${bp.stats.move}</div>
            </div>
          </button>
        `;
      })
      .join('');

    this.rosterGrid.querySelectorAll<HTMLButtonElement>('.dep-hero-card').forEach((btn) => {
      const id = btn.dataset.hero!;
      btn.addEventListener('mouseenter', () => {
        if (this.inspectId !== id) {
          this.inspectId = id;
          this.renderInspector();
        }
      });
      btn.addEventListener('click', () => {
        this.inspectId = id;
        const excluded = id === this.lockedExcludeId;
        if (excluded || !this.isUnlocked(id)) {
          this.renderInspector();
          return;
        }
        if (this.selectedIds.includes(id)) {
          if (this.selectedIds.length > 1) {
            this.selectedIds = this.selectedIds.filter((x) => x !== id);
          }
        } else if (this.selectedIds.length < this.maxSlots) {
          this.selectedIds.push(id);
        }
        this.render();
      });
    });

    this.deployBtn.disabled = this.selectedIds.length === 0;
    this.deployBtn.textContent = `⚔ 全军出击 (${this.selectedIds.length}/${this.maxSlots}) [ENTER]`;
    this.renderInspector();
  }

  private renderInspector(): void {
    const bp = HERO_ROSTER[this.inspectId];
    if (!bp) return;
    const av = bp.portrait
      ? `<img src="${bp.portrait}" alt="${bp.name}" />`
      : `<div class="dep-insp-fallback" style="background:${bp.accentColor}">${bp.name.slice(0, 1)}</div>`;

    this.inspector.innerHTML = `
      <div class="dep-insp-head">
        <div class="dep-insp-av" style="border-color:${bp.accentColor}">${av}</div>
        <div>
          <div class="dep-insp-name">${bp.name}</div>
          <div class="dep-insp-title">${bp.title} · ${bp.role}</div>
          <div class="dep-insp-stats">
            <span>HP <b>${bp.stats.maxHp}</b></span>
            <span>ATK <b>${bp.stats.atk}</b></span>
            <span>SPD <b>${bp.stats.spd}</b></span>
            <span>MOV <b>${bp.stats.move}</b></span>
          </div>
        </div>
      </div>
      ${bp.trait ? `<div class="dep-insp-trait">✦ 专属特性：${bp.trait}</div>` : ''}
      <div class="dep-insp-skills">
        ${bp.skills
          .map(
            (sk, idx) => `
          <div class="dep-skill-row">
            <div class="dep-sk-top">
              <span class="dep-sk-name">[${idx + 1}] ${sk.icon} ${sk.name}</span>
              <span class="dep-sk-cost ${sk.spCost === 0 ? 'gain' : ''}">${sk.spCost === 0 ? '+1 SP' : `${sk.spCost} SP`} · 射程${sk.maxRange}</span>
            </div>
            <div class="dep-sk-desc">${sk.desc}</div>
          </div>
        `,
          )
          .join('')}
      </div>
    `;
  }

  dispose(): void {
    this.root.remove();
  }
}
