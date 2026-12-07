import { registerTicketMatch, TICKET_STUBS, type TicketStub } from '../story/BridgeDistrictQuests';
import type { GameProgress } from '../story/GameProgress';
import './ticket-match.css';

function ticketArt(id: TicketStub, side: 'left' | 'right'): string {
  return import.meta.env.BASE_URL + 'art/bridge-tickets/' + id + '-' + side + '.png';
}

export class TicketMatchDialog {
  private readonly dialog = document.createElement('dialog');
  private readonly progress: GameProgress;
  private selected: TicketStub | null = null;
  private matched = false;
  private readonly board: HTMLElement;
  private readonly left: HTMLImageElement;
  private readonly right: HTMLImageElement;
  private readonly status: HTMLElement;
  private readonly confirm: HTMLButtonElement;
  private readonly buttons: HTMLButtonElement[] = [];

  constructor(progress: GameProgress, private readonly onClose: () => void) {
    this.progress = progress;
    const d = this.dialog;
    d.className = 'ticket-match';
    d.setAttribute('aria-labelledby', 'ticket-match-title');
    d.innerHTML = `
      <header><div><small>市集北埠 · 卸货处</small><h2 id="ticket-match-title">船票的另一半</h2></div>
        <button type="button" class="tm-close" aria-label="离开票夹">×</button></header>
      <div class="tm-board" role="img">
        <div class="tm-sheet"><span class="tm-empty">放入存根</span><img class="tm-left" alt=""><img class="tm-right" alt="" hidden></div>
      </div>
      <div class="tm-tray" role="group" aria-label="票夹中的三张存根"></div>
      <footer><p role="status" aria-live="polite"></p><button type="button" class="tm-confirm">核对船票</button></footer>`;
    document.body.appendChild(d);
    this.board = d.querySelector('.tm-board')!;
    this.left = d.querySelector('.tm-left')!;
    this.right = d.querySelector('.tm-right')!;
    this.status = d.querySelector('[role="status"]')!;
    this.confirm = d.querySelector('.tm-confirm')!;
    const tray = d.querySelector('.tm-tray')!;
    for (const stub of TICKET_STUBS) {
      const button = document.createElement('button');
      button.type = 'button';
      button.className = 'tm-stub';
      button.dataset.stub = stub.id;
      button.innerHTML = `<img alt="" draggable="false" src="${ticketArt(stub.id, 'right')}"><span>${stub.name}</span><small>${stub.clue}</small>`;
      tray.appendChild(button);
      this.buttons.push(button);
      this.bindStub(button, stub.id);
    }
    d.querySelector('.tm-close')!.addEventListener('click', () => this.close());
    this.confirm.addEventListener('click', () => this.check());
    d.addEventListener('cancel', event => { event.preventDefault(); this.close(); });
    d.addEventListener('keydown', event => {
      event.stopPropagation();
      if (event.key === 'Escape') { event.preventDefault(); this.close(); }
    });
    d.addEventListener('pointerdown', event => event.stopPropagation());
  }

  get isOpen(): boolean { return this.dialog.open; }

  show(): void {
    const boat = this.progress.data.bridgeQuests.lamps === 'ferry';
    this.selected = null;
    this.matched = false;
    this.dialog.dataset.result = '';
    this.left.src = ticketArt(boat ? 'boat' : 'gate', 'left');
    this.left.alt = boat ? '两个缺口、半枚蓝燕印的左半票' : '两个缺口、半枚朱红门环印的左半票';
    this.right.hidden = true;
    this.board.setAttribute('aria-label', '砚秋给的半票。' + this.left.alt + '，右侧留空。');
    this.confirm.disabled = true;
    this.confirm.textContent = '核对船票';
    this.status.textContent = '点选存根，或拖到半票旁。看撕口和印章能否接上。';
    for (const button of this.buttons) {
      button.disabled = false;
      button.setAttribute('aria-pressed', 'false');
    }
    this.dialog.showModal();
    this.buttons[0].focus({ preventScroll: true });
  }

  private bindStub(button: HTMLButtonElement, id: TicketStub): void {
    let pointer: { id: number; x: number; y: number } | null = null;
    let dragged = false;
    let ghost: HTMLImageElement | null = null;
    const clear = () => { pointer = null; ghost?.remove(); ghost = null; };
    button.addEventListener('pointerdown', event => {
      if (!event.isPrimary || event.button !== 0) return;
      pointer = { id: event.pointerId, x: event.clientX, y: event.clientY };
      dragged = false;
      button.setPointerCapture(event.pointerId);
    });
    button.addEventListener('pointermove', event => {
      if (pointer?.id !== event.pointerId) return;
      if (!dragged && Math.hypot(event.clientX - pointer.x, event.clientY - pointer.y) < 8) return;
      dragged = true;
      if (!ghost) {
        ghost = new Image();
        ghost.src = ticketArt(id, 'right');
        ghost.alt = '';
        ghost.className = 'tm-ghost';
        this.dialog.appendChild(ghost);
      }
      ghost.style.left = event.clientX + 'px';
      ghost.style.top = event.clientY + 'px';
    });
    button.addEventListener('pointerup', event => {
      if (pointer?.id !== event.pointerId) return;
      if (dragged) {
        const target = this.board.getBoundingClientRect();
        if (event.clientX >= target.left && event.clientX <= target.right
          && event.clientY >= target.top && event.clientY <= target.bottom) this.select(id);
      }
      clear();
    });
    button.addEventListener('lostpointercapture', clear);
    this.dialog.addEventListener('close', clear);
    button.addEventListener('click', event => {
      if (!dragged || event.detail === 0) this.select(id);
      dragged = false;
    });
  }

  private select(id: TicketStub): void {
    if (this.matched) return;
    this.selected = id;
    this.dialog.dataset.result = '';
    this.right.src = ticketArt(id, 'right');
    this.right.hidden = false;
    this.confirm.disabled = false;
    const stub = TICKET_STUBS.find(stub => stub.id === id)!;
    const description = this.left.alt + '，旁边放着' + stub.name + '（' + stub.clue + '）。';
    this.board.setAttribute('aria-label', description);
    this.status.textContent = '已放入' + stub.name + '。可以换一张，也可以核对船票。';
    for (const button of this.buttons) button.setAttribute('aria-pressed', String(button.dataset.stub === id));
  }

  private check(): void {
    if (this.matched) { this.close(); return; }
    if (!this.selected) return;
    const result = registerTicketMatch(this.progress, this.selected);
    this.matched = result.matched;
    this.dialog.dataset.result = this.matched ? 'matched' : 'wrong';
    this.status.textContent = result.message;
    if (this.matched) {
      for (const button of this.buttons) button.disabled = true;
      this.confirm.textContent = '收好船票';
    }
  }

  close(): void {
    if (!this.isOpen) return;
    this.dialog.close();
    this.onClose();
  }
  dispose(): void { this.dialog.remove(); }
}
