// HD-2D Pixel Tactics HUD:
// - Top CTB Turn Order Bar + Shared Party SP Crystals + Quick Buttons
// - Bottom-Left Active Unit Card + Hover Tactical Forecast (Damage / Flank / Pillar Smash)
// - Bottom-Center Command Bar (Move / Undo / 4 Skills [1-4] / Wait [Space])
// - World-Space Overhead HP / Shield / Stagger bars for every unit on the 3D board.

import * as THREE from 'three';
import './escort.css';
import { TurnOrder } from './TurnOrder';
import './battle-header.css';
import type { EscortCue } from './TacticsGrid';
import type { TacticsSkillDef, TacticsUnit } from './TacticsTypes';

export interface TacticsForecast {
  title: string;
  lines: string[];
  accent?: 'crit' | 'warn' | 'heal' | 'normal';
}

export interface EscortObjective {
  cue: EscortCue | null;
  control: string;
  progress: string;
  detail: string;
  danger: boolean;
}

export interface TacticsHudState {
  active: boolean;
  chapterTitle: string;
  round: number;
  sp: number;
  maxSp: number;
  linkGauge: number;
  linkBurstMode: boolean;
  turnQueue: TacticsUnit[];
  units: TacticsUnit[];
  currentUnit: TacticsUnit | null;
  isPlayerTurn: boolean;
  hasMoved: boolean;
  canUndoMove: boolean;
  selectedSkillIdx: number; // -1 = move mode, 0..3 = skill index
  forecast: TacticsForecast | null;
  bannerText: string | null;
  escort: EscortObjective | null;
  chargingWardenUid: string | null;
  releasingWarden: boolean;
}

export interface TacticsHudCallbacks {
  onSelectMove: () => void;
  onUndoMove: () => void;
  onSelectSkill: (idx: number) => void;
  onSelectLinkBurst: () => void;
  onWait: () => void;
  onToggleMap: () => void;
  onToggleEquip: () => void;
  onToggleMute: () => void;
}

const _proj = new THREE.Vector3();

export class TacticsHud {
  private readonly root: HTMLDivElement;
  private readonly turnOrder: TurnOrder;
  private readonly unitRing: HTMLDivElement;
  private readonly spRow: HTMLDivElement;
  private readonly linkRow: HTMLDivElement;
  private readonly roundLabel: HTMLSpanElement;
  private readonly chapterName: HTMLElement;
  private readonly weatherLabel: HTMLSpanElement;
  private readonly wardenWarning: HTMLDivElement;
  private readonly escortCard: HTMLDivElement;
  private readonly escortProgress: HTMLSpanElement;
  private readonly escortControl: HTMLSpanElement;
  private readonly escortDetail: HTMLSpanElement;
  private readonly unitCard: HTMLDivElement;
  private readonly forecastBox: HTMLDivElement;
  private readonly cmdBar: HTMLDivElement;
  private readonly bannerEl: HTMLDivElement;
  private readonly overheadLayer: HTMLDivElement;
  private readonly unitBars = new Map<string, HTMLDivElement>();
  private lastCmdKey = '';

  constructor(private readonly cb: TacticsHudCallbacks) {
    this.root = document.createElement('div');
    this.root.className = 'tactics-hud hidden';
    this.root.innerHTML = `
      <div class="tactics-top-bar">
        <div class="tactics-top-left">
          <div class="battle-chapter">
            <span class="battle-round"></span>
            <strong class="battle-chapter-name"></strong>
          </div>
          <span class="tactics-weather-note hidden">细雨天气 · 雷系技能伤害 +15%</span>
          <div class="tactics-sp-row" title="全队共享战技点 (SP)：普攻 +1，战技消耗 1~3"></div>
          <div class="tactics-link-row" title="连携奥义条：夹击/背刺/地形机关/破防快速充能，满 100% 可释放不耗回合的「星陨连携」[V]"></div>
        </div>
        <div class="tactics-turn-strip" role="group" aria-label="预计行动顺序"></div>
        <div class="tactics-top-right">
          <button type="button" class="mute-badge hud-btn tac-map-btn" title="星图 [Tab]">星图</button>
          <button type="button" class="mute-badge hud-btn tac-equip-btn" title="装备 [C]">装备</button>
          <button type="button" class="mute-badge hud-btn tac-mute-btn" title="切换音效">音效</button>
        </div>
        <div class="tac-warden-warning" role="status" hidden></div>
        <div class="tac-escort-card" hidden>
          <strong>护送米娅至南岸</strong><span class="tac-escort-progress"></span>
          <span class="tac-escort-detail" aria-live="polite"></span>
          <span class="tac-escort-control"></span>
        </div>
      </div>

      <div class="tactics-phase-banner hidden"></div>
      <div class="tactics-overhead-layer"><div class="tactics-unit-ring" aria-hidden="true" hidden></div></div>

      <div class="tactics-bottom-dock">
        <div class="tactics-unit-card"></div>
        <div class="tactics-center-col">
          <div class="tactics-forecast hidden"></div>
          <div class="tactics-cmd-bar"></div>
        </div>
      </div>
    `;

    this.turnOrder = new TurnOrder(this.root.querySelector('.tactics-turn-strip')!);
    this.unitRing = this.root.querySelector('.tactics-unit-ring')!;
    this.spRow = this.root.querySelector('.tactics-sp-row')!;
    this.linkRow = this.root.querySelector('.tactics-link-row')!;
    this.roundLabel = this.root.querySelector('.battle-round')!;
    this.chapterName = this.root.querySelector('.battle-chapter-name')!;
    this.weatherLabel = this.root.querySelector('.tactics-weather-note')!;
    this.wardenWarning = this.root.querySelector('.tac-warden-warning')!;
    this.escortCard = this.root.querySelector('.tac-escort-card')!;
    this.escortProgress = this.root.querySelector('.tac-escort-progress')!;
    this.escortControl = this.root.querySelector('.tac-escort-control')!;
    this.escortDetail = this.root.querySelector('.tac-escort-detail')!;
    this.unitCard = this.root.querySelector('.tactics-unit-card')!;
    this.forecastBox = this.root.querySelector('.tactics-forecast')!;
    this.cmdBar = this.root.querySelector('.tactics-cmd-bar')!;
    this.bannerEl = this.root.querySelector('.tactics-phase-banner')!;
    this.overheadLayer = this.root.querySelector('.tactics-overhead-layer')!;

    this.root.querySelector('.tac-map-btn')?.addEventListener('click', () => this.cb.onToggleMap());
    this.root.querySelector('.tac-equip-btn')?.addEventListener('click', () => this.cb.onToggleEquip());
    this.root.querySelector('.tac-mute-btn')?.addEventListener('click', () => this.cb.onToggleMute());

    document.body.appendChild(this.root);
  }

  setVisible(on: boolean): void {
    this.root.classList.toggle('hidden', !on);
    if (!on) this.clearOverhead();
  }

  setRain(on: boolean): void {
    this.weatherLabel.classList.toggle('hidden', !on);
  }

  renderState(s: TacticsHudState): void {
    this.root.classList.toggle('hidden', !s.active);
    if (!s.active) return;

    const parts = s.chapterTitle.split(' · ');
    const name = parts.pop() ?? s.chapterTitle;
    const round = [...parts, `第 ${s.round} 轮`].join(' · ');
    if (this.roundLabel.textContent !== round) this.roundLabel.textContent = round;
    if (this.chapterName.textContent !== name) this.chapterName.textContent = name;
    this.wardenWarning.hidden = !s.chargingWardenUid;
    if (s.chargingWardenUid) {
      const text = s.releasingWarden ? '守卫重击落下' : '守卫已举剑 · 下次行动击中斜纹格';
      if (this.wardenWarning.textContent !== text) this.wardenWarning.textContent = text;
    }
    this.escortCard.hidden = !s.escort;
    if (s.escort) {
      this.escortCard.classList.toggle('in-danger', s.escort.danger);
      this.escortProgress.textContent = s.escort.progress;
      this.escortCard.dataset.cue = s.escort.cue ?? '';
      const detail = (s.escort.cue ? '落点预览 · ' : '') + s.escort.detail;
      if (this.escortDetail.textContent !== detail) this.escortDetail.textContent = detail;
      this.escortControl.textContent = s.escort.control;
    }

    // SP Crystals
    let spHtml = '<span class="sp-lbl">SP</span>';
    for (let i = 0; i < s.maxSp; i++) {
      spHtml += `<span class="sp-gem ${i < s.sp ? 'filled' : ''}">◆</span>`;
    }
    spHtml += `<span class="sp-num">${s.sp}/${s.maxSp}</span>`;
    this.spRow.innerHTML = spHtml;

    const linkPct = Math.max(0, Math.min(100, Math.round(s.linkGauge)));
    const linkReady = linkPct >= 100;
    this.linkRow.classList.toggle('ready', linkReady);
    this.linkRow.innerHTML = `
      <span class="link-lbl">连携</span>
      <div class="link-track"><div class="link-fill" style="width:${linkPct}%"></div></div>
      <span class="link-num">${linkReady ? 'MAX [V]' : `${linkPct}%`}</span>
    `;

    this.turnOrder.render(s.turnQueue, s.units, s.chargingWardenUid, s.releasingWarden);

    // Banner
    if (s.bannerText) {
      this.bannerEl.textContent = s.bannerText;
      this.bannerEl.classList.remove('hidden');
    } else {
      this.bannerEl.classList.add('hidden');
    }

    // Active Unit Card
    const u = s.currentUnit;
    if (u) {
      const hpPct = Math.max(0, Math.min(100, (u.hp / Math.max(1, u.maxHp)) * 100));
      const avatar = u.portrait
        ? `<img src="${u.portrait}" alt="${u.name}" />`
        : `<div class="unit-card-fallback" style="background:${u.accentColor}">${u.name.slice(0, 1)}</div>`;
      this.unitCard.innerHTML = `
        <div class="unit-card-avatar" style="border-color:${u.accentColor}">${avatar}</div>
        <div class="unit-card-info">
          <div class="unit-card-name">${u.name} <span class="unit-card-title">${u.title}</span></div>
          <div class="unit-card-hp-track">
            <div class="unit-card-hp-fill" style="width:${hpPct.toFixed(1)}%"></div>
          </div>
          <div class="unit-card-stats">
            <span>HP ${Math.ceil(u.hp)}/${u.maxHp}${u.shield > 0 ? ` <b style="color:#7be0ff">+${Math.ceil(u.shield)}盾</b>` : ''}</span>
            <span>ATK ${Math.round(u.atk)} · MOV ${u.move}</span>
          </div>
        </div>
      `;
    }

    // Forecast
    if (s.forecast) {
      this.forecastBox.className = `tactics-forecast ${s.forecast.accent ?? 'normal'}`;
      this.forecastBox.innerHTML = `
        <div class="forecast-title">${s.forecast.title}</div>
        <div class="forecast-lines">${s.forecast.lines.map((l) => `<span>${l}</span>`).join('')}</div>
      `;
    } else {
      this.forecastBox.className = 'tactics-forecast hidden';
    }

    // Command Bar (rebuild only when state changes to keep clicks rock-solid)
    const cmdKey = u
      ? `${u.uid}|${s.isPlayerTurn}|${s.hasMoved}|${s.canUndoMove}|${s.selectedSkillIdx}|${s.sp}|${s.linkGauge >= 100}|${s.linkBurstMode}|${u.skills.map((k) => k.id).join(',')}`
      : 'none';
    if (cmdKey !== this.lastCmdKey) {
      this.lastCmdKey = cmdKey;
      this.rebuildCommands(s);
    }
  }

  private rebuildCommands(s: TacticsHudState): void {
    const u = s.currentUnit;
    if (!u || !s.isPlayerTurn) {
      this.cmdBar.innerHTML = `<div class="tactics-enemy-thinking">${u ? `${u.name} 行动中……` : '等待回合推进…'}</div>`;
      return;
    }

    const moveActive = s.selectedSkillIdx === -1 && !s.linkBurstMode;
    const moveBtn = s.canUndoMove
      ? `<button type="button" class="tac-cmd-btn undo-btn" data-act="undo"><span class="tac-key">Z</span><span class="tac-ico">↩</span><span class="tac-lbl">撤销移动</span></button>`
      : `<button type="button" class="tac-cmd-btn ${moveActive ? 'active' : ''}" data-act="move" ${s.hasMoved ? 'disabled' : ''}>
           <span class="tac-key">M</span><span class="tac-ico">👣</span><span class="tac-lbl">${s.hasMoved ? '已移动' : '移动'}</span>
         </button>`;

    const skillBtns = u.skills
      .map((sk: TacticsSkillDef, idx: number) => {
        const cantAfford = sk.spCost > s.sp;
        const active = !s.linkBurstMode && s.selectedSkillIdx === idx;
        const costTag = sk.spCost === 0 ? '+1 SP' : `${sk.spCost} SP`;
        return `
          <button type="button" class="tac-cmd-btn skill-btn ${active ? 'active' : ''} ${sk.spCost >= 3 ? 'ult' : ''}"
                  data-skill="${idx}" ${cantAfford ? 'disabled' : ''} title="${sk.desc}">
            <span class="tac-key">${idx + 1}</span>
            <span class="tac-cost ${sk.spCost === 0 ? 'gain' : ''}">${costTag}</span>
            <span class="tac-ico">${sk.icon}</span>
            <span class="tac-lbl">${sk.name}</span>
          </button>
        `;
      })
      .join('');

    const linkBtn = s.linkGauge >= 100
      ? `<button type="button" class="tac-cmd-btn link-burst-btn ${s.linkBurstMode ? 'active' : ''}" data-act="link" title="消耗 100% 连携值，降下不消耗本回合的超大范围星陨奥义！">
           <span class="tac-key">V</span><span class="tac-cost gain">FREE</span><span class="tac-ico">☄</span><span class="tac-lbl">星陨连携</span>
         </button>`
      : '';

    const waitBtn = `
      <button type="button" class="tac-cmd-btn wait-btn" data-act="wait" title="结束当前角色回合 [SPACE]">
        <span class="tac-key">SPC</span><span class="tac-ico">⏭</span><span class="tac-lbl">待机</span>
      </button>
    `;

    this.cmdBar.innerHTML = `${moveBtn}${skillBtns}${linkBtn}${waitBtn}`;

    this.cmdBar.querySelectorAll<HTMLButtonElement>('[data-act="move"]').forEach((b) =>
      b.addEventListener('click', () => this.cb.onSelectMove()),
    );
    this.cmdBar.querySelectorAll<HTMLButtonElement>('[data-act="undo"]').forEach((b) =>
      b.addEventListener('click', () => this.cb.onUndoMove()),
    );
    this.cmdBar.querySelectorAll<HTMLButtonElement>('[data-act="link"]').forEach((b) =>
      b.addEventListener('click', () => this.cb.onSelectLinkBurst()),
    );
    this.cmdBar.querySelectorAll<HTMLButtonElement>('[data-act="wait"]').forEach((b) =>
      b.addEventListener('click', () => this.cb.onWait()),
    );
    this.cmdBar.querySelectorAll<HTMLButtonElement>('[data-skill]').forEach((b) =>
      b.addEventListener('click', () => this.cb.onSelectSkill(Number(b.dataset.skill))),
    );
  }

  /** Projects miniature HP / Shield / Stagger bars above every live unit on the 3D board. */
  updateOverhead(units: TacticsUnit[], activeUid: string | null, camera: THREE.Camera, worldMatrix: THREE.Matrix4): void {
    const aliveIds = new Set<string>();
    const inspectedUid = this.turnOrder.inspectedUid;
    let ringVisible = false;
    for (const u of units) {
      if (u.dead) continue;
      aliveIds.add(u.uid);
      let el = this.unitBars.get(u.uid);
      if (!el) {
        el = document.createElement('div');
        el.className = `tac-unit-bar ${u.team} ${u.isBoss ? 'boss' : ''}`;
        el.innerHTML = `
          <div class="tub-head"><span class="tub-name"></span><span class="tub-tags"></span></div>
          <div class="tub-hp-track"><div class="tub-hp-fill"></div><div class="tub-shield-fill"></div></div>
          <div class="tub-stag-track"><div class="tub-stag-fill"></div></div>
        `;
        this.overheadLayer.appendChild(el);
        this.unitBars.set(u.uid, el);
      }

      const inspected = inspectedUid === u.uid;
      el.classList.toggle('is-inspected', inspected);
      if (inspected) {
        _proj.copy(u.visual.root.position).applyMatrix4(worldMatrix).project(camera);
        ringVisible = Math.abs(_proj.z) <= 1;
        this.unitRing.style.left = `${(_proj.x + 1) * 50}%`;
        this.unitRing.style.top = `${(1 - _proj.y) * 50}%`;
      }
      const headY = u.isBoss ? 3.5 : 2.15;
      _proj.copy(u.visual.root.position).setY(headY).applyMatrix4(worldMatrix).project(camera);
      if (_proj.z > 1) {
        el.style.display = 'none';
        continue;
      }
      el.style.display = '';
      el.style.left = `${Math.round((_proj.x * 0.5 + 0.5) * window.innerWidth)}px`;
      el.style.top = `${Math.round((1 - (_proj.y * 0.5 + 0.5)) * window.innerHeight)}px`;
      el.classList.toggle('active', u.uid === activeUid);

      const nameEl = el.querySelector('.tub-name')!;
      const suffix = this.turnOrder.suffix(u.uid);
      nameEl.textContent = suffix ? `${u.name} · ${suffix}` : u.name;
      const tagsEl = el.querySelector('.tub-tags')!;
      const tags: string[] = [];
      if (u.broken) tags.push('BREAK');
      if (u.vulnTurns > 0) tags.push('易伤');
      if (u.shield > 0) tags.push(`盾${Math.ceil(u.shield)}`);
      tagsEl.textContent = tags.join(' ');

      const hpPct = Math.max(0, Math.min(100, (u.hp / Math.max(1, u.maxHp)) * 100));
      const shPct = Math.max(0, Math.min(100, (u.shield / Math.max(1, u.maxHp)) * 100));
      (el.querySelector('.tub-hp-fill') as HTMLElement).style.width = `${hpPct.toFixed(1)}%`;
      (el.querySelector('.tub-shield-fill') as HTMLElement).style.width = `${shPct.toFixed(1)}%`;

      const stagTrack = el.querySelector('.tub-stag-track') as HTMLElement;
      stagTrack.style.display = u.team === 'enemy' ? '' : 'none';
      if (u.team === 'enemy') {
        const stagPct = Math.max(0, Math.min(100, (u.stagger / Math.max(1, u.maxStagger)) * 100));
        const fill = el.querySelector('.tub-stag-fill') as HTMLElement;
        fill.style.width = `${stagPct.toFixed(1)}%`;
        fill.classList.toggle('broken', u.broken);
      }
    }

    this.unitRing.hidden = !ringVisible;
    for (const [uid, el] of this.unitBars) {
      if (!aliveIds.has(uid)) {
        el.remove();
        this.unitBars.delete(uid);
      }
    }
  }

  clearOverhead(): void {
    this.turnOrder.clear();
    this.unitRing.hidden = true;
    for (const el of this.unitBars.values()) el.remove();
    this.unitBars.clear();
  }

  dispose(): void {
    this.clearOverhead();
    this.root.remove();
  }
}
