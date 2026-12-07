// Achievement registry, Campfire Cooking recipes/ingredients, and Tavern 3x3 Starlight Card data.

import type { SaveData } from './GameProgress';

export type IngredientId = 'starberry' | 'frost_shroom' | 'wild_meat' | 'dawn_spice';

export interface IngredientDef {
  id: IngredientId;
  name: string;
  icon: string;
  desc: string;
}

export const INGREDIENTS: Record<IngredientId, IngredientDef> = {
  starberry: { id: 'starberry', name: '星露果', icon: '🫐', desc: '荒野草坡常见的微光浆果，清甜提神。' },
  frost_shroom: { id: 'frost_shroom', name: '霜雪菌', icon: '🍄', desc: '北境霜径生长的冷光菌菇，富含星力。' },
  wild_meat: { id: 'wild_meat', name: '荒野鲜肉', icon: '🍖', desc: '饱满紧实的荒野兽肉，烤炙后香气四溢。' },
  dawn_spice: { id: 'dawn_spice', name: '晨星香料', icon: '🌿', desc: '王都商队流传的暖胃秘制香草。' },
};

export interface MealBuff {
  id: string;
  name: string;
  icon: string;
  desc: string;
  atkPct?: number;
  startSp?: number;
  moveBonus?: number;
  hpBonus?: number;
  remainingBattles: number;
}

export interface RecipeDef {
  id: string;
  name: string;
  icon: string;
  pair: [IngredientId, IngredientId];
  desc: string;
  buff: Omit<MealBuff, 'remainingBattles'>;
}

export const RECIPES: readonly RecipeDef[] = [
  {
    id: 'forge_roast',
    name: '熔炉炙烤肉排',
    icon: '🥩',
    pair: ['wild_meat', 'dawn_spice'],
    desc: '下 2 场战棋全队攻击 +15%。',
    buff: { id: 'forge_roast', name: '熔炉炙烤肉排', icon: '🥩', desc: '全队攻击 +15%', atkPct: 15 },
  },
  {
    id: 'frost_soup',
    name: '霜露星辉浓汤',
    icon: '🍲',
    pair: ['frost_shroom', 'starberry'],
    desc: '下 2 场战棋开局额外 +1 SP。',
    buff: { id: 'frost_soup', name: '霜露星辉浓汤', icon: '🍲', desc: '开局额外 +1 SP', startSp: 1 },
  },
  {
    id: 'ranger_skewer',
    name: '游侠星果烤串',
    icon: '🍢',
    pair: ['wild_meat', 'starberry'],
    desc: '下 2 场战棋全队移动力 +1。',
    buff: { id: 'ranger_skewer', name: '游侠星果烤串', icon: '🍢', desc: '全队移动力 +1', moveBonus: 1 },
  },
  {
    id: 'knight_stew',
    name: '骑士团炖菌锅',
    icon: '🥘',
    pair: ['wild_meat', 'frost_shroom'],
    desc: '下 2 场战棋全队生命上限 +35、攻击 +8%。',
    buff: { id: 'knight_stew', name: '骑士团炖菌锅', icon: '🥘', desc: '全队 HP+35 / 攻+8%', hpBonus: 35, atkPct: 8 },
  },
  {
    id: 'starlight_tea',
    name: '晨星安神花茶',
    icon: '🍵',
    pair: ['starberry', 'dawn_spice'],
    desc: '下 2 场战棋开局 +1 SP、移动力 +1。',
    buff: { id: 'starlight_tea', name: '晨星安神花茶', icon: '🍵', desc: '开局 +1 SP / 移速 +1', startSp: 1, moveBonus: 1 },
  },
];

export function matchRecipe(a: IngredientId, b: IngredientId): RecipeDef | null {
  for (const r of RECIPES) {
    if ((r.pair[0] === a && r.pair[1] === b) || (r.pair[0] === b && r.pair[1] === a)) return r;
  }
  return null;
}

export interface TavernCardDef {
  id: string;
  name: string;
  icon: string;
  accent: string;
  /** Top, Right, Bottom, Left edge power (1..9). */
  sides: [number, number, number, number];
  rarity: 'common' | 'rare' | 'legendary';
}

export const TAVERN_CARDS: Record<string, TavernCardDef> = {
  card_ash: { id: 'card_ash', name: '艾什', icon: '⚔', accent: '#d8484e', sides: [6, 7, 5, 6], rarity: 'rare' },
  card_lyra: { id: 'card_lyra', name: '莱拉', icon: '✦', accent: '#5fa8e8', sides: [7, 5, 6, 6], rarity: 'rare' },
  card_bram: { id: 'card_bram', name: '布拉姆', icon: '🔨', accent: '#e8893a', sides: [5, 8, 7, 4], rarity: 'rare' },
  card_silas: { id: 'card_silas', name: '塞拉斯', icon: '❄', accent: '#7ad4ff', sides: [8, 6, 4, 7], rarity: 'rare' },
  card_kael: { id: 'card_kael', name: '凯尔', icon: '🏹', accent: '#62c77c', sides: [6, 5, 7, 5], rarity: 'common' },
  card_sera: { id: 'card_sera', name: '塞拉', icon: '🛡', accent: '#ecc453', sides: [7, 6, 6, 5], rarity: 'common' },
  card_scout: { id: 'card_scout', name: '黑曜斥候', icon: '🗡', accent: '#9a7a8a', sides: [4, 5, 4, 5], rarity: 'common' },
  card_golem: { id: 'card_golem', name: '遗迹守卫', icon: '🗿', accent: '#c9563c', sides: [7, 6, 8, 5], rarity: 'rare' },
  card_forge_lord: { id: 'card_forge_lord', name: '锻造之王', icon: '🔥', accent: '#ff7a33', sides: [8, 7, 7, 6], rarity: 'legendary' },
  card_arbiter: { id: 'card_arbiter', name: '星核裁决', icon: '🌌', accent: '#b87dff', sides: [8, 8, 7, 7], rarity: 'legendary' },
  card_star_ring: { id: 'card_star_ring', name: '原初星环', icon: '❂', accent: '#ffd86b', sides: [9, 6, 6, 8], rarity: 'legendary' },
  card_rain_ghost: { id: 'card_rain_ghost', name: '雨夜残影', icon: '👻', accent: '#66b8ff', sides: [6, 8, 5, 8], rarity: 'legendary' },
};

export const STARTER_CARDS = ['card_ash', 'card_lyra', 'card_kael', 'card_sera', 'card_scout', 'card_bram'];

export interface TavernOpponent {
  id: string;
  name: string;
  title: string;
  nightOnly?: boolean;
  deck: string[];
  winRewardStardust: number;
  winCardId: string;
  quips: { start: string; flip: string; win: string; lose: string };
}

export const TAVERN_OPPONENTS: readonly TavernOpponent[] = [
  {
    id: 'lyra',
    name: '莱拉',
    title: '稳健控场 · 观星牌手',
    deck: ['card_lyra', 'card_sera', 'card_kael', 'card_scout', 'card_ash'],
    winRewardStardust: 35,
    winCardId: 'card_silas',
    quips: {
      start: '我用星盘算过三步后的局面了，艾什可别手下留情！',
      flip: '嘿嘿，这块中路我就收下了。',
      win: '看来今天星象站在我这边，再来一局吗？',
      lose: '哇，居然被你反翻两张……这张「塞拉斯」卡归你啦！',
    },
  },
  {
    id: 'bram',
    name: '布拉姆',
    title: '刚猛压制 · 铁匠老将',
    deck: ['card_bram', 'card_golem', 'card_forge_lord', 'card_scout', 'card_ash'],
    winRewardStardust: 45,
    winCardId: 'card_forge_lord',
    quips: {
      start: '哈哈哈！喝酒打牌讲究个痛快，看老头子的大点数砸死你！',
      flip: '咚！跟老子的战斧一样结实！',
      win: '哈哈，姜还是老的辣！喝口麦酒再来！',
      lose: '好小子，居然被你四两拨千斤翻了盘！这枚卡拿去！',
    },
  },
  {
    id: 'silas',
    name: '塞拉斯',
    title: '精准反杀 · 霜刃牌手',
    deck: ['card_silas', 'card_golem', 'card_rain_ghost', 'card_lyra', 'card_kael'],
    winRewardStardust: 55,
    winCardId: 'card_rain_ghost',
    quips: {
      start: '……陪你下完这局，顺便检验一下你的大局观，团长。',
      flip: '破绽太明显了。',
      win: '棋盘如战场，少算一步就会满盘皆输。',
      lose: '……漂亮的后手翻盘。确实配得上星辉团长之名。',
    },
  },
  {
    id: 'midnight_master',
    name: '暗巷蒙面牌圣',
    title: '深夜限定 · 传奇牌局',
    nightOnly: true,
    deck: ['card_star_ring', 'card_arbiter', 'card_forge_lord', 'card_silas', 'card_rain_ghost'],
    winRewardStardust: 90,
    winCardId: 'card_star_ring',
    quips: {
      start: '深夜才敢来酒馆暗桌的客人可不多……赢了我，原初星环卡归你。',
      flip: '呵，早料到你会落在这里。',
      win: '火候还差一点，明天深夜再来吧。',
      lose: '令人佩服……这枚「原初星环」传说卡，我心服口服！',
    },
  },
];

export interface AchievementDef {
  id: string;
  icon: string;
  title: string;
  desc: string;
  rewardStardust: number;
  rewardCardId?: string;
  check: (d: SaveData) => boolean;
}

export const ACHIEVEMENTS: readonly AchievementDef[] = [
  {
    id: 'ach_prologue',
    icon: '⚔',
    title: '碎星初醒',
    desc: '通关序章「边境苏醒」，踏入晨星王都。',
    rewardStardust: 40,
    check: (d) => d.prologueCleared,
  },
  {
    id: 'ach_act1',
    icon: '🔥',
    title: '熔炉重逢',
    desc: '通关第一幕「熔核征讨」，老将布拉姆归队。',
    rewardStardust: 60,
    check: (d) => d.act1Cleared,
  },
  {
    id: 'ach_act2',
    icon: '❄',
    title: '霜庭冰释',
    desc: '通关第二幕「霜庭对峙」，副团长塞拉斯归队。',
    rewardStardust: 80,
    check: (d) => d.act2Cleared,
  },
  {
    id: 'ach_finale',
    icon: '👑',
    title: '晨星裁决',
    desc: '通关终章「虚空钟楼」，亲手决定王国命运。',
    rewardStardust: 150,
    rewardCardId: 'card_arbiter',
    check: (d) => d.finaleCleared,
  },
  {
    id: 'ach_memorial',
    icon: '💍',
    title: '旧誓回响',
    desc: '在王都纪念碑触发隐藏回忆，寻回星辉旧誓戒。',
    rewardStardust: 45,
    check: (d) => d.memorialSeen,
  },
  {
    id: 'ach_rain_memorial',
    icon: '🌧',
    title: '雨夜守望者',
    desc: '在深夜雨天触发并完成「雨夜纪念碑的回声」隐藏试炼。',
    rewardStardust: 90,
    rewardCardId: 'card_rain_ghost',
    check: (d) => d.rainMemorialCleared,
  },
  {
    id: 'ach_forge_commission',
    icon: '🌅',
    title: '明晨之约',
    desc: '完成布拉姆的跨日锻造委托「明晨再会的炉火」。',
    rewardStardust: 65,
    check: (d) => d.forgeInscriptionClaimed,
  },
  {
    id: 'ach_wild_treasure',
    icon: '🧭',
    title: '荒野寻宝家',
    desc: '开启边境荒野全部 3 座传说宝箱并触发碎星古遗迹共鸣。',
    rewardStardust: 80,
    check: (d) => d.openedChests.length >= 3 && d.wildernessRuinsSeen,
  },
  {
    id: 'ach_perfect_meal',
    icon: '🍲',
    title: '荒野星级大厨',
    desc: '在旅人篝火成功烹制出 1 道「完美料理」。',
    rewardStardust: 45,
    check: (d) => d.perfectMeals >= 1,
  },
  {
    id: 'ach_dark_meal',
    icon: '💀',
    title: '黑暗料理大师',
    desc: '在篝火旁意外端出 1 份令全队沉默的「黑暗料理」。',
    rewardStardust: 35,
    check: (d) => d.darkMeals >= 1,
  },
  {
    id: 'ach_perfect_forge',
    icon: '⚒',
    title: '王都神匠',
    desc: '在铁匠铺打铁 QTE 中达成「匠魂大成功」（3 连完美）。',
    rewardStardust: 60,
    check: (d) => d.perfectForges >= 1,
  },
  {
    id: 'ach_tavern_champ',
    icon: '🃏',
    title: '晨星牌桌传奇',
    desc: '在晨星酒馆「3×3 星辉酒馆棋」中累计赢得 3 场胜利。',
    rewardStardust: 90,
    rewardCardId: 'card_golem',
    check: (d) => d.tavernWins >= 3,
  },
  {
    id: 'egg_forgotten_crest',
    icon: '🔥',
    title: '炉火下的旧徽章',
    desc: '在碎星酒馆壁炉松动砖块中寻回失落的碎星骑士团徽章。',
    rewardStardust: 35,
    check: (d) => d.foundEasterEggs.includes('egg_tavern_hearth_brick'),
  },
  {
    id: 'egg_astral_truth',
    icon: '🌌',
    title: '裂隙彼端的注视',
    desc: '在星穹秘藏馆调查中央悬浮星盘，窥见碎星执政官的真相。',
    rewardStardust: 45,
    check: (d) => d.foundEasterEggs.includes('egg_archive_astrolabe'),
  },
  {
    id: 'egg_old_wager',
    icon: '⚒',
    title: '酒后劈陨铁之约',
    desc: '在王室军械秘库调查发光断剑图纸，听托林讲起与布拉姆的旧赌约。',
    rewardStardust: 35,
    check: (d) => d.foundEasterEggs.includes('egg_armory_blueprint'),
  },
  {
    id: 'egg_tactical_intel',
    icon: '🗺',
    title: '沙盘奇策',
    desc: '在骑士团营房检视战术沙盘，发现赤炉山脉熔岩储罐的破局点。',
    rewardStardust: 35,
    check: (d) => d.foundEasterEggs.includes('egg_barracks_sandtable'),
  },
  {
    id: 'egg_royal_secret',
    icon: '🖼',
    title: '画框后的议会密录',
    desc: '在星纹贵族宅邸拨开斜挂油画，读到十年前星隙初开的真相。',
    rewardStardust: 40,
    check: (d) => d.foundEasterEggs.includes('egg_manor_portrait'),
  },
  {
    id: 'egg_curious_taster',
    icon: '🧪',
    title: '勇敢的试药员',
    desc: '在炼金与草药铺喝下玛莎婆婆的无标签冒泡星露。',
    rewardStardust: 30,
    check: (d) => d.foundEasterEggs.includes('egg_market_mystery_potion'),
  },
  {
    id: 'egg_citizens_hope',
    icon: '🏮',
    title: '炭笔画中的骑士',
    desc: '在祈星民居小屋发现露娜珍藏的木剑与银发骑士炭笔画。',
    rewardStardust: 40,
    check: (d) => d.foundEasterEggs.includes('egg_cottage_wooden_sword'),
  },
  {
    id: 'ach_all_interior_eggs',
    icon: '👑',
    title: '王都秘闻收藏家',
    desc: '探索晨星王都全部 7 间室内并发现所有隐藏彩蛋。',
    rewardStardust: 120,
    rewardCardId: 'card_star_ring',
    check: (d) => d.foundEasterEggs.length >= 7,
  },
];
