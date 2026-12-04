// Collapsible pixel-art tuning panel (` or F1 to toggle).
// Lets you live-tweak pixel look, camera rig, island float, and movement feel
// without editing URL query params or reloading.

export interface DevPanelState {
  cssPixel: number;
  outline: boolean;
  quantise: boolean;
  crisp: boolean;
  shadow: boolean;
  sky: boolean;
  islandBob: number;
  cameraDistance: number;
  cameraPitch: number;
  moveSpeed: number;
  dashSpeed: number;
}

export interface DevPanelCallbacks {
  onChange: <K extends keyof DevPanelState>(key: K, value: DevPanelState[K]) => void;
  onResetCamera: () => void;
  onResetHero: () => void;
}

export class DevPanel {
  private readonly root: HTMLDivElement;
  private readonly body: HTMLDivElement;
  private readonly toggleBtn: HTMLButtonElement;
  private readonly sliders = new Map<keyof DevPanelState, { input: HTMLInputElement; val: HTMLSpanElement; fmt: (v: number) => string }>();
  private open = false;

  constructor(initial: DevPanelState, private readonly cb: DevPanelCallbacks) {
    this.root = document.createElement('div');
    this.root.className = 'dev-panel';

    this.toggleBtn = document.createElement('button');
    this.toggleBtn.type = 'button';
    this.toggleBtn.className = 'dev-toggle';
    this.toggleBtn.textContent = '调参 [`]';
    this.toggleBtn.addEventListener('click', () => this.toggle());
    this.root.appendChild(this.toggleBtn);

    this.body = document.createElement('div');
    this.body.className = 'dev-body hidden';
    this.root.appendChild(this.body);

    this.addSection('画面与像素');
    this.addSlider('cssPixel', '像素大小', initial.cssPixel, 1, 6, 1, (v) => `${v}px`);
    this.addToggle('outline', '轮廓描边', initial.outline);
    this.addToggle('quantise', '28色调色板', initial.quantise);
    this.addToggle('crisp', '硬边像素', initial.crisp);
    this.addToggle('shadow', '脚底投影', initial.shadow);
    this.addToggle('sky', '深空星空', initial.sky);

    this.addSection('浮岛与镜头');
    this.addSlider('islandBob', '浮岛晃动', initial.islandBob, 0, 0.35, 0.01, (v) => `${v.toFixed(2)}m`);
    this.addSlider('cameraDistance', '镜头距离', initial.cameraDistance, 16, 64, 0.5, (v) => `${v.toFixed(1)}m`);
    this.addSlider('cameraPitch', '镜头俯角', initial.cameraPitch, 25, 68, 1, (v) => `${Math.round(v)}°`);

    this.addSection('主角手感');
    this.addSlider('moveSpeed', '移动速度', initial.moveSpeed, 4, 12, 0.2, (v) => `${v.toFixed(1)}`);
    this.addSlider('dashSpeed', '冲刺初速', initial.dashSpeed, 10, 24, 0.5, (v) => `${v.toFixed(1)}`);

    const actions = document.createElement('div');
    actions.className = 'dev-actions';
    const resetCam = document.createElement('button');
    resetCam.type = 'button';
    resetCam.textContent = '回正视角 [R]';
    resetCam.addEventListener('click', () => this.cb.onResetCamera());

    const resetHero = document.createElement('button');
    resetHero.type = 'button';
    resetHero.textContent = '重置主角';
    resetHero.addEventListener('click', () => this.cb.onResetHero());

    actions.append(resetCam, resetHero);
    this.body.appendChild(actions);

    document.body.appendChild(this.root);
  }

  toggle(force?: boolean): void {
    this.open = force !== undefined ? force : !this.open;
    this.body.classList.toggle('hidden', !this.open);
    this.toggleBtn.classList.toggle('active', this.open);
  }

  syncNumber(key: keyof DevPanelState, value: number): void {
    const item = this.sliders.get(key);
    if (!item) return;
    if (document.activeElement === item.input) return;
    item.input.value = String(value);
    item.val.textContent = item.fmt(value);
  }

  dispose(): void {
    this.root.remove();
  }

  private addSection(title: string): void {
    const el = document.createElement('div');
    el.className = 'dev-sec';
    el.textContent = title;
    this.body.appendChild(el);
  }

  private addToggle<K extends keyof DevPanelState>(key: K, label: string, initial: boolean): void {
    const row = document.createElement('label');
    row.className = 'dev-row';
    const text = document.createElement('span');
    text.textContent = label;
    const input = document.createElement('input');
    input.type = 'checkbox';
    input.checked = initial;
    input.addEventListener('change', () => {
      this.cb.onChange(key, input.checked as DevPanelState[K]);
    });
    row.append(text, input);
    this.body.appendChild(row);
  }

  private addSlider<K extends keyof DevPanelState>(
    key: K,
    label: string,
    initial: number,
    min: number,
    max: number,
    step: number,
    fmt: (v: number) => string,
  ): void {
    const row = document.createElement('div');
    row.className = 'dev-slider-row';
    const head = document.createElement('div');
    head.className = 'dev-slider-head';
    const text = document.createElement('span');
    text.textContent = label;
    const val = document.createElement('span');
    val.className = 'dev-val';
    val.textContent = fmt(initial);
    head.append(text, val);

    const input = document.createElement('input');
    input.type = 'range';
    input.min = String(min);
    input.max = String(max);
    input.step = String(step);
    input.value = String(initial);
    input.addEventListener('input', () => {
      const num = Number(input.value);
      val.textContent = fmt(num);
      this.cb.onChange(key, num as DevPanelState[K]);
    });

    row.append(head, input);
    this.body.appendChild(row);
    this.sliders.set(key, { input, val, fmt });
  }
}
