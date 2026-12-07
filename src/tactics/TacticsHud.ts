import * as THREE from 'three';
import './escort.css';
import { TurnOrder } from './TurnOrder';
import './battle-header.css';
import type { EscortCue } from './TacticsGrid';
import { TacticsCommands } from './TacticsCommands';
import type { TacticsUnit } from './TacticsTypes';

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
  touchAction: '确认移动' | '确认施放' | null;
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
  onConfirmTouch: () => void;
  onToggleMap: () => void;
  onToggleEquip: () => void;
  onToggleMute: () => void;
}

const _proj = new THREE.Vector3();

export class TacticsHud {
  private readonly root: HTMLDivElement;
  private readonly menuToggle: HTMLButtonElement;
  private readonly turnOrder: TurnOrder;
  private readonly unitRing: HTMLDivElement;
  private readonly commands: TacticsCommands;
  private readonly roundLabel: HTMLSpanElement;
  private readonly chapterName: HTMLElement;
  private readonly weatherLabel: HTMLSpanElement;
  private readonly wardenWarning: HTMLDivElement;
  private readonly escortCard: HTMLDivElement;
  private readonly escortProgress: HTMLSpanElement;
  private readonly escortControl: HTMLSpanElement;
  private readonly escortDetail: HTMLSpanElement;
  private readonly bannerEl: HTMLDivElement;
  private readonly overheadLayer: HTMLDivElement;
  private readonly unitBars = new Map<string, HTMLDivElement>();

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
        </div>
        <div class="tactics-turn-strip" role="group" aria-label="预计行动顺序"></div>
        <div class="tactics-top-right">
          <div class="tac-menu-backdrop" aria-hidden="true"></div>
          <button type="button" class="hud-btn tac-menu-toggle" aria-controls="tac-utility-actions" aria-expanded="false">菜单</button>
          <div class="tac-utility-actions" id="tac-utility-actions" role="group" aria-label="战斗菜单">
            <button type="button" class="mute-badge hud-btn tac-map-btn" title="星图 [Tab]">星图</button>
            <button type="button" class="mute-badge hud-btn tac-equip-btn" title="装备 [C]">装备</button>
            <button type="button" class="mute-badge hud-btn tac-mute-btn" title="切换音效">音效</button>
          </div>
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

      <div class="tactics-bottom-dock"></div>
    `;

    this.turnOrder = new TurnOrder(this.root.querySelector('.tactics-turn-strip')!);
    this.unitRing = this.root.querySelector('.tactics-unit-ring')!;
    this.roundLabel = this.root.querySelector('.battle-round')!;
    this.chapterName = this.root.querySelector('.battle-chapter-name')!;
    this.weatherLabel = this.root.querySelector('.tactics-weather-note')!;
    this.wardenWarning = this.root.querySelector('.tac-warden-warning')!;
    this.escortCard = this.root.querySelector('.tac-escort-card')!;
    this.escortProgress = this.root.querySelector('.tac-escort-progress')!;
    this.escortControl = this.root.querySelector('.tac-escort-control')!;
    this.escortDetail = this.root.querySelector('.tac-escort-detail')!;
    this.commands = new TacticsCommands(this.root.querySelector('.tactics-bottom-dock')!, cb);
    this.bannerEl = this.root.querySelector('.tactics-phase-banner')!;
    this.overheadLayer = this.root.querySelector('.tactics-overhead-layer')!;

    const menu = this.root.querySelector<HTMLElement>('.tactics-top-right')!;
    this.menuToggle = menu.querySelector('.tac-menu-toggle')!;
    this.menuToggle.addEventListener('click', () => {
      const open = this.menuToggle.getAttribute('aria-expanded') === 'true';
      this.menuToggle.setAttribute('aria-expanded', String(!open));
    });
    menu.querySelector('.tac-menu-backdrop')!.addEventListener('click', this.closeMenu);
    menu.addEventListener('keydown', (event) => {
      if (event.key !== 'Escape' || this.menuToggle.getAttribute('aria-expanded') !== 'true') return;
      event.preventDefault();
      event.stopPropagation();
      this.closeMenu();
      this.menuToggle.focus();
    });
    menu.addEventListener('focusout', (event) => {
      if (event.relatedTarget instanceof Node && !menu.contains(event.relatedTarget)) this.closeMenu();
    });
    window.addEventListener('resize', this.closeMenu);
    menu.querySelector('.tac-utility-actions')!.addEventListener('click', this.closeMenu, true);
    menu.querySelector('.tac-map-btn')!.addEventListener('click', () => this.cb.onToggleMap());
    menu.querySelector('.tac-equip-btn')!.addEventListener('click', () => this.cb.onToggleEquip());
    menu.querySelector('.tac-mute-btn')!.addEventListener('click', () => this.cb.onToggleMute());

    document.body.appendChild(this.root);
  }

  private readonly closeMenu = (): void => {
    if (this.menuToggle.getAttribute('aria-expanded') === 'true') this.menuToggle.setAttribute('aria-expanded', 'false');
  };

  setVisible(on: boolean): void {
    this.root.classList.toggle('hidden', !on);
    if (!on) {
      this.closeMenu();
      this.clearOverhead();
      this.commands.reset();
    }
  }

  setRain(on: boolean): void {
    this.weatherLabel.classList.toggle('hidden', !on);
  }

  renderState(s: TacticsHudState): void {
    this.root.classList.toggle('hidden', !s.active);
    if (!s.active) {
      this.closeMenu();
      this.commands.reset();
      return;
    }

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

    this.turnOrder.render(s.turnQueue, s.units, s.chargingWardenUid, s.releasingWarden);

    // Banner
    if (s.bannerText) {
      this.bannerEl.textContent = s.bannerText;
      this.bannerEl.classList.remove('hidden');
    } else {
      this.bannerEl.classList.add('hidden');
    }

    this.commands.render(s);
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
    window.removeEventListener('resize', this.closeMenu);
    this.clearOverhead();
    this.root.remove();
  }
}
