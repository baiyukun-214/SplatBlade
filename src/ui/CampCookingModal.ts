// Wilderness Traveler's Campfire Cooking Mini-Game:
// Pick 2 ingredients -> 5s Flame Control Bar (hold button/Space to fan flames into the gold sweet spot)
// -> grants a party-wide Tactics Buff for 2 battles, or hilarious Dark Cuisine with companion banter!

import {
  INGREDIENTS,
  matchRecipe,
  RECIPES,
  type IngredientId,
  type MealBuff,
} from '../story/AchievementData';
import type { GameProgress } from '../story/GameProgress';
import type { CharacterId } from '../story/StoryData';

const ALL_INGREDIENTS: IngredientId[] = ['wild_meat', 'starberry', 'frost_shroom', 'dawn_spice'];

const RECIPE_ICON_MAP: Record<string, string> = {
  forge_roast: 'forge_roast',
  frost_soup: 'frost_soup',
  ranger_skewer: 'meal_ranger_skewer',
  knight_stew: 'meal_knight_stew',
  starlight_tea: 'meal_starlight_tea',
};

function pixelIconImg(file: string, fallback: string, size = 26): string {
  return `<img src="/art/icons/${file}.webp" alt="" style="width:${size}px;height:${size}px;image-rendering:pixelated;object-fit:contain;vertical-align:middle;" onerror="this.replaceWith(document.createTextNode('${fallback}'))" />`;
}

export class CampCookingModal {
  private readonly root: HTMLDivElement;
  private open = false;
  private picked: IngredientId[] = [];
  private stage: 'pick' | 'cook' | 'result' = 'pick';

  // Cooking flame simulation state
  private rafId = 0;
  private lastTs = 0;
  private elapsed = 0;
  private readonly duration = 4.8;
  private heat = 28;
  private heatVel = 0;
  private holding = false;
  private sweetTime = 0;
  private resultText = '';
  private resultSub = '';
  private resultGood = true;

  constructor(
    private readonly progress: GameProgress,
    private readonly onSound: (kind: 'hit' | 'good' | 'bad') => void,
    private readonly onToast: (speaker: CharacterId, text: string) => void,
    private readonly onUpdated: () => void,
    private readonly onClose: () => void,
  ) {
    this.root = document.createElement('div');
    this.root.className = 'modal-overlay minigame-modal hidden';
    this.root.addEventListener('pointerdown', (e) => {
      if (e.target === this.root && this.stage !== 'cook') this.close();
    });
    document.body.appendChild(this.root);
    window.addEventListener('keydown', this.onKeyDown);
    window.addEventListener('keyup', this.onKeyUp);
  }

  get isOpen(): boolean {
    return this.open;
  }

  show(): void {
    this.open = true;
    this.picked = [];
    this.stage = 'pick';
    this.root.classList.remove('hidden');
    this.render();
  }

  close(): void {
    this.stopLoop();
    this.open = false;
    this.holding = false;
    this.root.classList.add('hidden');
    this.onClose();
  }

  private onKeyDown = (e: KeyboardEvent): void => {
    if (!this.open) return;
    if (e.code === 'Space' && this.stage === 'cook') {
      e.preventDefault();
      this.holding = true;
    } else if (e.code === 'Escape' && this.stage !== 'cook') {
      this.close();
    }
  };

  private onKeyUp = (e: KeyboardEvent): void => {
    if (e.code === 'Space') this.holding = false;
  };

  private stopLoop(): void {
    if (this.rafId) {
      cancelAnimationFrame(this.rafId);
      this.rafId = 0;
    }
  }

  private startCooking(): void {
    if (this.picked.length !== 2) return;
    const [a, b] = this.picked;
    if (a === b && (this.progress.data.ingredients[a] ?? 0) < 2) return;
    if ((this.progress.data.ingredients[a] ?? 0) < 1 || (this.progress.data.ingredients[b] ?? 0) < 1) return;

    this.progress.addIngredient(a, -1);
    this.progress.addIngredient(b, -1);

    this.stage = 'cook';
    this.elapsed = 0;
    this.heat = 28;
    this.heatVel = 0;
    this.sweetTime = 0;
    this.holding = false;
    this.render();

    this.lastTs = performance.now();
    const tick = (now: number) => {
      if (!this.open || this.stage !== 'cook') return;
      const dt = Math.min(0.05, Math.max(0.004, (now - this.lastTs) / 1000));
      this.lastTs = now;
      this.elapsed += dt;

      // Gravity pulls flame down, holding fans flame up; slight wind jitter adds fun
      const wind = Math.sin(this.elapsed * 5.2) * 14;
      const accel = (this.holding ? 128 : -96) + wind;
      this.heatVel = Math.max(-75, Math.min(75, this.heatVel + accel * dt));
      this.heat = Math.max(0, Math.min(100, this.heat + this.heatVel * dt));
      if (this.heat <= 0 || this.heat >= 100) this.heatVel *= -0.25;

      const inSweet = this.heat >= 48 && this.heat <= 74;
      if (inSweet) this.sweetTime += dt;

      const pointer = this.root.querySelector<HTMLElement>('.cook-pointer');
      const timerFill = this.root.querySelector<HTMLElement>('.cook-timer-fill');
      const sweetLabel = this.root.querySelector<HTMLElement>('.cook-sweet-pct');
      if (pointer) {
        pointer.style.left = `${this.heat.toFixed(1)}%`;
        pointer.classList.toggle('hot', inSweet);
      }
      if (timerFill) timerFill.style.width = `${Math.min(100, (this.elapsed / this.duration) * 100).toFixed(1)}%`;
      if (sweetLabel) sweetLabel.textContent = `金焰火候 ${Math.round((this.sweetTime / this.duration) * 100)}%`;

      if (this.elapsed >= this.duration) {
        this.finishCooking();
        return;
      }
      this.rafId = requestAnimationFrame(tick);
    };
    this.rafId = requestAnimationFrame(tick);
  }

  private finishCooking(): void {
    this.stopLoop();
    const [a, b] = this.picked;
    const recipe = matchRecipe(a, b);
    const ratio = this.sweetTime / this.duration;

    if (!recipe || ratio < 0.28) {
      this.progress.data.darkMeals++;
      this.progress.save();
      this.onSound('bad');
      this.resultGood = false;
      this.resultText = `${pixelIconImg('meal_dark_mystery', '💀', 30)} 焦黑神秘炖锅（黑暗料理）`;
      this.resultSub = '锅里冒出了一团紫色浓烟……虽然吃不下去，但解锁了珍贵的人生经验！';
      this.onToast('lyra', '艾什……这锅冒紫烟的东西，要不还是留给遗迹守卫吃吧？');
    } else if (ratio >= 0.56) {
      const buff: MealBuff = {
        ...recipe.buff,
        name: `★ 完美 · ${recipe.buff.name}`,
        atkPct: recipe.buff.atkPct ? Math.round(recipe.buff.atkPct * 1.25) : undefined,
        hpBonus: recipe.buff.hpBonus ? Math.round(recipe.buff.hpBonus * 1.3) : undefined,
        remainingBattles: 2,
      };
      this.progress.setMealBuff(buff);
      this.progress.data.perfectMeals++;
      this.progress.addStardust(15);
      this.onSound('good');
      this.resultGood = true;
      this.resultText = `${pixelIconImg(RECIPE_ICON_MAP[recipe.id] ?? 'forge_roast', recipe.icon, 30)} 完美料理：${recipe.name}！`;
      this.resultSub = `获得强化战棋 Buff（${buff.desc}，持续 2 场战斗）并获赠 +15 星尘！`;
      this.onToast('bram', `哈哈哈！闻着这香味，老子能一斧劈翻两座铁炉！`);
    } else {
      const buff: MealBuff = { ...recipe.buff, remainingBattles: 2 };
      this.progress.setMealBuff(buff);
      this.onSound('hit');
      this.resultGood = true;
      this.resultText = `${pixelIconImg(RECIPE_ICON_MAP[recipe.id] ?? 'forge_roast', recipe.icon, 30)} 烹制成功：${recipe.name}`;
      this.resultSub = `获得战棋 Buff（${buff.desc}，持续 2 场战斗）！`;
      this.onToast('lyra', `热腾腾的${recipe.name}做好啦，下场战棋全队都能享受到加成！`);
    }

    this.stage = 'result';
    this.onUpdated();
    this.render();
  }

  private render(): void {
    const activeBuff = this.progress.data.activeMealBuff;
    const buffLine = activeBuff
      ? `<div class="mg-buff-pill">当前生效：${activeBuff.icon} ${activeBuff.name}（剩余 ${activeBuff.remainingBattles} 场）</div>`
      : '';

    let bodyHtml = '';
    if (this.stage === 'pick') {
      const preview = this.picked.length === 2 ? matchRecipe(this.picked[0], this.picked[1]) : null;
      const previewHtml =
        this.picked.length < 2
          ? `<div class="mg-hint">请选择 2 种食材下锅（还差 ${2 - this.picked.length} 种）</div>`
          : preview
            ? `<div class="mg-recipe-preview good">${pixelIconImg(RECIPE_ICON_MAP[preview.id] ?? 'forge_roast', preview.icon, 22)} 预计成品：<b>${preview.name}</b> — ${preview.desc}</div>`
            : `<div class="mg-recipe-preview warn">⚠ 未知搭配 — 可能会端出令人沉默的「黑暗料理」</div>`;

      const ingCards = ALL_INGREDIENTS.map((id) => {
        const def = INGREDIENTS[id];
        const qty = this.progress.data.ingredients[id] ?? 0;
        const chosenCount = this.picked.filter((x) => x === id).length;
        const disabled = qty - chosenCount <= 0;
        return `
          <button type="button" class="mg-ing-btn ${chosenCount > 0 ? 'selected' : ''}" data-ing="${id}" ${disabled && chosenCount === 0 ? 'disabled' : ''}>
            <span class="mg-ing-ico">${pixelIconImg(`ing_${id}`, def.icon, 36)}</span>
            <span class="mg-ing-name">${def.name}</span>
            <span class="mg-ing-qty">库存 ×${qty}${chosenCount > 0 ? ` (已选${chosenCount})` : ''}</span>
          </button>
        `;
      }).join('');

      const recipeChips = RECIPES.map(
        (r) => `<span class="mg-recipe-chip">${pixelIconImg(RECIPE_ICON_MAP[r.id] ?? 'forge_roast', r.icon, 18)} ${r.name} = ${INGREDIENTS[r.pair[0]].name}+${INGREDIENTS[r.pair[1]].name}</span>`,
      ).join('');

      bodyHtml = `
        ${buffLine}
        <div class="mg-ing-grid">${ingCards}</div>
        ${previewHtml}
        <div class="mg-actions">
          <button type="button" class="end-btn secondary" data-act="clear" ${this.picked.length === 0 ? 'disabled' : ''}>重选食材</button>
          <button type="button" class="end-btn" data-act="start" ${this.picked.length !== 2 ? 'disabled' : ''}>🔥 点火开煮</button>
        </div>
        <div class="mg-recipe-book">${recipeChips}</div>
      `;
    } else if (this.stage === 'cook') {
      bodyHtml = `
        <div class="cook-arena">
          <div class="cook-sweet-pct">金焰火候 0%</div>
          <div class="cook-gauge">
            <div class="cook-sweet-zone"></div>
            <div class="cook-pointer" style="left:${this.heat}%">🔥</div>
          </div>
          <div class="cook-timer-track"><div class="cook-timer-fill"></div></div>
          <button type="button" class="end-btn cook-fan-btn">按住鼓风升温（或长按 SPACE）</button>
        </div>
      `;
    } else {
      bodyHtml = `
        <div class="mg-result ${this.resultGood ? 'good' : 'bad'}">
          <div class="mg-res-title">${this.resultText}</div>
          <div class="mg-res-sub">${this.resultSub}</div>
          <div class="mg-actions">
            <button type="button" class="end-btn" data-act="again">再煮一锅</button>
            <button type="button" class="end-btn secondary" data-act="close">返回荒野</button>
          </div>
        </div>
      `;
    }

    this.root.innerHTML = `
      <div class="equip-shell minigame-shell">
        <div class="equip-header">
          <div class="equip-title">🔥 荒野篝火料理 · 旅人营地</div>
          <button type="button" class="equip-close" ${this.stage === 'cook' ? 'disabled' : ''}>关闭 [ESC]</button>
        </div>
        <div class="mg-body">${bodyHtml}</div>
      </div>
    `;

    this.root.querySelector('.equip-close')?.addEventListener('click', () => this.close());
    this.root.querySelectorAll<HTMLButtonElement>('[data-ing]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const id = btn.dataset.ing as IngredientId;
        const qty = this.progress.data.ingredients[id] ?? 0;
        const chosen = this.picked.filter((x) => x === id).length;
        if (this.picked.length >= 2) {
          this.picked.shift();
        }
        if (qty > chosen) {
          this.picked.push(id);
          this.onSound('hit');
          this.render();
        }
      });
    });
    this.root.querySelector('[data-act="clear"]')?.addEventListener('click', () => {
      this.picked = [];
      this.render();
    });
    this.root.querySelector('[data-act="start"]')?.addEventListener('click', () => this.startCooking());
    this.root.querySelector('[data-act="again"]')?.addEventListener('click', () => {
      this.picked = [];
      this.stage = 'pick';
      this.render();
    });
    this.root.querySelector('[data-act="close"]')?.addEventListener('click', () => this.close());

    const fanBtn = this.root.querySelector<HTMLButtonElement>('.cook-fan-btn');
    if (fanBtn) {
      fanBtn.addEventListener('pointerdown', (e) => {
        e.preventDefault();
        this.holding = true;
      });
      const release = () => {
        this.holding = false;
      };
      fanBtn.addEventListener('pointerup', release);
      fanBtn.addEventListener('pointerleave', release);
      fanBtn.addEventListener('pointercancel', release);
    }
  }

  dispose(): void {
    this.stopLoop();
    window.removeEventListener('keydown', this.onKeyDown);
    window.removeEventListener('keyup', this.onKeyUp);
    this.root.remove();
  }
}
