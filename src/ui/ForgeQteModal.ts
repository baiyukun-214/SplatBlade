// Royal Smithy Star-Iron Forging Rhythm QTE Mini-Game:
// Spend Stardust to enhance Ash's currently equipped weapon (+0 -> +5, +4 ATK & +2% CRIT per rank).
// 3-strike shrinking rhythm ring QTE; landing all 3 Perfect strikes triggers "匠魂大成功" (50% Stardust refund!).
// Includes a "Skip QTE" direct forge button for pure strategy players.

import type { GameProgress } from '../story/GameProgress';
import { ITEMS, type CharacterId } from '../story/StoryData';

export class ForgeQteModal {
  private readonly root: HTMLDivElement;
  private open = false;
  private stage: 'ready' | 'qte' | 'result' = 'ready';
  private strikesDone = 0;
  private perfectCount = 0;
  private ringScale = 1.8;
  private rafId = 0;
  private lastTs = 0;
  private feedback = '';
  private resultMsg = '';
  private resultSub = '';
  private targetWeaponId = '';

  constructor(
    private readonly progress: GameProgress,
    private readonly onSound: (kind: 'hit' | 'perfect' | 'finish') => void,
    private readonly onToast: (speaker: CharacterId, text: string) => void,
    private readonly onEnhanced: () => void,
    private readonly onClose: () => void,
  ) {
    this.root = document.createElement('div');
    this.root.className = 'modal-overlay minigame-modal hidden';
    this.root.addEventListener('pointerdown', (e) => {
      if (e.target === this.root && this.stage !== 'qte') this.close();
    });
    document.body.appendChild(this.root);
    window.addEventListener('keydown', this.onKeyDown);
  }

  get isOpen(): boolean {
    return this.open;
  }

  show(): void {
    this.open = true;
    this.stage = 'ready';
    this.targetWeaponId = this.progress.data.loadouts.ash.weapon ?? 'rust_greatsword';
    this.root.classList.remove('hidden');
    this.render();
  }

  close(): void {
    this.stopLoop();
    this.open = false;
    this.root.classList.add('hidden');
    this.onClose();
  }

  private getCost(lv: number): number {
    return 25 + lv * 20;
  }

  private stopLoop(): void {
    if (this.rafId) {
      cancelAnimationFrame(this.rafId);
      this.rafId = 0;
    }
  }

  private onKeyDown = (e: KeyboardEvent): void => {
    if (!this.open) return;
    if (e.code === 'Space' && this.stage === 'qte') {
      e.preventDefault();
      this.strike();
    } else if (e.code === 'Escape' && this.stage !== 'qte') {
      this.close();
    }
  };

  private startQte(): void {
    const lv = this.progress.getWeaponLevel(this.targetWeaponId);
    const cost = this.getCost(lv);
    if (lv >= 5 || this.progress.data.stardust < cost) return;

    this.stage = 'qte';
    this.strikesDone = 0;
    this.perfectCount = 0;
    this.ringScale = 1.95;
    this.feedback = '第 1 / 3 锤 · 光环缩入红金圈瞬间点击敲击！';
    this.render();

    this.lastTs = performance.now();
    const tick = (now: number) => {
      if (!this.open || this.stage !== 'qte') return;
      const dt = Math.min(0.05, Math.max(0.004, (now - this.lastTs) / 1000));
      this.lastTs = now;

      const speed = 1.05 + this.strikesDone * 0.22;
      this.ringScale -= speed * dt;
      if (this.ringScale < 0.55) {
        // Auto-miss if ring collapses completely
        this.registerStrike(false);
        return;
      }

      const ring = this.root.querySelector<HTMLElement>('.forge-shrink-ring');
      if (ring) {
        ring.style.transform = `translate(-50%, -50%) scale(${this.ringScale.toFixed(3)})`;
      }
      this.rafId = requestAnimationFrame(tick);
    };
    this.rafId = requestAnimationFrame(tick);
  }

  private strike(): void {
    if (this.stage !== 'qte') return;
    const isPerfect = Math.abs(this.ringScale - 1.0) <= 0.2;
    this.registerStrike(isPerfect);
  }

  private registerStrike(isPerfect: boolean): void {
    this.strikesDone++;
    if (isPerfect) {
      this.perfectCount++;
      this.onSound('perfect');
      this.feedback = `★ 完美落锤！（${this.perfectCount}/${this.strikesDone}）`;
    } else {
      this.onSound('hit');
      this.feedback = `敲击完成（火候稍偏）`;
    }

    if (this.strikesDone >= 3) {
      this.completeForge(this.perfectCount === 3);
      return;
    }

    this.ringScale = 1.95;
    const fb = this.root.querySelector<HTMLElement>('.forge-feedback');
    const prog = this.root.querySelector<HTMLElement>('.forge-progress');
    if (fb) fb.textContent = this.feedback;
    if (prog) prog.textContent = `锤炼进度：${this.strikesDone} / 3`;
  }

  private completeForge(masterwork: boolean): void {
    this.stopLoop();
    const lv = this.progress.getWeaponLevel(this.targetWeaponId);
    const cost = this.getCost(lv);
    const nextLv = this.progress.enhanceWeapon(this.targetWeaponId, cost, masterwork);
    const item = ITEMS[this.targetWeaponId];
    this.onSound('finish');
    this.stage = 'result';

    if (masterwork) {
      this.resultMsg = `★ 匠魂大成功！${item?.name ?? '武器'} 升至 +${nextLv}`;
      this.resultSub = `三连完美敲击！已返还 50% 星尘（仅消耗 ${Math.floor(cost * 0.5)} 星尘），累计加成：攻击 +${nextLv * 4}、暴击 +${nextLv * 2}%。`;
      this.onToast('bram', '叮——当！这火候、这手感！团长你打铁比老头子还利落！');
    } else {
      this.resultMsg = `⚒ 锻造完成：${item?.name ?? '武器'} 升至 +${nextLv}`;
      this.resultSub = `累计升阶加成：攻击 +${nextLv * 4}、暴击 +${nextLv * 2}%。`;
    }

    this.onEnhanced();
    this.render();
  }

  private render(): void {
    const item = ITEMS[this.targetWeaponId];
    const lv = this.progress.getWeaponLevel(this.targetWeaponId);
    const cost = this.getCost(lv);
    const canAfford = this.progress.data.stardust >= cost && lv < 5;

    let bodyHtml = '';
    if (this.stage === 'ready') {
      bodyHtml = `
        <div class="forge-card">
          <div class="forge-item-head">
            <span class="forge-ico">${item?.icon ?? '⚔'}</span>
            <div>
              <div class="forge-name">${item?.name ?? '当前主武器'} <span class="forge-lv">+${lv}</span></div>
              <div class="forge-sub">当前升阶加成：攻击 +${lv * 4} · 暴击 +${lv * 2}%</div>
            </div>
          </div>
          <div class="forge-dust-row">
            <span>持有星尘：<b>✦ ${this.progress.data.stardust}</b></span>
            <span>${lv >= 5 ? '已达最高 +5 阶' : `升至 +${lv + 1} 需消耗：<b>✦ ${cost}</b>`}</span>
          </div>
          <div class="mg-hint">三连完美敲击触发「匠魂大成功」，立省 50% 星尘并解锁成就！</div>
          <div class="mg-actions">
            <button type="button" class="end-btn" data-act="qte" ${canAfford ? '' : 'disabled'}>⚒ 开始打铁 QTE</button>
            <button type="button" class="end-btn secondary" data-act="direct" ${canAfford ? '' : 'disabled'}>直接锻造（跳过 QTE）</button>
          </div>
        </div>
      `;
    } else if (this.stage === 'qte') {
      bodyHtml = `
        <div class="forge-qte-stage">
          <div class="forge-progress">锤炼进度：${this.strikesDone} / 3</div>
          <div class="forge-ring-arena" data-act="strike">
            <div class="forge-target-ring"></div>
            <div class="forge-shrink-ring"></div>
            <div class="forge-anvil-core">⚒</div>
          </div>
          <div class="forge-feedback">${this.feedback}</div>
          <button type="button" class="end-btn" data-act="strike">点击落锤 [SPACE]</button>
        </div>
      `;
    } else {
      bodyHtml = `
        <div class="mg-result good">
          <div class="mg-res-title">${this.resultMsg}</div>
          <div class="mg-res-sub">${this.resultSub}</div>
          <div class="mg-actions">
            <button type="button" class="end-btn" data-act="again">继续锻造</button>
            <button type="button" class="end-btn secondary" data-act="close">完成返回</button>
          </div>
        </div>
      `;
    }

    this.root.innerHTML = `
      <div class="equip-shell minigame-shell">
        <div class="equip-header">
          <div class="equip-title">⚒ 王室铁匠铺 · 星铁打铁升阶</div>
          <button type="button" class="equip-close" ${this.stage === 'qte' ? 'disabled' : ''}>关闭 [ESC]</button>
        </div>
        <div class="mg-body">${bodyHtml}</div>
      </div>
    `;

    this.root.querySelector('.equip-close')?.addEventListener('click', () => this.close());
    this.root.querySelector('[data-act="qte"]')?.addEventListener('click', () => this.startQte());
    this.root.querySelector('[data-act="direct"]')?.addEventListener('click', () => this.completeForge(false));
    this.root.querySelectorAll('[data-act="strike"]').forEach((el) => {
      el.addEventListener('pointerdown', (e) => {
        e.preventDefault();
        this.strike();
      });
    });
    this.root.querySelector('[data-act="again"]')?.addEventListener('click', () => {
      this.stage = 'ready';
      this.render();
    });
    this.root.querySelector('[data-act="close"]')?.addEventListener('click', () => this.close());
  }

  dispose(): void {
    this.stopLoop();
    window.removeEventListener('keydown', this.onKeyDown);
    this.root.remove();
  }
}
