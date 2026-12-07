import type { GameProgress } from '../story/GameProgress';
import { getBridgeQuestGuide } from '../story/BridgeDistrictQuests';
import { getForgeCommissionState, isRainMemorialAvailable } from '../world/NpcSchedule';
import type { ChapterId } from '../world/ChapterData';
import type { WorldClockState } from '../world/WorldClock';

export class QuestTracker {
  private readonly root: HTMLDivElement;
  private readonly title: HTMLDivElement;
  private readonly objective: HTMLDivElement;
  private readonly hints: HTMLDivElement;
  private lastKey = '';

  constructor() {
    this.root = document.createElement('div');
    this.root.className = 'quest-tracker hidden';
    this.root.innerHTML = `
      <div class="qt-head">✦ 当前指引</div>
      <div class="qt-main-title"></div>
      <div class="qt-main-step"></div>
      <div class="qt-sub"></div>
    `;
    this.title = this.root.querySelector('.qt-main-title')!;
    this.objective = this.root.querySelector('.qt-main-step')!;
    this.hints = this.root.querySelector('.qt-sub')!;
    document.body.appendChild(this.root);
  }

  update(visible: boolean, chapterId: ChapterId, progress: GameProgress, clock?: WorldClockState): void {
    this.root.classList.toggle('hidden', !visible);
    if (!visible) return;

    const data = progress.data;
    const key = [
      chapterId, data.prologueCleared, data.act1Cleared, data.act2Cleared, data.finaleCleared,
      data.bestSpireFloor, data.forgeInscriptionDay, data.forgeInscriptionClaimed, data.rainMemorialCleared,
      data.bridgeQuests.lamps, data.bridgeQuests.registry,
      clock?.day, clock?.timeOfDay, clock?.weather,
    ].join('|');
    if (key === this.lastKey) return;
    this.lastKey = key;

    const expedition = chapterId === 'hub' ? '从广场北侧远征星门出发' : '打开 [TAB] 远征星图';
    let mainTitle: string;
    let mainStep: string;
    if (!data.prologueCleared) {
      mainTitle = '主线 · 序章：边境苏醒';
      mainStep = '击败「遗迹守卫」，唤醒失传的星辉剑技。';
    } else if (!data.act1Cleared) {
      mainTitle = '主线 · 第一幕：熔核征讨';
      mainStep = `${expedition}，前往熔炉与布拉姆会合。`;
    } else if (!data.act2Cleared) {
      mainTitle = '主线 · 第二幕：霜庭对峙';
      mainStep = `${expedition}，去霜庭上听塞拉斯的证词。`;
    } else if (!data.finaleCleared) {
      mainTitle = '主线 · 终章：虚空钟楼';
      mainStep = `${expedition}，在原初星环启动前登上钟楼。`;
    } else {
      mainTitle = '自由远征 · 无尽碎星塔';
      mainStep = `${expedition}，挑战碎星塔（纪录第 ${data.bestSpireFloor} 层）。`;
    }

    const hints: string[] = [];
    const bridge = getBridgeQuestGuide(chapterId, data.bridgeQuests);
    if (bridge?.active) {
      this.title.textContent = bridge.title;
      this.objective.textContent = bridge.step;
      hints.push(mainTitle);
    } else {
      this.title.textContent = mainTitle;
      this.objective.textContent = mainStep;
      if (bridge) hints.push(bridge.title + ' · ' + bridge.step);
    }
    if (clock && chapterId !== 'wilderness') {
      const commission = getForgeCommissionState(clock, data);
      if (commission === 'ready') hints.push('明晨再会的炉火 · 黎明时到铁匠铺找布拉姆领扣');
      else if (commission === 'waiting') hints.push('明晨再会的炉火 · 等下一次黎明，再去王都铁匠铺');
      else if (commission === 'available' && progress.hasPartyMember('bram')) {
        hints.push('明晨再会的炉火 · 白天到王都铁匠铺找布拉姆');
      }

      if (isRainMemorialAvailable(clock, data.rainMemorialCleared)) {
        hints.push('雨夜纪念碑的回声 · 到王都西北角查看夜雨里的灯');
      }
      if (data.rainMemorialCleared && chapterId === 'hub') {
        hints.push('已达成 · 雨夜纪念碑的回声');
      }
    }
    if (!hints.length) {
      if (chapterId === 'hub') hints.push('西侧铁匠铺整备 · 南门通往边境荒野');
      else if (chapterId === 'hub_market') hints.push('夜间可在酒馆门廊找到布拉姆');
      else if (chapterId === 'hub_observatory') hints.push('入夜后莱拉会到观星台观测');
      else if (chapterId === 'wilderness') hints.push('南侧古道通往王都 · 西边营火可以休整');
      else hints.push('点蓝格走位 · 按 [1–4] 选择技能');
    }

    this.hints.replaceChildren(...hints.map((hint) => {
      const row = document.createElement('div');
      row.textContent = hint;
      return row;
    }));
  }

  dispose(): void {
    this.root.remove();
  }
}
