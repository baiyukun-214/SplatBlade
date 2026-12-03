// Multi-chapter & Biome Palette Registry for SplatBlade:
// - Hub: Dawnstar Citadel Plaza (晨星王都 · 中央广场, dedicated 19m kingdom.dio!)
// - Prologue: Border Town Outskirts (序章 · 边境苏醒)
// - Act I: Molten Forge Expedition (第一幕 · 熔核征讨 · 布拉姆起疑)

import { BACKGROUND, LIGHT_ONLY, SURFACE } from '../palette';
import type { DialogueLine } from '../story/StoryData';

export type ChapterId = 'hub' | 'prologue' | 'act1';

export interface BiomePalette {
  background: string;
  surface: readonly string[];
  lightOnly: readonly string[];
}

export interface ChapterConfig {
  id: ChapterId;
  code: string;
  name: string;
  subtitle: string;
  desc: string;
  isHub?: boolean;
  requiresPrologue?: boolean;
  bossName?: string;
  bossHp?: number;
  bossTempo?: number;
  palette: BiomePalette;
}

export const RUIN_PALETTE: BiomePalette = {
  background: BACKGROUND,
  surface: SURFACE,
  lightOnly: LIGHT_ONLY,
};

export const FORGE_PALETTE: BiomePalette = {
  background: '#12080a',
  surface: [
    '#1f1417', '#342024', '#4d3034', '#6b4444', '#91635c', '#bfa092',
    '#1a0c0e', '#361614', '#5c2318', '#8c361c',
    '#5e2010', '#b84418', '#f27c24',
    '#6e4214', '#c48422', '#ffcf4d',
    '#4a121c', '#961f2d', '#e8484e',
    '#2a2630', '#635e70', '#b0aab8',
    '#d6a070',
  ],
  lightOnly: ['#2e1218', '#521e1e'],
};

/** Dawnstar Citadel royal twilight indigo & warm gold palette. */
export const KINGDOM_PALETTE: BiomePalette = {
  background: '#0b1020',
  surface: SURFACE,
  lightOnly: ['#1e2a4d', '#33467a'],
};

export const CHAPTERS: Record<ChapterId, ChapterConfig> = {
  hub: {
    id: 'hub',
    code: 'DAWNSTAR CITADEL',
    name: '晨星王都 · 中央广场',
    subtitle: '王国主城 · 铁匠铺 / 演武场木桩 / 远征星门',
    desc: '晨星王国最宏伟的王都高地广场。西侧铁匠铺整备神装，东侧演武场随时攻击木桩试招，北侧王城拱门接取讨伐令出征。',
    isHub: true,
    palette: KINGDOM_PALETTE,
  },
  prologue: {
    id: 'prologue',
    code: 'PROLOGUE',
    name: '序章 · 边境苏醒',
    subtitle: 'Boss：遗迹守卫 · 觉醒碎星剑技',
    desc: '在边境小镇重伤失忆的你，为守护小镇迎战暴走的巨型遗迹守卫。本能挥出的失传剑技将为你叩开晨星王都的大门。',
    bossName: 'OBSIDIAN WARDEN · 遗迹守卫',
    bossHp: 1100,
    bossTempo: 1.0,
    palette: RUIN_PALETTE,
  },
  act1: {
    id: 'act1',
    code: 'ACT I',
    name: '第一幕 · 熔核征讨',
    subtitle: 'Boss：锻造之王 · 老将布拉姆起疑',
    desc: '晋升王国骑兵后的首次远征！与王国重斧老将布拉姆并肩迎战熔岩巨像——而他似乎认出了你早已遗忘的真正身份……',
    requiresPrologue: true,
    bossName: 'MOLTEN FORGE LORD · 锻造之王',
    bossHp: 1650,
    bossTempo: 1.12,
    palette: FORGE_PALETTE,
  },
};

export const HUB_LYRA_DIALOGUE: DialogueLine[] = [
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '这就是「晨星王都」的中央广场啊！比我们那个边境小镇气派太多了——西侧铁匠铺可以换装备，东侧演武场还有骑士团木桩可以随便试你的天雷和烈焰龙卷！',
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '站在广场中央看着北边的王城拱门，我有种很强的既视感……好像以前每天都在这里列队出征。',
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '王国军务部刚贴出了「第一幕 · 熔核征讨」的讨伐令，据说带队的是曾与传奇星辉骑士团并肩作战的老将布拉姆。整备好了就去北侧星门出征吧！',
  },
];

export const HUB_LYRA_AFTER_ACT1_DIALOGUE: DialogueLine[] = [
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '艾什，布拉姆刚才在铁匠铺旁偷偷告诉我，你的剑路和三年前失踪的王国最强「星辉骑士团团长」一模一样……',
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '星辉骑士团团长？如果我真是那个人，为什么王室档案里连我的名字都被抹掉了？',
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '答案一定在极北的霜庭，以及当年唯一活下来的副团长塞拉斯手里。先在王都演武场磨炼剑技，等霜庭航线开启我们立刻出发！',
  },
];

export const ACT1_INTRO_SCRIPT: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '第一幕 · 熔核征讨',
    side: 'center',
    text: '奉晨星王室之命，你以新晋王国骑兵的身份踏入熔岩裂谷。炽热战锤的轰鸣声中，一名银须重甲老将大步迎了上来……',
  },
  {
    speaker: 'bram',
    name: '布拉姆（王国重斧老将）',
    side: 'right',
    text: '哼，你就是边境小镇调上来的新兵艾什？……慢着，你刚刚握剑时左肩下沉半寸的起手式……不可能，那不是失传了吗？！',
    banner: 'NEW PARTY MEMBER · 王国重斧老将「布拉姆」加入队伍！',
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '老前辈，你认识这种剑法？',
  },
  {
    speaker: 'bram',
    name: '布拉姆',
    side: 'right',
    text: '……现在不是说这个的时候！前面那头“锻造之王”已经苏醒了。小子，让我亲眼看看你到底是不是我认识的那个人——上吧！',
  },
];

export const ACT1_VICTORY_SCRIPT: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '熔核裂谷 · 身世初现',
    side: 'center',
    text: '锻造之王轰然跪倒。布拉姆盯着你收剑时一气呵成的弧光，虎目微震，许久才长叹一声。',
  },
  {
    speaker: 'bram',
    name: '布拉姆',
    side: 'right',
    text: '不会错的……天底下只有一个人能把星辉龙卷斩得这么干脆。三年前碎星之夜失踪的王国最强「星辉骑士团团长」……你居然还活着！',
    banner: '获得传说防具「星辉团长重铠」· 传说护符「旧团誓约印记」',
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'left',
    text: '什么？！艾什竟然就是传说中的星辉骑士团团长？……布拉姆前辈，当年碎星之夜到底发生了什么？我们先回晨星王都从长计议！',
  },
];
