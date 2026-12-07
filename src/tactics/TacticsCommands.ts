import { battlePortrait } from './TurnOrder';
import type { TacticsHudCallbacks, TacticsHudState } from './TacticsHud';
import type { TacticsSkillDef } from './TacticsTypes';
import './tactics-commands.css';

// Each row of the pixel atlas belongs to one party member.
const iconOrder = [
  'ash_slash', 'ash_thunder', 'ash_tornado', 'ash_meteor',
  'lyra_bolt', 'lyra_chain', 'lyra_heal', 'lyra_nova',
  'bram_cleave', 'bram_knock', 'bram_shield', 'bram_quake',
  'silas_cut', 'silas_step', 'silas_chill', 'silas_exec',
  'kael_shot', 'kael_pierce', 'kael_gale', 'kael_rain',
  'sera_smite', 'sera_aegis', 'sera_judgement', 'sera_sanctuary',
];

const equipmentIcons: Readonly<Record<string, string>> = {
  ash_chain_lightning: 'lyra_chain',
  ash_flame_pillar: 'bram_quake',
};

/** Dedicated 64x64 HD-2D pixel skill icons under /art/icons/skill_<id>.webp. */
const PIXEL_SKILL_ICONS = new Set([
  'ash_slash', 'ash_thunder', 'ash_tornado', 'ash_meteor',
  'lyra_bolt', 'lyra_heal',
  'bram_knock', 'bram_shield', 'bram_quake',
  'silas_step', 'silas_chill', 'silas_exec',
  'kael_shot', 'kael_rain',
  'sera_aegis', 'sera_sanctuary',
]);

function escapeHtml(text: string): string {
  return text.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');
}

function rangeName(skill: TacticsSkillDef): string {
  if (skill.targetType === 'self') return '以自身为中心';
  const range = skill.minRange === skill.maxRange ? skill.maxRange : `${skill.minRange}–${skill.maxRange}`;
  return `射程 ${range} 格`;
}

function skillShape(skill: TacticsSkillDef): string {
  // Diagram represents the footprint on clear ground; the board handles actual obstacles.
  const extent = skill.aoeSize;
  const columns = skill.shape === 'line' ? extent + 1 : 2 * extent + 1;
  const rows = skill.shape === 'line' ? 1 : columns;
  const cells: string[] = [];
  for (let z = 0; z < rows; z++) {
    for (let x = 0; x < columns; x++) {
      const center = x === extent && z === extent;
      const lit = skill.shape === 'line' || (skill.shape === 'cross'
        ? x === extent || z === extent : Math.abs(x - extent) + Math.abs(z - extent) <= extent);
      const origin = skill.shape === 'line' ? x === 0 : center;
      cells.push(`<i class="${origin ? 'origin' : lit ? 'lit' : ''}"></i>`);
    }
  }
  return `<span aria-hidden="true" class="order-footprint" style="--cols:${columns}">${cells.join('')}</span>`;
}

function skillButton(sk: TacticsSkillDef, idx: number): string {
  const resolvedId = equipmentIcons[sk.id] ?? sk.id;
  const atlasIdx = iconOrder.indexOf(resolvedId);
  const icon = PIXEL_SKILL_ICONS.has(resolvedId)
    ? `<img class="order-pixel-icon" src="/art/icons/skill_${resolvedId}.webp" alt="" style="width:36px;height:36px;image-rendering:pixelated;object-fit:contain;" />`
    : atlasIdx < 0
      ? `<span class="order-icon-fallback">${escapeHtml(sk.icon)}</span>`
      : `<span class="order-icon" style="background-position:${(atlasIdx % 4) * 100 / 3}% ${Math.floor(atlasIdx / 4) * 20}%"></span>`;
  return `<button type="button" class="order-skill" data-skill="${idx}" style="--art:${sk.accentColor ?? '#d4c4a2'}" aria-describedby="order-detail">
    <span class="order-skill-top" aria-hidden="true"><kbd>${idx + 1}</kbd><span class="order-cost ${sk.spCost ? '' : 'gain'}">${sk.spCost ? sk.spCost : '+1'} SP</span></span>
    <span class="order-illustration" aria-hidden="true">${icon}</span><span class="order-skill-name">${escapeHtml(sk.name)}</span>
  </button>`;
}

export class TacticsCommands {
  private state: TacticsHudState | null = null;
  private inspecting: number | null = null;
  private controlsKey = '';
  private detailsHtml = '';
  private actorHtml = '';
  private resourcesHtml = '';
  private readonly cards: HTMLDivElement;
  private readonly detail: HTMLDivElement;
  private readonly confirmTouch: HTMLButtonElement;
  private readonly actor: HTMLDivElement;
  private readonly resources: HTMLDivElement;
  private readonly move: HTMLButtonElement;
  private readonly wait: HTMLButtonElement;
  private readonly link: HTMLButtonElement;
  private readonly phase: HTMLDivElement;

  constructor(private readonly dock: HTMLDivElement, private readonly cb: TacticsHudCallbacks) {
    dock.classList.add('orders-dock');
    dock.innerHTML = `
      <div class="order-preview">
        <div class="order-details" id="order-detail" aria-live="polite" aria-atomic="true"></div>
        <button type="button" class="touch-confirm" hidden></button>
      </div>
      <div class="order-panel">
        <div class="order-actor"></div>
        <div class="order-resources"></div>
        <button type="button" class="order-tool order-move" data-act="move"><kbd>M</kbd><span class="order-tool-symbol" aria-hidden="true">↗</span><b>移动</b></button>
        <div class="order-skills" role="group" aria-label="角色战技"></div>
        <button type="button" class="order-tool order-wait" data-act="wait" aria-label="待机，结束当前角色回合"><kbd>SPC</kbd><span class="order-tool-symbol" aria-hidden="true">⌛︎</span><b>待机</b></button>
        <button type="button" class="order-link" data-act="link"><kbd>V</kbd><span class="order-link-star" aria-hidden="true">✦</span><b>星陨连携</b><span class="order-link-level"></span><span class="order-link-track"></span></button>
        <div class="order-phase" role="status"></div>
      </div>`;
    this.cards = dock.querySelector('.order-skills')!;
    this.detail = dock.querySelector('.order-details')!;
    this.confirmTouch = dock.querySelector('.touch-confirm')!;
    this.confirmTouch.onclick = cb.onConfirmTouch;
    this.actor = dock.querySelector('.order-actor')!;
    this.resources = dock.querySelector('.order-resources')!;
    this.move = dock.querySelector('.order-move')!;
    this.wait = dock.querySelector('.order-wait')!;
    this.link = dock.querySelector('.order-link')!;
    this.phase = dock.querySelector('.order-phase')!;
    this.move.onclick = () => this.state?.canUndoMove ? cb.onUndoMove() : cb.onSelectMove();
    this.wait.onclick = cb.onWait;
    this.link.onclick = () => { if (this.state && this.state.linkGauge >= 100) cb.onSelectLinkBurst(); };
    // Space activates the focused HUD control. Keep the board's Space-to-wait shortcut for board input.
    dock.addEventListener('keydown', e => {
      if (e.code === 'Space' && e.target instanceof HTMLButtonElement) e.stopPropagation();
    });
  }

  reset(): void {
    this.state = null;
    this.inspecting = null;
    this.controlsKey = '';
    this.detailsHtml = '';
    this.detail.replaceChildren();
    this.dock.hidden = true;
  }

  render(s: TacticsHudState): void {
    if (!s.active) { this.reset(); return; }
    if (!this.state || this.state.currentUnit?.uid !== s.currentUnit?.uid ||
        this.state.selectedSkillIdx !== s.selectedSkillIdx || this.state.linkBurstMode !== s.linkBurstMode) {
      this.inspecting = null;
    }
    this.state = s;
    this.confirmTouch.hidden = !s.touchAction;
    if (s.touchAction) this.confirmTouch.textContent = s.touchAction;
    this.dock.hidden = false;
    const u = s.currentUnit;
    const live = !!u && s.isPlayerTurn;
    this.dock.classList.toggle('orders-acting', !live);
    const portrait = u && battlePortrait(u);
    const actor = u ? `
      <span class="order-actor-portrait">${portrait ? `<img alt="" src="${escapeHtml(portrait)}">` : escapeHtml(u.name.slice(0, 1))}</span>
      <span class="order-actor-data"><span class="order-actor-title">${escapeHtml(u.title)}</span><strong>${escapeHtml(u.name)}</strong>
        <span class="order-hp-line"><span style="width:${Math.max(0, Math.min(100, u.hp / Math.max(1, u.maxHp) * 100))}%"></span></span>
        <span class="order-hp-count">HP <b>${Math.ceil(u.hp)}</b> / ${u.maxHp}${u.shield > 0 ? ` <em>+${Math.ceil(u.shield)}盾</em>` : ''}</span>
        <span class="order-actor-stats">攻击 ${Math.round(u.atk)} · 移动 ${u.move}</span>
      </span>` : '';
    if (actor !== this.actorHtml) { this.actor.innerHTML = actor; this.actorHtml = actor; }

    const gems = Array.from({ length: s.maxSp }, (_, i) => `<i class="${i < s.sp ? 'filled' : ''}"></i>`).join('');
    const resources = `<span>团队 SP</span><span class="order-gems" aria-hidden="true">${gems}</span><b>${s.sp}<small>/${s.maxSp}</small></b>`;
    if (resources !== this.resourcesHtml) { this.resources.innerHTML = resources; this.resourcesHtml = resources; }

    const percentage = Math.min(100, Math.max(0, Math.floor(s.linkGauge)));
    const ready = s.linkGauge >= 100;
    this.link.style.setProperty('--charge', percentage + '%');
    this.link.querySelector('.order-link-level')!.textContent = ready ? '就绪' : percentage + '%';
    this.link.disabled = !live || !ready;
    this.link.classList.toggle('ready', ready);
    this.link.setAttribute('aria-pressed', String(s.linkBurstMode));
    this.link.title = ready ? '释放星陨连携，保留本回合行动' : `连携 ${percentage}% · 夹击、地形机关和破防可充能`;
    this.phase.textContent = live ? '' : u ? `${u.name}行动中…` : '等待下一位行动…';

    const roster = live ? u.skills : [];
    const key = (u?.uid ?? '') + ':' + roster.map(k => k.id).join(',');
    if (key !== this.controlsKey) {
      this.controlsKey = key;
      this.inspecting = null;
      this.cards.innerHTML = roster.map(skillButton).join('');
      for (const [idx, button] of Array.from(this.cards.querySelectorAll('button')).entries()) {
        button.onclick = () => {
          this.inspecting = null;
          this.cb.onSelectSkill(idx);
        };
        button.onpointerenter = e => { if (e.pointerType === 'mouse' || e.pointerType === 'pen') this.inspect(idx); };
        button.onpointerleave = () => this.inspect(null);
        button.onfocus = () => this.inspect(idx);
        button.onblur = () => this.inspect(null);
      }
    }
    for (const [idx, sk] of roster.entries()) {
      const button = this.cards.children[idx] as HTMLButtonElement;
      const missing = sk.spCost - s.sp;
      button.setAttribute('aria-pressed', String(!s.linkBurstMode && s.selectedSkillIdx === idx));
      button.classList.toggle('unavailable', missing > 0);
      button.setAttribute('aria-label', `${sk.name}，${sk.spCost ? '消耗 ' + sk.spCost : '回复 1'} 团队 SP${missing > 0 ? '，还差 ' + missing + ' SP，仅可查看' : ''}`);
    }
    this.move.dataset.act = s.canUndoMove ? 'undo' : 'move';
    this.move.querySelector('kbd')!.textContent = s.canUndoMove ? 'Z' : 'M';
    this.move.querySelector('b')!.textContent = s.canUndoMove ? '撤销' : s.hasMoved ? '已移动' : '移动';
    this.move.querySelector('.order-tool-symbol')!.textContent = s.canUndoMove ? '↶' : '↗';
    this.move.disabled = !live || (s.hasMoved && !s.canUndoMove);
    this.move.setAttribute('aria-pressed', String(live && !s.hasMoved && s.selectedSkillIdx < 0 && !s.linkBurstMode));
    this.wait.disabled = !live;
    this.renderDetail();
  }

  private inspect(idx: number | null): void {
    this.inspecting = idx;
    this.renderDetail();
  }

  private renderDetail(): void {
    const s = this.state;
    if (!s) return;
    const idx = this.inspecting ?? s.selectedSkillIdx;
    const skill = (!s.linkBurstMode || this.inspecting !== null) ? s.currentUnit?.skills[idx] : undefined;
    const forecast = this.inspecting === null ? s.forecast : null;
    let html = '';
    if (s.isPlayerTurn && s.currentUnit) {
      if (skill) {
        const shortfall = skill.spCost - s.sp;
        const params = [rangeName(skill), skill.spCost ? `消耗 ${skill.spCost} SP` : '回复 1 SP'];
        if (skill.knockback) params.push(`基础击退 ${skill.knockback} 格`);
        if (skill.staggerDmg > 0) params.push(`削韧 ${skill.staggerDmg}`);
        html = `${skillShape(skill)}<div class="order-rules"><div class="order-detail-head"><strong>${escapeHtml(skill.name)}</strong><span>${params.join(' · ')}</span></div>
          <p>${shortfall > 0 ? `<b class="order-shortfall">还差 ${shortfall} SP</b> ` : ''}${escapeHtml(skill.desc)}</p></div>`;
      } else if (s.linkBurstMode) {
        html = '<div class="order-rules"><div class="order-detail-head"><strong>星陨连携</strong><span>消耗 100% 连携</span></div><p>对目标格周围发动范围攻击，回复 1 团队 SP 并保留本回合行动。</p></div>';
      }
      if (forecast) {
        html += `<div class="order-outcome ${forecast.accent ?? ''}"><strong>${escapeHtml(forecast.title)}</strong>
          <p>${forecast.lines.map(escapeHtml).join('　')}</p></div>`;
      }
    }
    if (html !== this.detailsHtml) {
      this.detail.innerHTML = html;
      this.detailsHtml = html;
    }
    this.detail.hidden = !html;
  }
}
