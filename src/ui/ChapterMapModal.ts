// Astral Chapter Star-Map Modal [Tab]:
// Lets players warp seamlessly between the Hub Sanctum, Prologue (Ruin Tundra),
// Act I (Molten Forge — new 28-color obsidian-magma palette + Bram joins!),
// and previews Act II (Frost Sanctum).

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
    const order: ChapterId[] = ['hub', 'prologue', 'act1'];

    const cards = order
      .map((id) => {
        const ch = CHAPTERS[id];
        const locked = !!ch.requiresPrologue && !clearedPrologue;
        const active = id === this.currentChapter;
        return `
          <button type="button" class="map-node ${active ? 'active' : ''} ${locked ? 'locked' : ''}" data-ch="${id}">
            <div class="mn-code">${ch.code} ${active ? '· 当前所在' : ''}</div>
            <div class="mn-name">${ch.name}</div>
            <div class="mn-sub">${locked ? '通关序章后解锁' : ch.subtitle}</div>
            <div class="mn-desc">${ch.desc}</div>
          </button>
        `;
      })
      .join('');

    this.root.innerHTML = `
      <div class="equip-shell map-shell">
        <div class="equip-header">
          <div class="equip-title">ASTRAL CHART · 碎星浮岛航线图</div>
          <button type="button" class="equip-close map-close">关闭 [TAB / ESC]</button>
        </div>
        <div class="map-grid">
          ${cards}
          <div class="map-node locked preview">
            <div class="mn-code">ACT II · 敬请期待</div>
            <div class="mn-name">第二幕 · 霜寂星坛</div>
            <div class="mn-sub">先敌后友 · 霜刃影武者「塞拉斯」</div>
            <div class="mn-desc">时间冻结的冰晶圣所。塞拉斯立绘已就位，敬请期待下一章节更新。</div>
          </div>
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
