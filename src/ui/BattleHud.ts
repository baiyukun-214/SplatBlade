// Crisp pixel-art Battle HUD + Boss Stagger/BREAK Bar + Intro Nameplate + Pause/End Modals.

import * as THREE from 'three';
import { TitleFxController } from './TitleFxController';
import './title-screen.css';

export interface HudSnapshot {
  isHub: boolean;
  chapterTitle: string;
  bossName: string;
  bossHp: number;
  bossMaxHp: number;
  bossStagger: number;
  bossMaxStagger: number;
  bossPhase: 1 | 2;
  bossStaggered: boolean;
  bossIntroBanner: string | null;
  playerHp: number;
  playerMaxHp: number;
  critCd: number;
  critMaxCd: number;
  slamCd: number;
  slamMaxCd: number;
  dashCd: number;
  dashMaxCd: number;
  linkAvailable: boolean;
  linkCd: number;
  linkMaxCd: number;
  skill2Label?: string;
  skill3Label?: string;
  interactPrompt: string | null;
}

export interface RunSummary {
  victory: boolean;
  defeatReason?: string;
  chapterName: string;
  elapsedSec: number;
  hitsTaken: number;
  maxCombo: number;
}

export interface BattleHudCallbacks {
  onStart: () => void;
  onTitleResonate: () => void;
  onEnterKingdom: () => void;
  onResume: () => void;
  onRestart: () => void;
  onToggleMute: () => void;
  onToggleEquip: () => void;
  onToggleMap: () => void;
  onInteractClick: () => void;
}

const _proj = new THREE.Vector3();

export class BattleHud {
  private readonly root: HTMLDivElement;
  private readonly combatBars: HTMLDivElement;
  private readonly bossBarWrap: HTMLDivElement;
  private readonly bossNameEl: HTMLSpanElement;
  private readonly hubBannerEl: HTMLDivElement;
  private readonly bossFill: HTMLDivElement;
  private readonly bossTrail: HTMLDivElement;
  private readonly bossStaggerFill: HTMLDivElement;
  private readonly bossIntroEl: HTMLDivElement;
  private readonly bossTag: HTMLSpanElement;
  private readonly bossHpText: HTMLSpanElement;
  private readonly heroFill: HTMLDivElement;
  private readonly heroHpText: HTMLSpanElement;
  private readonly cdCrit: HTMLDivElement;
  private readonly cdSlam: HTMLDivElement;
  private readonly cdDash: HTMLDivElement;
  private readonly cdLink: HTMLDivElement;
  private readonly skill2Lbl: HTMLSpanElement;
  private readonly skill3Lbl: HTMLSpanElement;
  private readonly linkSlot: HTMLDivElement;
  private readonly interactBtn: HTMLButtonElement;
  private readonly floatLayer: HTMLDivElement;
  private readonly titleModal: HTMLDivElement;
  private readonly pauseModal: HTMLDivElement;
  private readonly endModal: HTMLDivElement;
  private readonly endTitle: HTMLDivElement;
  private readonly endStats: HTMLDivElement;
  private readonly muteBadge: HTMLButtonElement;
  private readonly titleFx: TitleFxController;

  private bossTrailPct = 100;

  constructor(private readonly cb: BattleHudCallbacks, hasProgress = false) {
    this.root = document.createElement('div');
    this.root.className = 'battle-hud';

    this.root.innerHTML = `
      <div class="combat-bars hidden">
        <div class="boss-bar-wrap">
          <div class="boss-header">
            <span class="boss-name">OBSIDIAN WARDEN · 遗迹守卫</span>
            <span class="boss-tag"></span>
            <span class="boss-hp-num"></span>
          </div>
          <div class="boss-bar-track">
            <div class="boss-bar-trail"></div>
            <div class="boss-bar-fill"></div>
            <div class="boss-phase-notch"></div>
          </div>
          <div class="boss-stagger-track" title="韧性条：清空后触发 4 秒 BREAK 破防状态 (1.8× 伤害)">
            <div class="boss-stagger-fill"></div>
          </div>
        </div>

        <div class="boss-intro-banner hidden"></div>
        <div class="hub-top-banner hidden">DAWNSTAR CITADEL · 晨星王都（安全区）</div>

        <button type="button" class="interact-prompt hud-btn hidden"></button>

        <div class="hero-hud">
          <div class="hero-hp-row">
            <span class="hero-label">HP</span>
            <div class="hero-bar-track"><div class="hero-bar-fill"></div></div>
            <span class="hero-hp-num"></span>
            <button type="button" class="mute-badge hud-btn map-quick-btn" title="碎星航线图 [TAB]">星图<span class="desktop-key"> [TAB]</span></button>
            <button type="button" class="mute-badge hud-btn equip-quick-btn" title="队伍与装备 [C]">装备<span class="desktop-key"> [C]</span></button>
            <button type="button" class="mute-badge hud-btn mute-toggle-btn" title="静音切换 [M]">SFX ON</button>
          </div>
          <div class="skill-bar">
            <div class="skill-slot"><span class="skill-key">LMB/1</span><span class="skill-lbl">连斩</span></div>
            <div class="skill-slot"><span class="skill-key">2</span><span class="skill-lbl skill2-lbl" style="color:#8ad2ff">天雷突刺</span><div class="skill-cd" data-cd="crit"></div></div>
            <div class="skill-slot"><span class="skill-key">3</span><span class="skill-lbl skill3-lbl" style="color:#ff9b4a">烈焰龙卷</span><div class="skill-cd" data-cd="slam"></div></div>
            <div class="skill-slot"><span class="skill-key">SPC</span><span class="skill-lbl">翻滚</span><div class="skill-cd" data-cd="dash"></div></div>
            <div class="skill-slot link-slot hidden" style="border-color:#5fa8e8"><span class="skill-key">V</span><span class="skill-lbl" style="color:#ecc453">星陨奥义</span><div class="skill-cd" data-cd="link"></div></div>
          </div>
        </div>
      </div>

      <div class="float-layer"></div>

      <section class="modal-overlay title-modal" aria-labelledby="expedition-name">
        <div class="title-scenery" aria-hidden="true"></div>
        <div class="title-memory" aria-hidden="true"></div>
        <div class="title-shade" aria-hidden="true"></div>
        <canvas class="title-atmosphere" aria-hidden="true"></canvas>
        <div class="title-layout">
          <header class="title-mast">
            <span class="title-imprint"><i class="title-seal" aria-hidden="true"></i> Dawnstar Chronicles</span>
            <button type="button" class="title-mute-btn" aria-label="音效与配乐" aria-pressed="true">
              <i class="title-levels" aria-hidden="true"><b></b><b></b><b></b><b></b></i>
              <span class="title-mute-label">声音开启</span>
            </button>
          </header>
          <div class="title-playfield">
            <div class="title-copy">
              <h1 id="expedition-name">碎星远征</h1>
              <div class="title-wordmark" lang="en">Splatblade</div>
              <p class="title-premise">三年前，你在王都的封门令上签下了名字。<br>如今，有人带着它，来请你回家。</p>
              <div class="title-actions">
                <button type="button" class="start-btn"><span class="title-spark" aria-hidden="true"></span>
                  <span>${hasProgress ? '继续征程' : '开始远征'}</span><kbd aria-hidden="true">Enter</kbd>
                </button>
                <button type="button" class="kingdom-btn">前往晨星王都 <span aria-hidden="true">→</span></button>
              </div>
            </div>
            <div class="title-relic">
              <button type="button" class="title-instrument" aria-label="唤醒碎星剑盘" aria-describedby="title-orbit-help">
                <canvas class="title-astrolabe" aria-hidden="true"></canvas>
              </button>
              <span class="title-orbit-hint" id="title-orbit-help" aria-live="polite">拖动星盘旋转 · 轻触唤醒</span>
            </div>
          </div>
          <footer class="title-baseline">
            <span class="title-footnote"><i aria-hidden="true"></i> 回合制战棋冒险</span>
            <a href="/art/credits.txt" target="_blank" rel="noopener">美术署名</a>
          </footer>
        </div>
      </section>

      <div class="modal-overlay pause-modal hidden">
        <div class="end-card">
          <div class="end-title win">PAUSED · 已暂停</div>
          <div class="pause-actions">
            <button type="button" class="end-btn resume-btn">继续战斗 [ESC]</button>
            <button type="button" class="end-btn secondary map-pause-btn">章节星图 [TAB]</button>
            <button type="button" class="end-btn secondary equip-pause-btn">队伍装备 [C]</button>
            <button type="button" class="end-btn secondary restart-pause-btn">重新开始</button>
          </div>
        </div>
      </div>

      <div class="modal-overlay end-modal hidden">
        <div class="end-card">
          <div class="end-title"></div>
          <div class="end-stats"></div>
          <div class="pause-actions">
            <button type="button" class="end-btn map-end-btn">打开星图 / 回晨星王都 [TAB]</button>
            <button type="button" class="end-btn secondary equip-end-btn">整备换装 [C]</button>
            <button type="button" class="end-btn secondary restart-end-btn">再战本关 [ENTER]</button>
          </div>
        </div>
      </div>
    `;

    this.combatBars = this.root.querySelector('.combat-bars')!;
    this.bossBarWrap = this.root.querySelector('.boss-bar-wrap')!;
    this.bossNameEl = this.root.querySelector('.boss-name')!;
    this.hubBannerEl = this.root.querySelector('.hub-top-banner')!;
    this.bossFill = this.root.querySelector('.boss-bar-fill')!;
    this.bossTrail = this.root.querySelector('.boss-bar-trail')!;
    this.bossStaggerFill = this.root.querySelector('.boss-stagger-fill')!;
    this.bossIntroEl = this.root.querySelector('.boss-intro-banner')!;
    this.bossTag = this.root.querySelector('.boss-tag')!;
    this.bossHpText = this.root.querySelector('.boss-hp-num')!;
    this.heroFill = this.root.querySelector('.hero-bar-fill')!;
    this.heroHpText = this.root.querySelector('.hero-hp-num')!;
    this.cdCrit = this.root.querySelector('[data-cd="crit"]')!;
    this.cdSlam = this.root.querySelector('[data-cd="slam"]')!;
    this.cdDash = this.root.querySelector('[data-cd="dash"]')!;
    this.cdLink = this.root.querySelector('[data-cd="link"]')!;
    this.skill2Lbl = this.root.querySelector('.skill2-lbl')!;
    this.skill3Lbl = this.root.querySelector('.skill3-lbl')!;
    this.linkSlot = this.root.querySelector('.link-slot')!;
    this.interactBtn = this.root.querySelector('.interact-prompt')!;
    this.floatLayer = this.root.querySelector('.float-layer')!;
    this.titleModal = this.root.querySelector('.title-modal')!;
    this.pauseModal = this.root.querySelector('.pause-modal')!;
    this.endModal = this.root.querySelector('.end-modal')!;
    this.endTitle = this.root.querySelector('.end-modal .end-title')!;
    this.endStats = this.root.querySelector('.end-stats')!;
    this.muteBadge = this.root.querySelector('.mute-toggle-btn')!;

    this.root.querySelector('.start-btn')?.addEventListener('click', () => this.cb.onStart());
    this.root.querySelector('.kingdom-btn')?.addEventListener('click', () => this.cb.onEnterKingdom());
    this.root.querySelector('.title-mute-btn')?.addEventListener('click', () => this.cb.onToggleMute());
    this.root.querySelector('.resume-btn')?.addEventListener('click', () => this.cb.onResume());
    this.root.querySelector('.restart-pause-btn')?.addEventListener('click', () => this.cb.onRestart());
    this.root.querySelector('.restart-end-btn')?.addEventListener('click', () => this.cb.onRestart());
    this.root.querySelector('.equip-quick-btn')?.addEventListener('click', () => this.cb.onToggleEquip());
    this.root.querySelector('.equip-pause-btn')?.addEventListener('click', () => this.cb.onToggleEquip());
    this.root.querySelector('.equip-end-btn')?.addEventListener('click', () => this.cb.onToggleEquip());
    this.root.querySelector('.map-quick-btn')?.addEventListener('click', () => this.cb.onToggleMap());
    this.root.querySelector('.map-pause-btn')?.addEventListener('click', () => this.cb.onToggleMap());
    this.root.querySelector('.map-end-btn')?.addEventListener('click', () => this.cb.onToggleMap());
    this.interactBtn.addEventListener('click', () => this.cb.onInteractClick());
    this.muteBadge.addEventListener('click', () => this.cb.onToggleMute());
    document.body.appendChild(this.root);

    this.titleFx = new TitleFxController(this.titleModal, this.cb.onTitleResonate);
  }

  private tacticsMode = false;
  private narrativeMode = false;
  private hudMode: 'title' | 'playing' | 'paused' | 'ended' = 'title';

  setTacticsMode(on: boolean): void {
    this.tacticsMode = on;
    this.updateBarsVisibility();
  }

  setNarrativeMode(on: boolean): void {
    this.narrativeMode = on;
    this.updateBarsVisibility();
  }

  private updateBarsVisibility(): void {
    this.combatBars.classList.toggle('hidden', this.hudMode === 'title' || this.tacticsMode || this.narrativeMode);
  }

  setMode(mode: 'title' | 'playing' | 'paused' | 'ended'): void {
    this.hudMode = mode;
    this.titleModal.classList.toggle('hidden', mode !== 'title');
    this.pauseModal.classList.toggle('hidden', mode !== 'paused');
    this.endModal.classList.toggle('hidden', mode !== 'ended');
    this.updateBarsVisibility();
    this.titleFx.setActive(mode === 'title');
  }

  setMuted(muted: boolean): void {
    this.muteBadge.textContent = muted ? 'SFX OFF' : 'SFX ON';
    this.muteBadge.classList.toggle('muted', muted);
    const titleMute = this.root.querySelector('.title-mute-btn');
    titleMute?.setAttribute('aria-pressed', String(!muted));
    const label = titleMute?.querySelector('.title-mute-label');
    if (label) label.textContent = muted ? '声音关闭' : '声音开启';
  }

  update(dt: number, s: HudSnapshot): void {
    this.bossBarWrap.classList.toggle('hidden', s.isHub);
    this.hubBannerEl.classList.toggle('hidden', !s.isHub);
    if (s.bossIntroBanner && !s.isHub) {
      this.bossIntroEl.textContent = s.bossIntroBanner;
      this.bossIntroEl.classList.remove('hidden');
    } else {
      this.bossIntroEl.classList.add('hidden');
    }

    if (s.isHub) {
      this.hubBannerEl.textContent = `${s.chapterTitle}（安全据点）`;
    } else {
      this.bossNameEl.textContent = s.bossName;
      const bossPct = Math.max(0, Math.min(100, (s.bossHp / Math.max(s.bossMaxHp, 1)) * 100));
      this.bossTrailPct += (bossPct - this.bossTrailPct) * (1 - Math.exp(-dt * 4.5));
      if (this.bossTrailPct < bossPct) this.bossTrailPct = bossPct;

      this.bossFill.style.width = `${bossPct.toFixed(2)}%`;
      this.bossTrail.style.width = `${this.bossTrailPct.toFixed(2)}%`;
      this.bossHpText.textContent = `${Math.ceil(s.bossHp)} / ${s.bossMaxHp}`;

      const stagPct = Math.max(0, Math.min(100, (s.bossStagger / Math.max(s.bossMaxStagger, 1)) * 100));
      this.bossStaggerFill.style.width = `${stagPct.toFixed(1)}%`;
      this.bossStaggerFill.classList.toggle('broken', s.bossStaggered);

      if (s.bossStaggered) {
        this.bossTag.textContent = 'BREAK · 破防 1.8x';
        this.bossTag.className = 'boss-tag stagger';
      } else if (s.bossPhase === 2) {
        this.bossTag.textContent = 'PHASE II · 狂暴';
        this.bossTag.className = 'boss-tag phase2';
      } else {
        this.bossTag.textContent = 'PHASE I';
        this.bossTag.className = 'boss-tag';
      }
    }

    if (s.interactPrompt) {
      this.interactBtn.textContent = s.interactPrompt;
      this.interactBtn.classList.remove('hidden');
    } else {
      this.interactBtn.classList.add('hidden');
    }

    const heroPct = Math.max(0, Math.min(100, (s.playerHp / Math.max(s.playerMaxHp, 1)) * 100));
    this.heroFill.style.width = `${heroPct.toFixed(2)}%`;
    this.heroHpText.textContent = `${Math.ceil(s.playerHp)}`;

    if (s.skill2Label) this.skill2Lbl.textContent = s.skill2Label;
    if (s.skill3Label) this.skill3Lbl.textContent = s.skill3Label;
    this.setCd(this.cdCrit, s.critCd, s.critMaxCd);
    this.setCd(this.cdSlam, s.slamCd, s.slamMaxCd);
    this.setCd(this.cdDash, s.dashCd, s.dashMaxCd);

    this.linkSlot.classList.toggle('hidden', !s.linkAvailable);
    if (s.linkAvailable) {
      this.setCd(this.cdLink, s.linkCd, s.linkMaxCd);
    }
  }

  spawnFloatingText(
    text: string,
    worldPos: THREE.Vector3,
    camera: THREE.Camera,
    kind: 'normal' | 'crit' | 'hurt' | 'info' = 'normal',
  ): void {
    _proj.copy(worldPos).project(camera);
    if (_proj.z > 1) return;
    const x = (_proj.x * 0.5 + 0.5) * window.innerWidth + (Math.random() - 0.5) * 26;
    const y = (1 - (_proj.y * 0.5 + 0.5)) * window.innerHeight - 10;

    const el = document.createElement('div');
    el.className = `dmg-float ${kind}`;
    el.textContent = text;
    el.style.left = `${Math.round(x)}px`;
    el.style.top = `${Math.round(y)}px`;
    this.floatLayer.appendChild(el);
    window.setTimeout(() => el.remove(), 760);
  }

  showEnd(summary: RunSummary): void {
    this.endTitle.textContent = summary.victory
      ? `VICTORY · ${summary.chapterName} 已通关`
      : `DEFEATED · ${summary.defeatReason ?? '骑士倒下了'}`;
    this.endTitle.className = `end-title ${summary.victory ? 'win' : 'lose'}`;
    this.endStats.textContent = `耗时 ${summary.elapsedSec.toFixed(1)}s  ·  受击 ${summary.hitsTaken} 次  ·  最高连击 ${summary.maxCombo}`;
    this.setMode('ended');
  }

  resetTrail(): void {
    this.bossTrailPct = 100;
  }

  dispose(): void {
    this.titleFx.dispose();
    this.root.remove();
  }

  private setCd(el: HTMLDivElement, cd: number, maxCd: number): void {
    const pct = maxCd > 0 ? Math.max(0, Math.min(100, (cd / maxCd) * 100)) : 0;
    el.style.height = `${pct.toFixed(1)}%`;
  }
}
