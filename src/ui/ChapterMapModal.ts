// Astral Chapter Star-Map Modal [Tab]:
// Warps seamlessly between Dawnstar Citadel (Hub), Prologue, Act I (Molten Forge),
// Act II (Frost Sanctum — Silas Rival Duel), and Finale (Void Clocktower — 4-Hero Dual Ending!).

import type { GameProgress } from '../story/GameProgress';
import { CHAPTERS, type ChapterId } from '../world/ChapterData';

export class ChapterMapModal {
  private readonly root: HTMLDivElement;
  private open = false;
  private currentChapter: ChapterId = 'prologue';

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
    if (this.open) this.render();
  }

  toggle(force?: boolean): void {
    const next = force !== undefined ? force : !this.open;
    this.open = next;
    this.root.classList.toggle('hidden', !this.open);
    if (this.open) this.render();
  }

  render(): void {
    const clearedPrologue = this.progress.data.prologueCleared;
    const clearedAct1 = this.progress.data.act1Cleared;
    const clearedAct2 = this.progress.data.act2Cleared;
    const ending = this.progress.data.endingTag;
    const bestSpire = this.progress.data.bestSpireFloor ?? 0;
    const order: ChapterId[] = ['hub', 'hub_market', 'hub_observatory', 'hub_vault', 'hub_outpost', 'wilderness', 'spire', 'prologue', 'act1', 'act2', 'finale'];
    if (this.progress.data.secretShrineUnlocked) order.push('secret_shrine');

    const cards = order
      .map((id) => {
        const ch = CHAPTERS[id];
        const locked =
          (!!ch.requiresPrologue && !clearedPrologue) ||
          (!!ch.requiresAct1 && !clearedAct1) ||
          (!!ch.requiresAct2 && !clearedAct2);
        const lockHint = ch.requiresAct2
          ? '通关第二幕后解锁'
          : ch.requiresAct1
            ? '通关第一幕后解锁'
            : '通关序章后解锁';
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
            <div class="mn-sub">${locked ? lockHint : ch.subtitle}</div>
            <div class="mn-desc">${ch.desc}</div>
          </button>
        `;
      })
      .join('');

    this.root.innerHTML = `
      <div class="equip-shell map-shell">
        <div class="equip-header">
          <div class="equip-title">ASTRAL CHART · 晨星王国远征星图</div>
          <button type="button" class="equip-close map-close">关闭 [TAB / ESC]</button>
        </div>
        <div class="map-grid">
          ${cards}
        </div>
      </div>
    `;

    this.root.querySelector('.map-close')?.addEventListener('click', () => {
      this.toggle(false);
      this.onClose();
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
