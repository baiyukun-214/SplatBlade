// Dynamic Story & Exploration Quest Tracker HUD (剧情引导与探索指引).
// Tells the player what the current main story objective is, where to walk in
// Dawnstar Citadel, and what optional areas (Smithy, Training Yard, Endless Spire) to explore.

import type { GameProgress } from '../story/GameProgress';
import type { ChapterId } from '../world/ChapterData';

export class QuestTracker {
  private readonly root: HTMLDivElement;
  private lastKey = '';

  constructor() {
    this.root = document.createElement('div');
    this.root.className = 'quest-tracker hidden';
    document.body.appendChild(this.root);
  }

  update(visible: boolean, chapterId: ChapterId, progress: GameProgress): void {
    this.root.classList.toggle('hidden', !visible);
    if (!visible) return;

    const d = progress.data;
    const key = `${chapterId}|${d.prologueCleared}|${d.act1Cleared}|${d.act2Cleared}|${d.finaleCleared}|${d.bestSpireFloor}`;
    if (key === this.lastKey) return;
    this.lastKey = key;

    let mainTitle = '';
    let mainStep = '';
    let exploreHint = '';

    if (!d.prologueCleared) {
      mainTitle = '主线 · 序章：边境苏醒';
      mainStep = '在战棋中击败「遗迹守卫」，唤醒失传的星辉剑技。';
      exploreHint = '提示：点蓝格走位，按 [1~4] 放技能，站敌人背面触发夹击追击！';
    } else if (!d.act1Cleared) {
      mainTitle = '主线 · 第一幕：熔核征讨';
      mainStep = chapterId === 'hub'
        ? '前往广场北侧「远征星门」或按 [TAB] 出征第一幕，与布拉姆并肩作战！'
        : '击败「锻造之王」，揭开布拉姆认出你身世的秘密。';
      exploreHint = '王都可逛：西侧铁匠铺换装 · 东侧演武场打木桩 · [TAB] 随时挑战无尽碎星塔';
    } else if (!d.act2Cleared) {
      mainTitle = '主线 · 第二幕：霜庭对峙';
      mainStep = chapterId === 'hub'
        ? '与西侧铁匠铺旁的布拉姆交谈，随后北上星门出征「霜庭对峙」见塞拉斯！'
        : '在霜庭战棋对决中击败昔日副团长「塞拉斯」，唤醒三年前真相。';
      exploreHint = '王都可逛：与莱拉/布拉姆对话触发主城剧情 · 铁匠铺装配连锁闪电/冲天火柱';
    } else if (!d.finaleCleared) {
      mainTitle = '主线 · 终章：虚空钟楼';
      mainStep = chapterId === 'hub'
        ? '星辉骑士团四人已齐聚！可先找演武场北侧的塞拉斯交谈，再进星门迎战终章！'
        : '率领四人全员击败「星核裁决者」，亲手抉择晨星王国的双结局！';
      exploreHint = '提示：终章击败 Boss 后将触发双结局分支与终极传说奖励';
    } else {
      mainTitle = '终章已通关 · 自由远征与无尽爬塔';
      mainStep = `前往北侧星门挑战「无尽碎星塔」（当前纪录：第 ${d.bestSpireFloor ?? 0} 层），冲击更高层数！`;
      exploreHint = '按 [C] 切换装备与流派 · 按 [TAB] 随时重温任意主线章节或进入碎星塔';
    }

    this.root.innerHTML = `
      <div class="qt-head">✦ 当前指引</div>
      <div class="qt-main-title">${mainTitle}</div>
      <div class="qt-main-step">${mainStep}</div>
      <div class="qt-sub">${exploreHint}</div>
    `;
  }

  dispose(): void {
    this.root.remove();
  }
}
