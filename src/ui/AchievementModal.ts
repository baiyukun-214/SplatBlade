// Quest Journal & Achievement Medal Modal [J] + Golden Achievement Unlock Toast + Top HUD Badge.

import { ACHIEVEMENTS, TAVERN_CARDS, type AchievementDef } from '../story/AchievementData';
import { getBridgeQuestGuide } from '../story/BridgeDistrictQuests';
import type { GameProgress } from '../story/GameProgress';
import { getForgeCommissionState } from '../world/NpcSchedule';

const ACH_PIXEL_ICONS: Readonly<Record<string, string>> = {
  ach_prologue: 'rust_greatsword',
  ach_act1: 'warden_emberblade',
  ach_act2: 'silas_frostblade',
  ach_finale: 'ach_finale',
  ach_memorial: 'starlight_oath_ring',
  ach_rain_memorial: 'starlight_oath_ring',
  ach_forge_commission: 'ach_perfect_forge',
  ach_wild_treasure: 'ach_wild_treasure',
  ach_perfect_meal: 'frost_soup',
  ach_dark_meal: 'meal_dark_mystery',
  ach_perfect_forge: 'ach_perfect_forge',
  ach_tavern_champ: 'card_star_ring',
  egg_forgotten_crest: 'warden_emberblade',
  egg_astral_truth: 'starlight_astrolabe',
  egg_old_wager: 'ach_perfect_forge',
  egg_tactical_intel: 'ach_wild_treasure',
  egg_royal_secret: 'relic_morningstar_seal',
  egg_curious_taster: 'relic_stardew_vial',
  egg_citizens_hope: 'relic_star_lantern_charm',
  ach_all_interior_eggs: 'ach_finale',
};

function renderAchIcon(ach: AchievementDef, size = 28): string {
  const file = ACH_PIXEL_ICONS[ach.id];
  if (!file) return ach.icon;
  return `<img src="/art/icons/${file}.webp" alt="" style="width:${size}px;height:${size}px;image-rendering:pixelated;object-fit:contain;vertical-align:middle;" onerror="this.replaceWith(document.createTextNode('${ach.icon}'))" />`;
}

export class AchievementModal {
  private readonly badge: HTMLButtonElement;
  private readonly toastEl: HTMLDivElement;
  private readonly root: HTMLDivElement;
  private open = false;
  private tab: 'quests' | 'achievements' = 'achievements';
  private toastTimer = 0;

  constructor(
    private readonly progress: GameProgress,
    private readonly onOpenRequest: () => void,
    private readonly onClaimed: () => void,
    private readonly onClose: () => void,
  ) {
    this.badge = document.createElement('button');
    this.badge.type = 'button';
    this.badge.className = 'journal-hud-badge hud-btn hidden';
    this.badge.title = '任务日志与成就勋章 [J]';
    this.badge.addEventListener('click', () => this.onOpenRequest());

    this.toastEl = document.createElement('div');
    this.toastEl.className = 'ach-toast hidden';

    this.root = document.createElement('div');
    this.root.className = 'modal-overlay minigame-modal hidden';
    this.root.addEventListener('pointerdown', (e) => {
      if (e.target === this.root) this.close();
    });

    document.body.append(this.badge, this.toastEl, this.root);
  }

  get isOpen(): boolean {
    return this.open;
  }

  refreshBadge(visible: boolean): void {
    this.badge.classList.toggle('hidden', !visible);
    if (!visible) return;
    const unclaimed = this.progress.getUnclaimedAchievementCount();
    const unlocked = this.progress.data.unlockedAchievements.length;
    this.badge.innerHTML = `🏆 日志/成就 ${unlocked}/${ACHIEVEMENTS.length}${unclaimed > 0 ? `<span class="ach-dot">${unclaimed}</span>` : ''}`;
  }

  showUnlockToast(ach: AchievementDef): void {
    if (this.toastTimer) window.clearTimeout(this.toastTimer);
    this.toastEl.innerHTML = `<span class="ach-toast-ico">${renderAchIcon(ach, 30)}</span><div><div class="ach-toast-kicker">成就解锁 · 按 [J] 领取 ✦${ach.rewardStardust}</div><div class="ach-toast-title">${ach.title}</div></div>`;
    this.toastEl.classList.remove('hidden');
    this.toastTimer = window.setTimeout(() => {
      this.toastEl.classList.add('hidden');
      this.toastTimer = 0;
    }, 3800);
  }

  show(initialTab?: 'quests' | 'achievements'): void {
    if (initialTab) this.tab = initialTab;
    this.open = true;
    this.root.classList.remove('hidden');
    this.render();
  }

  close(): void {
    this.open = false;
    this.root.classList.add('hidden');
    this.onClose();
  }

  private render(): void {
    const d = this.progress.data;
    const forgeState = getForgeCommissionState(d, d);

    let bodyHtml = '';
    if (this.tab === 'quests') {
      const bridge = d.bridgeQuests;
      const firstLight = bridge.lamps === 'ferry' || bridge.lamps === 'gate';
      const registryDone = bridge.registry === 'posted' || bridge.registry === 'sealed';
      const bridgeStep = getBridgeQuestGuide('hub_market', bridge)?.step;
      const quests = [
        {
          tag: '主线',
          title: !d.prologueCleared
            ? '序章 · 边境苏醒'
            : !d.act1Cleared
              ? '第一幕 · 熔核征讨'
              : !d.act2Cleared
                ? '第二幕 · 霜庭对峙'
                : !d.finaleCleared
                  ? '终章 · 虚空钟楼'
                  : '主线已通关 · 自由远征',
          done: d.finaleCleared,
          desc: !d.act1Cleared
            ? '在晨星王都整备装备后，前往北侧凯旋星门出征熔核裂谷。'
            : !d.act2Cleared
              ? '前往北侧星门踏入极北霜庭，直面昔日副团长塞拉斯。'
              : !d.finaleCleared
                ? '四人全员集结，向虚空钟楼发起最终决战！'
                : '可挑战无尽碎星塔、星辉双影试炼与荒野碎星古窟。',
        },
        {
          tag: '王都委托',
          title: '第一盏灯（阿榛）',
          done: firstLight,
          status: bridge.lamps === 'new' ? '待接取' : undefined,
          desc: firstLight
            ? (bridge.lamps === 'ferry' ? '已先点渡船灯，让药船进港。' : '已先点门楼灯，让等候的车队进城。')
            : bridgeStep ?? '到中央广场找掌灯人阿榛。',
        },
        {
          tag: '王都委托',
          title: '船票的另一半（砚秋）',
          done: registryDone,
          status: !firstLight ? '待解锁' : bridge.registry === 'new' ? '待接取' : undefined,
          desc: !firstLight ? '完成「第一盏灯」后，去市集的登记桌找砚秋。'
            : registryDone
              ? (bridge.registry === 'posted' ? '已在市集公开末班船次，家属可到告示板相认。' : '原票已封存于登记册，持另一半船票可向砚秋查阅。')
              : bridgeStep,
        },
        {
          tag: '跨日委托',
          title: '明晨再会的炉火（布拉姆）',
          done: d.forgeInscriptionClaimed,
          desc:
            forgeState === 'claimed'
              ? '已完成！已领取「晨锻剑扣」。'
              : forgeState === 'ready'
                ? '已到次日清晨！快回王都铁匠铺找布拉姆取件！'
                : forgeState === 'waiting'
                  ? '布拉姆正在锻造铭文，去酒馆或篝火休息到「明天清晨」再来找他。'
                  : '白天在王都铁匠铺旁与布拉姆对话接取。',
        },
        {
          tag: '限时隐藏',
          title: '雨夜纪念碑的回声',
          done: d.rainMemorialCleared,
          desc: d.rainMemorialCleared
            ? '已完成雨夜隐藏试炼！'
            : '仅在「深夜 + 细雨」时走近王都中央广场西北角纪念碑触发（可用 [T] 调整时间等待雨夜）。',
        },
        {
          tag: '王都支线',
          title: '骑士团阵亡纪念碑回忆',
          done: d.memorialSeen,
          desc: d.memorialSeen ? '已寻回传说饰品「星辉旧誓戒」。' : '靠近王都西北角纪念碑触发闪回回忆。',
        },
        {
          tag: '荒野探索',
          title: `边境荒野宝藏与古遗迹 (${d.openedChests.length}/3 宝箱)`,
          done: d.openedChests.length >= 3 && d.wildernessRuinsSeen && d.wildernessCaveCleared,
          desc: '走出王都南门探索 3 座传说宝箱、中央碎星古遗迹共鸣、东北碎星古窟与旅人篝火料理。',
        },
      ];

      bodyHtml = `<div class="ach-list">${quests
        .map(
          (q) => `
          <div class="ach-card ${q.done ? 'done' : ''}">
            <div class="ach-info">
              <div class="ach-head"><span class="ach-tag">${q.tag}</span> <b>${q.title}</b></div>
              <div class="ach-desc">${q.desc}</div>
            </div>
            <span class="ach-status">${q.status ?? (q.done ? '已完成' : '进行中')}</span>
          </div>`,
        )
        .join('')}</div>`;
    } else {
      bodyHtml = `
        <div class="mg-buff-pill">持有星尘：✦ ${d.stardust} · 已解锁成就：${d.unlockedAchievements.length} / ${ACHIEVEMENTS.length}</div>
        <div class="ach-list">
          ${ACHIEVEMENTS.map((ach) => {
            const unlocked = d.unlockedAchievements.includes(ach.id);
            const claimed = d.claimedAchievements.includes(ach.id);
            const rewardStr = `✦${ach.rewardStardust}${ach.rewardCardId ? ` + 「${TAVERN_CARDS[ach.rewardCardId]?.name ?? ''}」卡` : ''}`;
            return `
              <div class="ach-card ${unlocked ? 'unlocked' : 'locked'}">
                <span class="ach-ico">${renderAchIcon(ach, 32)}</span>
                <div class="ach-info">
                  <div class="ach-head"><b>${ach.title}</b> <span class="ach-reward">奖励 ${rewardStr}</span></div>
                  <div class="ach-desc">${ach.desc}</div>
                </div>
                ${
                  claimed
                    ? `<span class="ach-status">已领取</span>`
                    : unlocked
                      ? `<button type="button" class="end-btn ach-claim-btn" data-claim="${ach.id}">领取</button>`
                      : `<span class="ach-status muted">未达成</span>`
                }
              </div>
            `;
          }).join('')}
        </div>
      `;
    }

    this.root.innerHTML = `
      <div class="equip-shell minigame-shell journal-shell">
        <div class="equip-header">
          <div class="equip-title">📜 任务日志与成就勋章</div>
          <div class="party-tabs">
            <button type="button" class="party-tab ${this.tab === 'quests' ? 'active' : ''}" data-tab="quests"><span class="pt-name">任务日志</span></button>
            <button type="button" class="party-tab ${this.tab === 'achievements' ? 'active' : ''}" data-tab="achievements"><span class="pt-name">成就勋章</span></button>
          </div>
          <button type="button" class="equip-close">关闭 [J / ESC]</button>
        </div>
        <div class="mg-body">${bodyHtml}</div>
      </div>
    `;

    this.root.querySelector('.equip-close')?.addEventListener('click', () => this.close());
    this.root.querySelectorAll<HTMLButtonElement>('[data-tab]').forEach((btn) => {
      btn.addEventListener('click', () => {
        this.tab = btn.dataset.tab as 'quests' | 'achievements';
        this.render();
      });
    });
    this.root.querySelectorAll<HTMLButtonElement>('[data-claim]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const claimed = this.progress.claimAchievement(btn.dataset.claim!);
        if (claimed) {
          this.onClaimed();
          this.render();
        }
      });
    });
  }

  dispose(): void {
    if (this.toastTimer) window.clearTimeout(this.toastTimer);
    this.badge.remove();
    this.toastEl.remove();
    this.root.remove();
  }
}
