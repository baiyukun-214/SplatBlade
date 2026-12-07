import type { TacticsUnit } from './TacticsTypes';
import './turn-order.css';

const illustratedHeroes = new Set(['ash', 'lyra', 'bram', 'silas']);
const illustratedEnemies = new Set(['brute', 'caster', 'grunt']);

export function battlePortrait(unit: TacticsUnit): string | undefined {
  if (illustratedHeroes.has(unit.blueprintId)) return '/art/speakers/' + unit.blueprintId + '.webp';
  if (unit.blueprintId === 'boss_silas') return '/art/speakers/silas.webp';
  if (illustratedEnemies.has(unit.blueprintId)) return '/art/cast/' + unit.blueprintId + '.webp';
  return unit.portrait;
}

/** A slot represents an action. A unit may occupy several slots in the same forecast. */
export class TurnOrder {
  private roster: readonly TacticsUnit[] | null = null;
  private readonly suffixes = new Map<string, string>();
  private order: string[] = [];
  private pointerUid: string | null = null;
  private focusUid: string | null = null;

  constructor(private readonly strip: HTMLElement) {
    strip.addEventListener('pointerover', (event) => {
      if (event.pointerType !== 'touch') this.pointerUid = this.card(event.target)?.dataset.uid ?? null;
    });
    strip.addEventListener('pointerleave', () => { this.pointerUid = null; });
    strip.addEventListener('focusin', (event) => {
      this.focusUid = this.card(event.target)?.dataset.uid ?? null;
    });
    strip.addEventListener('focusout', () => { this.focusUid = null; });
    strip.addEventListener('click', (event) => this.card(event.target)?.focus({ preventScroll: true }));
    strip.addEventListener('keydown', (event) => {
      const card = this.card(event.target);
      if (!card) return;
      if (['Tab', 'Enter', ' '].includes(event.key)) event.stopPropagation();
      if (event.key !== 'ArrowLeft' && event.key !== 'ArrowRight') return;
      event.preventDefault();
      event.stopPropagation();
      const next = event.key === 'ArrowLeft' ? card.previousElementSibling : card.nextElementSibling;
      if (next instanceof HTMLButtonElement) next.focus();
    });
  }

  private card(target: EventTarget | null): HTMLButtonElement | null {
    return target instanceof Element ? target.closest('.turn-order-card') : null;
  }

  get inspectedUid(): string | null { return this.pointerUid ?? this.focusUid; }

  suffix(uid: string): string { return this.suffixes.get(uid) ?? ''; }

  render(queue: readonly TacticsUnit[], units: readonly TacticsUnit[], chargingUid: string | null, releasing: boolean): void {
    // Use spawn order, including fallen units, so the surviving twin keeps its letter.
    if (units !== this.roster) {
      this.roster = units;
      this.suffixes.clear();
      const groups = new Map<string, TacticsUnit[]>();
      for (const unit of units) {
        if (unit.team !== 'enemy') continue;
        const group = groups.get(unit.name) ?? [];
        group.push(unit);
        groups.set(unit.name, group);
      }
      for (const group of groups.values()) {
        if (group.length > 1) group.forEach((unit, index) => this.suffixes.set(unit.uid, String.fromCharCode(65 + index)));
      }
    }

    const nextOrder = queue.map(unit => unit.uid);
    const changed = nextOrder.length !== this.order.length || nextOrder.some((uid, i) => this.order[i] !== uid);
    const focused = this.card(document.activeElement);
    const focusedUid = focused?.dataset.uid;
    const animate = changed && this.order.length && !window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    const previousLeft = animate
      ? Array.from(this.strip.children, el => el.getBoundingClientRect().left)
      : [];
    const wardenIndex = queue.findIndex((unit, index) =>
      unit.uid === chargingUid && (index > 0 || releasing));
    while (this.strip.children.length > queue.length) this.strip.lastElementChild!.remove();

    queue.forEach((unit, index) => {
      let card = this.strip.children[index] as HTMLButtonElement | undefined;
      if (!card) {
        card = document.createElement('button');
        card.type = 'button';
        card.className = 'turn-order-card';
        card.innerHTML = '<span class="order-portrait"></span><span class="order-identity"><small>当前行动</small><strong></strong></span><span class="order-twin"></span><span class="order-charge">重击</span>';
        this.strip.appendChild(card);
      }
      const now = index === 0;
      const charge = index === wardenIndex;
      const suffix = this.suffix(unit.uid);
      const portrait = battlePortrait(unit);
      const hp = Math.ceil(unit.hp);
      const stateKey = [unit.uid, unit.name, unit.team, portrait, now, charge, suffix, unit.broken, hp, unit.maxHp].join('|');
      if (card.dataset.state === stateKey) return;
      card.dataset.state = stateKey;
      if (card.dataset.uid !== unit.uid || card.dataset.portrait !== (portrait ?? '')) {
        const frame = card.querySelector<HTMLElement>('.order-portrait')!;
        frame.textContent = unit.name.slice(0, 1);
        if (portrait) {
          const img = new Image();
          img.alt = '';
          img.src = portrait;
          img.addEventListener('error', () => img.remove(), { once: true });
          frame.appendChild(img);
        }
        card.dataset.uid = unit.uid;
        card.dataset.portrait = portrait ?? '';
      }
      card.dataset.actor = unit.blueprintId;
      card.dataset.team = unit.team;
      card.classList.toggle('is-current', now);
      card.classList.toggle('is-broken', unit.broken);
      if (now) card.setAttribute('aria-current', 'step');
      else card.removeAttribute('aria-current');
      card.querySelector('strong')!.textContent = unit.name;
      card.querySelector<HTMLElement>('.order-twin')!.textContent = suffix;
      card.querySelector<HTMLElement>('.order-charge')!.hidden = !charge;
      const label = [now ? '当前行动' : '第 ' + (index + 1) + ' 次行动', unit.team === 'enemy' ? '敌方' : '我方',
        unit.name + suffix, charge ? '重击' : '', unit.broken ? '已破防' : '', 'HP ' + hp + '/' + unit.maxHp].filter(Boolean).join(' · ');
      card.setAttribute('aria-label', label);
      card.title = label;

      // Move the next actor into the lead from its former position on the rail.
      if (now && previousLeft.length) {
        const from = this.order.indexOf(unit.uid);
        if (from > 0) card.animate([
          { transform: 'translateX(' + (previousLeft[from] - previousLeft[0]) + 'px)', opacity: 0.55 },
          { transform: 'translateX(0)', opacity: 1 },
        ], { duration: 220, easing: 'ease-out' });
      }
    });
    if (changed) {
      this.pointerUid = null;
      if (focusedUid && focused?.dataset.uid !== focusedUid) {
        const buttons = Array.from(this.strip.querySelectorAll<HTMLButtonElement>('button'));
        const target = buttons.find(button => button.dataset.uid === focusedUid) ?? buttons[0];
        target?.focus({ preventScroll: true });
        this.focusUid = target?.dataset.uid ?? null;
      }
    }
    this.order = nextOrder;
  }

  clear(): void {
    this.roster = null;
    this.order = [];
    this.pointerUid = null;
    this.focusUid = null;
    this.suffixes.clear();
    this.strip.replaceChildren();
  }
}
