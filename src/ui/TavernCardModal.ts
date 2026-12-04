// Dawnstar Tavern 3x3 Starlight Card Game (星辉酒馆棋):
// Triple-Triad inspired 1-minute tactical card game with 4 distinct NPC opponents (including a Night-Only Master).
// Place cards on a 3x3 board; any orthogonally adjacent rival card with a lower touching edge flips to your side!

import {
  TAVERN_CARDS,
  TAVERN_OPPONENTS,
  type TavernCardDef,
  type TavernOpponent,
} from '../story/AchievementData';
import type { GameProgress } from '../story/GameProgress';

interface BoardCell {
  card: TavernCardDef;
  owner: 'player' | 'ai';
}

const DIRS: Array<{ dr: number; dc: number; mySide: 0 | 1 | 2 | 3; oppSide: 0 | 1 | 2 | 3 }> = [
  { dr: -1, dc: 0, mySide: 0, oppSide: 2 }, // top
  { dr: 0, dc: 1, mySide: 1, oppSide: 3 },  // right
  { dr: 1, dc: 0, mySide: 2, oppSide: 0 },  // bottom
  { dr: 0, dc: -1, mySide: 3, oppSide: 1 }, // left
];

export class TavernCardModal {
  private readonly root: HTMLDivElement;
  private open = false;
  private stage: 'lobby' | 'playing' | 'ended' = 'lobby';
  private opponent: TavernOpponent = TAVERN_OPPONENTS[0];
  private board: (BoardCell | null)[] = Array(9).fill(null);
  private playerHand: TavernCardDef[] = [];
  private aiHand: TavernCardDef[] = [];
  private selectedHandIdx = 0;
  private turn: 'player' | 'ai' = 'player';
  private quip = '';
  private outcomeText = '';
  private aiTimer = 0;

  constructor(
    private readonly progress: GameProgress,
    private readonly onSound: (kind: 'place' | 'flip' | 'win' | 'lose') => void,
    private readonly onUpdated: () => void,
    private readonly onClose: () => void,
  ) {
    this.root = document.createElement('div');
    this.root.className = 'modal-overlay minigame-modal hidden';
    this.root.addEventListener('pointerdown', (e) => {
      if (e.target === this.root) this.close();
    });
    document.body.appendChild(this.root);
  }

  get isOpen(): boolean {
    return this.open;
  }

  show(): void {
    this.open = true;
    this.stage = 'lobby';
    this.root.classList.remove('hidden');
    this.render();
  }

  close(): void {
    if (this.aiTimer) {
      window.clearTimeout(this.aiTimer);
      this.aiTimer = 0;
    }
    this.open = false;
    this.root.classList.add('hidden');
    this.onClose();
  }

  private startMatch(opp: TavernOpponent): void {
    this.opponent = opp;
    this.board = Array(9).fill(null);
    // Pick top 5 strongest owned cards automatically for snappy 1-click fun
    const owned = this.progress.data.ownedCards
      .map((id) => TAVERN_CARDS[id])
      .filter((c): c is TavernCardDef => !!c)
      .sort((a, b) => (b.sides[0] + b.sides[1] + b.sides[2] + b.sides[3]) - (a.sides[0] + a.sides[1] + a.sides[2] + a.sides[3]));
    this.playerHand = owned.slice(0, 5);
    this.aiHand = opp.deck.map((id) => TAVERN_CARDS[id]).filter((c): c is TavernCardDef => !!c).slice(0, 5);
    this.selectedHandIdx = 0;
    this.turn = 'player';
    this.quip = opp.quips.start;
    this.stage = 'playing';
    this.render();
  }

  private countFlips(idx: number, card: TavernCardDef, owner: 'player' | 'ai'): number[] {
    const r = Math.floor(idx / 3);
    const c = idx % 3;
    const flipped: number[] = [];
    for (const d of DIRS) {
      const nr = r + d.dr;
      const nc = c + d.dc;
      if (nr < 0 || nr > 2 || nc < 0 || nc > 2) continue;
      const nIdx = nr * 3 + nc;
      const neighbor = this.board[nIdx];
      if (neighbor && neighbor.owner !== owner && card.sides[d.mySide] > neighbor.card.sides[d.oppSide]) {
        flipped.push(nIdx);
      }
    }
    return flipped;
  }

  private placeCard(cellIdx: number, handIdx: number, owner: 'player' | 'ai'): void {
    if (this.board[cellIdx] !== null) return;
    const hand = owner === 'player' ? this.playerHand : this.aiHand;
    const card = hand.splice(handIdx, 1)[0];
    if (!card) return;

    this.board[cellIdx] = { card, owner };
    const flips = this.countFlips(cellIdx, card, owner);
    for (const fi of flips) {
      if (this.board[fi]) this.board[fi]!.owner = owner;
    }

    if (flips.length > 0) {
      this.onSound('flip');
      if (owner === 'ai') this.quip = this.opponent.quips.flip;
    } else {
      this.onSound('place');
    }

    if (this.board.every((c) => c !== null)) {
      this.finishMatch();
      return;
    }

    if (owner === 'player') {
      this.selectedHandIdx = Math.min(this.selectedHandIdx, Math.max(0, this.playerHand.length - 1));
      this.turn = 'ai';
      this.render();
      this.aiTimer = window.setTimeout(() => this.runAiMove(), 520);
    } else {
      this.turn = 'player';
      this.render();
    }
  }

  private runAiMove(): void {
    if (!this.open || this.stage !== 'playing' || this.turn !== 'ai') return;
    let bestCell = -1;
    let bestHand = 0;
    let bestScore = -1;

    for (let ci = 0; ci < 9; ci++) {
      if (this.board[ci] !== null) continue;
      for (let hi = 0; hi < this.aiHand.length; hi++) {
        const card = this.aiHand[hi];
        const flips = this.countFlips(ci, card, 'ai').length;
        const centerBonus = ci === 4 ? 0.6 : 0;
        const edgeSum = (card.sides[0] + card.sides[1] + card.sides[2] + card.sides[3]) * 0.04;
        const score = flips * 3 + centerBonus + edgeSum + Math.random() * 0.25;
        if (score > bestScore) {
          bestScore = score;
          bestCell = ci;
          bestHand = hi;
        }
      }
    }

    if (bestCell >= 0) {
      this.placeCard(bestCell, bestHand, 'ai');
    }
  }

  private finishMatch(): void {
    this.stage = 'ended';
    const pCount = this.board.filter((c) => c?.owner === 'player').length;
    const aCount = 9 - pCount;

    if (pCount > aCount) {
      this.progress.data.tavernWins++;
      this.progress.addStardust(this.opponent.winRewardStardust);
      const gotNewCard = this.progress.unlockCard(this.opponent.winCardId);
      const cardName = TAVERN_CARDS[this.opponent.winCardId]?.name ?? '';
      this.onSound('win');
      this.quip = this.opponent.quips.lose;
      this.outcomeText = `🏆 胜出 (${pCount}:${aCount})！获赠 +${this.opponent.winRewardStardust} 星尘${gotNewCard ? ` & 新卡牌「${cardName}」` : ''}`;
    } else if (pCount === aCount) {
      this.progress.addStardust(15);
      this.onSound('place');
      this.outcomeText = `🤝 平局 (${pCount}:${aCount})！安慰奖励 +15 星尘`;
    } else {
      this.progress.addStardust(10);
      this.onSound('lose');
      this.quip = this.opponent.quips.win;
      this.outcomeText = `惜败 (${pCount}:${aCount})！酒馆切磋奖励 +10 星尘`;
    }
    this.onUpdated();
    this.render();
  }

  private renderCard(card: TavernCardDef, owner?: 'player' | 'ai'): string {
    const cls = owner ? `tc-card ${owner}` : 'tc-card';
    return `
      <div class="${cls}" style="--tc-accent:${card.accent}">
        <span class="tc-n">${card.sides[0]}</span>
        <span class="tc-w">${card.sides[3]}</span>
        <span class="tc-mid">${card.icon}</span>
        <span class="tc-e">${card.sides[1]}</span>
        <span class="tc-s">${card.sides[2]}</span>
        <span class="tc-label">${card.name}</span>
      </div>
    `;
  }

  private render(): void {
    const isNight = this.progress.data.timeOfDay === 'night';
    let bodyHtml = '';

    if (this.stage === 'lobby') {
      const opps = TAVERN_OPPONENTS.map((opp) => {
        const locked = !!opp.nightOnly && !isNight;
        return `
          <button type="button" class="map-node ${locked ? 'locked' : ''}" data-opp="${opp.id}" ${locked ? 'disabled' : ''}>
            <div class="mn-code">${opp.nightOnly ? '🌙 深夜限定' : '🍺 酒馆常客'} · 胜奖 ✦${opp.winRewardStardust}</div>
            <div class="mn-name">${opp.name}</div>
            <div class="mn-sub">${opp.title}</div>
            <div class="mn-desc">${locked ? '仅在「深夜」时段现身晨星酒馆暗桌。' : `获胜可解锁稀有卡牌「${TAVERN_CARDS[opp.winCardId]?.name ?? ''}」`}</div>
          </button>
        `;
      }).join('');

      bodyHtml = `
        <div class="mg-buff-pill">已收集卡牌：${this.progress.data.ownedCards.length} / ${Object.keys(TAVERN_CARDS).length} · 酒馆胜场：${this.progress.data.tavernWins} · 星尘 ✦${this.progress.data.stardust}</div>
        <div class="mg-hint">规则：在 3×3 棋盘轮流落子，若己方卡牌某一边点数大于相邻敌卡对应边，即可将其翻面归己！</div>
        <div class="tavern-opp-grid">${opps}</div>
      `;
    } else {
      const pScore = this.board.filter((c) => c?.owner === 'player').length;
      const aScore = this.board.filter((c) => c?.owner === 'ai').length;
      const cellsHtml = this.board
        .map((cell, idx) =>
          cell
            ? `<div class="tc-cell filled">${this.renderCard(cell.card, cell.owner)}</div>`
            : `<button type="button" class="tc-cell empty" data-cell="${idx}" ${this.turn !== 'player' || this.stage !== 'playing' ? 'disabled' : ''}>+</button>`,
        )
        .join('');

      const handHtml = this.playerHand
        .map(
          (c, i) => `
          <button type="button" class="tc-hand-btn ${i === this.selectedHandIdx ? 'selected' : ''}" data-hand="${i}" ${this.turn !== 'player' || this.stage !== 'playing' ? 'disabled' : ''}>
            ${this.renderCard(c, 'player')}
          </button>
        `,
        )
        .join('');

      bodyHtml = `
        <div class="tc-scorebar">
          <span class="tc-sc player">我方 ${pScore}</span>
          <span class="tc-turn">${this.stage === 'ended' ? '对局结束' : this.turn === 'player' ? '你的回合：选卡并点空位' : `${this.opponent.name} 思考中…`}</span>
          <span class="tc-sc ai">${this.opponent.name} ${aScore}</span>
        </div>
        <div class="tc-quip">「${this.opponent.name}」：${this.quip}</div>
        <div class="tc-board">${cellsHtml}</div>
        ${
          this.stage === 'ended'
            ? `<div class="mg-result good">
                 <div class="mg-res-title">${this.outcomeText}</div>
                 <div class="mg-actions">
                   <button type="button" class="end-btn" data-act="rematch">再来一局</button>
                   <button type="button" class="end-btn secondary" data-act="lobby">更换对手</button>
                 </div>
               </div>`
            : `<div class="tc-hand">${handHtml}</div>`
        }
      `;
    }

    this.root.innerHTML = `
      <div class="equip-shell minigame-shell tavern-shell">
        <div class="equip-header">
          <div class="equip-title">🃏 晨星酒馆 · 3×3 星辉酒馆棋</div>
          <button type="button" class="equip-close">关闭 [ESC]</button>
        </div>
        <div class="mg-body">${bodyHtml}</div>
      </div>
    `;

    this.root.querySelector('.equip-close')?.addEventListener('click', () => this.close());
    this.root.querySelectorAll<HTMLButtonElement>('[data-opp]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const opp = TAVERN_OPPONENTS.find((o) => o.id === btn.dataset.opp);
        if (opp) this.startMatch(opp);
      });
    });
    this.root.querySelectorAll<HTMLButtonElement>('[data-hand]').forEach((btn) => {
      btn.addEventListener('click', () => {
        this.selectedHandIdx = Number(btn.dataset.hand);
        this.render();
      });
    });
    this.root.querySelectorAll<HTMLButtonElement>('[data-cell]').forEach((btn) => {
      btn.addEventListener('click', () => {
        if (this.turn !== 'player' || this.stage !== 'playing') return;
        this.placeCard(Number(btn.dataset.cell), this.selectedHandIdx, 'player');
      });
    });
    this.root.querySelector('[data-act="rematch"]')?.addEventListener('click', () => this.startMatch(this.opponent));
    this.root.querySelector('[data-act="lobby"]')?.addEventListener('click', () => {
      this.stage = 'lobby';
      this.render();
    });
  }

  dispose(): void {
    if (this.aiTimer) window.clearTimeout(this.aiTimer);
    this.root.remove();
  }
}
