// Multi-chapter & Biome Palette Registry for SplatBlade:
// - Hub: Dawnstar Citadel Plaza (晨星王都 · 中央广场)
// - Prologue: Border Town Outskirts (序章 · 边境苏醒)
// - Act I: Molten Forge Expedition (第一幕 · 熔核征讨 · 布拉姆 3D 并肩)
// - Act II: Frost Sanctum Duel (第二幕 · 霜庭对峙 · 塞拉斯揭晓团长身世)
// - Finale: Void Clocktower (终章 · 虚空钟楼 · 四人全员出击 · 双结局)

import { BACKGROUND, LIGHT_ONLY, SURFACE } from '../palette';
import type { DialogueLine } from '../story/StoryData';

export type ChapterId = 'hub' | 'hub_market' | 'hub_observatory' | 'hub_vault' | 'hub_outpost' | 'wilderness' | 'prologue' | 'act1' | 'act2' | 'finale' | 'spire' | 'secret_shrine' | 'wilderness_cave' | 'rain_memorial';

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
  requiresAct1?: boolean;
  requiresAct2?: boolean;
  bossName?: string;
  bossModel?: 'boss' | 'silas';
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

export const FROST_PALETTE: BiomePalette = {
  background: '#08101c',
  surface: [
    '#141e2e', '#23334a', '#384f6e', '#557396', '#7fa1c4', '#b8d4ea',
    '#0e1726', '#1c2b40', '#2d4463', '#44658c',
    '#1f3b5c', '#3c73a8', '#7ac4f5',
    '#5c6980', '#96a8c4', '#e0f2ff',
    '#4a121c', '#961f2d', '#e8484e',
    '#262b38', '#5c667a', '#aeb8cc',
    '#d6a070',
  ],
  lightOnly: ['#142847', '#274c78'],
};

/** Finale: Void Clocktower palette (royal violet, astral obsidian & blazing starlight gold). */
export const VOID_PALETTE: BiomePalette = {
  background: '#0d0718',
  surface: [
    '#1b132b', '#2d1f47', '#45306b', '#634691', '#8a68ba', '#bfa5e3',
    '#140c21', '#26173d', '#3e2363', '#5c338f',
    '#3d1c6e', '#6f32b8', '#a85cf0',
    '#6e4c14', '#b88628', '#ffda66',
    '#4a121c', '#961f2d', '#e8484e',
    '#262336', '#595275', '#aba3c4',
    '#d6a070',
  ],
  lightOnly: ['#29134a', '#48227d'],
};

export const KINGDOM_PALETTE: BiomePalette = {
  background: '#0b1020',
  surface: SURFACE,
  lightOnly: ['#1e2a4d', '#33467a'],
};

export const WILDERNESS_PALETTE: BiomePalette = {
  background: '#0c1614',
  surface: SURFACE,
  lightOnly: ['#1b3328', '#30543a'],
};

export const CHAPTERS: Record<ChapterId, ChapterConfig> = {
  hub: {
    id: 'hub',
    code: 'DAWNSTAR CITADEL',
    name: '晨星王都 · 中央广场',
    subtitle: '王国主城 · 铁匠铺 / 演武场木桩 / 远征星门',
    desc: '晨星王国最宏伟的王都高地广场。西侧铁匠铺装配技能流派，东侧演武场随时打击木桩试招，北侧王城拱门接取讨伐令出征。',
    isHub: true,
    palette: KINGDOM_PALETTE,
  },
  hub_market: {
    id: 'hub_market',
    code: 'WEST MARKET',
    name: '晨星王都 · 商业与酒馆街',
    subtitle: '晨星酒馆 / 铁匠铺分坊 / 夜间暗巷',
    desc: '从中央广场的西街口进入。酒馆可供旅人休息，市集北侧通往暗巷。',
    isHub: true,
    palette: KINGDOM_PALETTE,
  },
  hub_observatory: {
    id: 'hub_observatory',
    code: 'STAR TERRACE',
    name: '晨星王都 · 观星露台与圣殿高地',
    subtitle: '观星台 / 晨星圣殿前庭',
    desc: '从中央广场的东北支路进入。天色暗下来后，可以从露台看见王都上空的星环。',
    isHub: true,
    palette: KINGDOM_PALETTE,
  },
  hub_vault: {
    id: 'hub_vault',
    code: 'ASTRAL VAULT',
    name: '王都地下 · 旧星核密库',
    subtitle: '远古星核祭坛 / 骑士团密档库 / 星尘宝藏',
    desc: '深埋于晨星王都地底的古代星核封印密库，陈列着三年前星辉骑士团封存的秘档与旋转星核残片仪。',
    isHub: true,
    palette: VOID_PALETTE,
  },
  hub_outpost: {
    id: 'hub_outpost',
    code: 'FROSTWIND OUTPOST',
    name: '北境 · 霜风瞭望哨所',
    subtitle: '雪松营地篝火烹饪 / 霜晶瞭望台 / 极北雪原',
    desc: '矗立在极北雪松岭上的王室前哨营地，可在此烹制篝火料理、补给行囊，并远眺霜寂星坛的冰原风雪。',
    isHub: true,
    palette: FROST_PALETTE,
  },
  prologue: {
    id: 'prologue',
    code: 'PROLOGUE',
    name: '序章 · 边境苏醒',
    subtitle: 'Boss：遗迹守卫 · 觉醒碎星剑技',
    desc: '在边境小镇重伤失忆的你，为守护小镇迎战暴走的巨型遗迹守卫。本能挥出的失传剑技将为你叩开晨星王都的大门。',
    bossName: 'OBSIDIAN WARDEN · 遗迹守卫',
    bossModel: 'boss',
    bossHp: 1100,
    bossTempo: 1.0,
    palette: RUIN_PALETTE,
  },
  act1: {
    id: 'act1',
    code: 'ACT I',
    name: '第一幕 · 熔核征讨',
    subtitle: 'Boss：锻造之王 · 布拉姆 3D 并肩作战',
    desc: '晋升王国骑兵后的首次远征！与重斧老将布拉姆、莱拉三人同屏迎战熔岩巨像——而他似乎认出了你早已遗忘的真正身份……',
    requiresPrologue: true,
    bossName: 'MOLTEN FORGE LORD · 锻造之王',
    bossModel: 'boss',
    bossHp: 1650,
    bossTempo: 1.1,
    palette: FORGE_PALETTE,
  },
  act2: {
    id: 'act2',
    code: 'ACT II',
    name: '第二幕 · 霜庭对峙',
    subtitle: 'Boss：霜刃副团长塞拉斯 · 揭晓团长身世',
    desc: '踏入极北冰封的霜寂星坛，昔日星辉骑士团副团长「塞拉斯」横剑拦路。只有以剑击溃他的试炼，才能唤醒三年前被抹去的真相！',
    requiresAct1: true,
    bossName: 'SILAS, FROSTBLADE · 霜刃塞拉斯',
    bossModel: 'silas',
    bossHp: 1900,
    bossTempo: 1.22,
    palette: FROST_PALETTE,
  },
  finale: {
    id: 'finale',
    code: 'FINALE',
    name: '终章 · 虚空钟楼',
    subtitle: '四人全员出击 · 终极 Boss：星核裁决者 · 双结局',
    desc: '艾什、莱拉、布拉姆、塞拉斯四人全员集结！直上云端虚空钟楼，击败议会唤醒的终极兵器「星核裁决者」，亲手决定晨星王国的未来！',
    requiresAct2: true,
    bossName: 'ASTRAL ARBITER · 星核裁决者',
    bossModel: 'boss',
    bossHp: 2450,
    bossTempo: 1.22,
    palette: VOID_PALETTE,
  },
  spire: {
    id: 'spire',
    code: 'ROGUELITE SPIRE',
    name: '无尽碎星塔 · 肉鸽爬塔',
    subtitle: '每层 3 选 1 星辉祝福 · 每 3 层迎战领主 Boss',
    desc: '自由编队进入无尽碎星高塔！每突破一层抽取 3 选 1 强力战棋祝福（雷鸣夹击/熔核双倍撞柱/2SP奥义），血量继承、无限挑战极限层数！',
    palette: VOID_PALETTE,
  },
  wilderness: {
    id: 'wilderness',
    code: 'BORDER WILDERNESS',
    name: '边境荒野 · 自由探索',
    subtitle: '明雷巡逻怪撞怪进战棋 · 3 座野外宝箱 · 营地篝火 · 隐秘洞窟',
    desc: '走出晨星王都南门后的 80m 广袤荒野古道！自由跑图搜寻传说宝箱、在旅人篝火休整、触发明雷战棋遭遇战，或探索东北山崖的隐秘洞窟！',
    isHub: true,
    palette: WILDERNESS_PALETTE,
  },
  secret_shrine: {
    id: 'secret_shrine',
    code: 'HIDDEN DUNGEON',
    name: '隐藏秘境 · 星辉双影试炼',
    subtitle: '高难双 Boss 战棋副本：遗迹守卫 × 霜刃塞拉斯',
    desc: '藏于晨星王都东南角星渊石碑后的古代试炼场！同时迎战「遗迹守卫」与「霜刃塞拉斯」双首领，通关掉落终极武器「双星陨落圣剑」！',
    bossName: 'TWIN ECHOES · 星辉双影',
    palette: VOID_PALETTE,
  },
  wilderness_cave: {
    id: 'wilderness_cave',
    code: 'SECRET CAVE',
    name: '荒野秘境 · 碎星古窟',
    subtitle: '高难战棋副本：古代守卫精锐群',
    desc: '藏在边境荒野东北山崖深处的远古星核洞窟，击败盘踞其中的精锐守卫军团！',
    bossName: 'ANCIENT CAVE GUARDIAN · 古窟领主',
    palette: FORGE_PALETTE,
  },
  rain_memorial: {
    id: 'rain_memorial',
    code: 'RAINWATCH ECHO',
    name: '雨夜纪念碑的回声',
    subtitle: '隐藏战棋试炼 · 击败守夜残影',
    desc: '阵雨浸透了旧石碑。被抹掉的名字重新排列，三年前最后一班守夜人列阵相迎。',
    palette: FROST_PALETTE,
  },
};

export const HUB_LYRA_DIALOGUE: DialogueLine[] = [
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '门口那张讨伐令，墨迹还湿。上面写着你应当认得去熔炉的路。',
    camera: { focus: 'lyra', distance: 15, pitchDeg: 22, yaw: 0.3, orbitSpeed: 0.06, mood: 'normal' },
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '我确实认得。昨天还找不到回营房的路，今天闭着眼却知道熔炉有几道门。',
    camera: { focus: 'portal', distance: 20, pitchDeg: 25, yaw: -0.2, orbitSpeed: 0.08, mood: 'flashback' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '那我们一起去。布拉姆在那里守了三年，也许他敢告诉你这段路上曾经站过谁。',
    camera: { focus: 'ash', distance: 16, pitchDeg: 23, yaw: 0.15, orbitSpeed: 0.06, mood: 'normal' },
  },
];

export const HUB_LYRA_AFTER_ACT1_DIALOGUE: DialogueLine[] = [
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '布拉姆跟我借了一张纸。他写下你的名字，又把纸撕得很细，说活着的人该自己签。',
    camera: { focus: 'lyra', distance: 14, pitchDeg: 20, yaw: 0.35, orbitSpeed: 0.06, mood: 'epic' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '军务部留着另一份旧名单。事故当晚，整条钟楼下街的撤离名字都被划掉了。',
    camera: { focus: 'fountain', distance: 22, pitchDeg: 28, yaw: -0.4, orbitSpeed: 0.09, mood: 'tense' },
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '塞拉斯当时守外门。他记得街上还有谁。艾什，你得让他说完，即便你听不下去。',
    camera: { focus: 'ash', distance: 14, pitchDeg: 21, yaw: -0.2, orbitSpeed: 0.06, mood: 'normal' },
  },
];

export const HUB_LYRA_AFTER_ACT2_DIALOGUE: DialogueLine[] = [
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '塞拉斯把证词留给我。布拉姆坐到天亮，只问我名字写全了没有。',
    camera: { focus: 'lyra', distance: 15, pitchDeg: 22, yaw: 0.28, orbitSpeed: 0.07, mood: 'epic' },
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '你刚才问我，要是那份封门令真是你签的呢。我该怎么回答你？',
    camera: { focus: 'portal', distance: 21, pitchDeg: 26, yaw: -0.15, orbitSpeed: 0.08, mood: 'tense' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '你自己会在钟楼回答。今晚我会把你说的也一字不漏地记下来。',
    camera: { focus: 'ash', distance: 14, pitchDeg: 20, yaw: 0.12, orbitSpeed: 0.06, mood: 'epic' },
  },
];

export const HUB_LYRA_POST_FINALE_DIALOGUE: DialogueLine[] = [
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '今天有家人来抄纪念碑上的名字。抄完了，他们请我顺手把他们的名字也记在纸上。',
    camera: { focus: 'fountain', distance: 24, pitchDeg: 28, yaw: 0.4, orbitSpeed: 0.1, mood: 'epic' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '我把你在钟楼说的话抄了好几份。最薄的那份给你。想不起来的时候，自己读。',
    camera: { focus: 'lyra', distance: 15, pitchDeg: 22, yaw: -0.25, orbitSpeed: 0.06, mood: 'normal' },
  },
];

export const HUB_BRAM_FORGE_SIDEQUEST: DialogueLine[] = [
  {
    speaker: 'bram',
    name: '布拉姆（王室铁匠铺）',
    side: 'right',
    text: '把门关上，团长。我怕炉火太旺，有些东西经不起再烧一回。',
    camera: { focus: 'bram', distance: 14, pitchDeg: 21, yaw: -0.4, orbitSpeed: 0.07, mood: 'normal' },
  },
  {
    speaker: 'narrator',
    name: '王室铁匠铺 · 炉火往事',
    side: 'center',
    text: '铁匣里的断剑只剩剑锷和一截短刃。布拉姆用粗布把它托到炉沿，手指避开那枚旧印。',
    hold: 0.7,
    cues: [
      { at: 0.32, kind: 'sound', sound: 'strike' },
    ],
    camera: { focus: 'smithy', distance: 15, pitchDeg: 22, yaw: -0.3, fov: 27, lift: 0.25, orbitSpeed: 0, mood: 'tense' },
  },
  {
    speaker: 'bram',
    name: '布拉姆',
    side: 'right',
    text: '三年前我替议会烧你们的剑。我碰到你那把的时候，剑锷里夹着半张纸，上面是封南门的命令。',
    camera: { focus: 'bram', distance: 13, pitchDeg: 19, yaw: -0.25, orbitSpeed: 0.05, mood: 'flashback' },
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '落款是我？布拉姆，你抬头看着我说。',
    hold: 0.7,
    cues: [
      { kind: 'face', actor: 'ash', target: 'bram' },
      { at: 0.13, kind: 'step', actor: 'ash', toward: 'bram', meters: 0.55, duration: 0.55 },
    ],
    camera: { focus: 'ash', distance: 12, pitchDeg: 17, yaw: -0.4, fov: 23, lift: 0.18, orbitSpeed: 0, mood: 'normal' },
  },
  {
    speaker: 'bram',
    name: '布拉姆',
    side: 'right',
    text: '那是你的印。我藏下这半张纸，也藏着我自己动手关了门这件事。你带走剑锷吧，纸得留着给活人看。',
    hold: 0.85,
    cues: [
      { at: 0.25, kind: 'face', actor: 'bram', target: 'ash' },
      { at: 0.38, kind: 'pose', actor: 'bram', pose: 'react' },
    ],
    banner: '王都支线完成 · 获得传说饰品「熔炉誓约护符」（+65HP +16攻 +12%减伤）',
    camera: { focus: 'bram', distance: 13, pitchDeg: 20, yaw: 0.3, fov: 28, lift: 0.18, orbitSpeed: 0, mood: 'normal' },
  },
];

export const HUB_BRAM_DIALOGUE: DialogueLine[] = [
  {
    speaker: 'bram',
    name: '布拉姆（王室铁匠铺旁）',
    side: 'right',
    text: '我年轻时替人关门，年纪大了替人守门。那些站在门外的人，我时常还看得见。',
    camera: { focus: 'bram', distance: 14, pitchDeg: 21, yaw: -0.35, orbitSpeed: 0.06, mood: 'normal' },
  },
  {
    speaker: 'bram',
    name: '布拉姆',
    side: 'right',
    text: '团长，要带人回钟楼的话，先把撤下来的路想好。你开口，我留在最后。',
    camera: { focus: 'ash', distance: 15, pitchDeg: 22, yaw: 0.25, orbitSpeed: 0.06, mood: 'normal' },
  },
];

export const HUB_SILAS_DIALOGUE: DialogueLine[] = [
  {
    speaker: 'silas',
    name: '塞拉斯（演武场北侧）',
    side: 'right',
    text: '有位抄证词的书记叫我把第四下钟声划掉。他说少写一笔，我就能活得久一点。',
    camera: { focus: 'silas', distance: 14, pitchDeg: 21, yaw: 0.35, orbitSpeed: 0.06, mood: 'tense' },
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '你把那个名字留给我。等钟楼的门开了，我有几句话要当面说。',
    camera: { focus: 'ash', distance: 13, pitchDeg: 19, yaw: -0.3, orbitSpeed: 0.05, mood: 'normal' },
  },
  {
    speaker: 'silas',
    name: '塞拉斯',
    side: 'right',
    text: '好。我曾经想塞一张证词给每个守城人。现在我只求你们别让布拉姆一个人去开门。',
    camera: { focus: 'dummy', distance: 19, pitchDeg: 24, yaw: 0.15, orbitSpeed: 0.08, mood: 'epic' },
  },
];

export const HUB_SILAS_POST_FINALE_DIALOGUE: DialogueLine[] = [
  {
    speaker: 'silas',
    name: '塞拉斯（演武场北侧）',
    side: 'right',
    text: '今天第三遍钟响之后，钟楼停了很久。下面的人都站着等。我才发现，他们也曾听过第四遍。',
    camera: { focus: 'silas', distance: 14.5, pitchDeg: 21, yaw: 0.3, orbitSpeed: 0.07, mood: 'epic' },
  },
];

export const ACT1_INTRO_SCRIPT: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '第一幕 · 熔核征讨',
    side: 'center',
    text: '讨伐令把熔炉写成废址。走到裂谷底下，艾什却听见炉中有人用钳子三敲一停——那是旧星辉骑士团的求救节拍。',
    camera: { focus: [0, 1.5, 0], distance: 34, pitchDeg: 32, yaw: -0.45, orbitSpeed: 0.12, mood: 'tense' },
  },
  {
    speaker: 'kael',
    name: '凯尔（苍风游侠 · 先遣斥候）',
    side: 'right',
    text: '前面三百步的铁闸被人从外头焊死了。风里全是活人的烟火气，议会那纸「空炉清剿令」根本没打算让人活着走出来。',
    camera: { focus: 'ash', distance: 16, pitchDeg: 23, yaw: -0.25, orbitSpeed: 0.06, mood: 'tense' },
  },
  {
    speaker: 'bram',
    name: '布拉姆（王国重斧老将）',
    side: 'right',
    text: '别动左肩，剑尖压低一点……等一等。这个护身起手式是谁教你的？三年前这世上只有一个人这么握大剑。',
    hold: 0.8,
    cues: [
      { kind: 'face', actor: 'bram', target: 'ash' },
      { at: 0.13, kind: 'step', actor: 'bram', toward: 'ash', meters: 0.7, duration: 0.58 },
    ],
    camera: { focus: 'bram', distance: 14, pitchDeg: 21, yaw: 0.3, fov: 26, lift: 0.2, orbitSpeed: 0, mood: 'normal' },
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '没人教我。我光是闻见炉油，就知道哪块地砖下面有暗闩，也知道炉后那条排水道能容四个人并排撤退。',
    hold: 0.7,
    cues: [
      { at: 0.2, kind: 'pose', actor: 'ash', pose: 'draw' },
    ],
    banner: 'NEW PARTY MEMBER · 重斧老将「布拉姆」加入战斗（远征小队集结！）',
    camera: { focus: 'ash', distance: 12, pitchDeg: 18, yaw: -0.3, fov: 23, lift: 0.3, orbitSpeed: 0, mood: 'normal' },
  },
  {
    speaker: 'narrator',
    name: '熔岩震怒',
    side: 'center',
    text: '炉门从内撞开。锻造之王拖着熔铁巨锤踏过炉口，曾经悬挂星辉军旗的铁架在炽热气浪中一寸寸折断。',
    hold: 0.75,
    cues: [
      { kind: 'sound', sound: 'rumble' },
      { at: 0.26, kind: 'flash', intensity: 0.32 },
    ],
    camera: { focus: 'boss', distance: 19, pitchDeg: 18, yaw: 0.3, fov: 34, lift: 0.5, orbitSpeed: 0, mood: 'tense' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '布拉姆，把他往熔岩裂隙带！凯尔去高处架箭封锁外围，右侧还有活着的炉工，我去把他们拖出来！',
    hold: 0.63,
    cues: [
      { at: 0.22, kind: 'pose', actor: 'lyra', pose: 'cast' },
    ],
    camera: { focus: 'lyra', distance: 14, pitchDeg: 22, yaw: -0.2, fov: 27, lift: 0.18, orbitSpeed: 0, mood: 'normal' },
  },
  {
    speaker: 'bram',
    name: '布拉姆',
    side: 'right',
    text: '哈哈哈，好！艾什，替我留着那扇门——就像三年前那样，老子断后，一个都不许落下！',
    hold: 0.8,
    cues: [
      { kind: 'face', actor: 'bram', target: 'boss' },
      { at: 0.18, kind: 'step', actor: 'bram', toward: 'boss', meters: 0.85, duration: 0.58 },
      { kind: 'music', theme: 'battle' },
    ],
    camera: { focus: 'bram', distance: 14, pitchDeg: 20, yaw: 0.18, fov: 30, lift: 0.18, orbitSpeed: 0, mood: 'normal' },
  },
];

export const ACT1_VICTORY_SCRIPT: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '熔核裂谷 · 身世初现',
    side: 'center',
    text: '锻造之王的膝甲撞进火星。艾什把剑平放下来，等最后一个炉工越过门槛。',
    camera: { focus: 'boss', distance: 24, pitchDeg: 26, yaw: 0.35, orbitSpeed: 0.1, mood: 'epic' },
  },
  {
    speaker: 'bram',
    name: '布拉姆',
    side: 'right',
    text: '收剑回锋，停三步。你曾经等全团从火里出来，也是这样数。',
    hold: 0.68,
    cues: [
      { kind: 'face', actor: 'bram', target: 'ash' },
      { kind: 'music', theme: 'none' },
    ],
    camera: { focus: 'bram', distance: 14, pitchDeg: 20, yaw: 0.25, fov: 27, lift: 0.2, orbitSpeed: 0, mood: 'normal' },
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '你一直叫我团长。我不记得你们的名字，怎么敢应？',
    hold: 0.72,
    cues: [
      { kind: 'step', actor: 'ash', toward: 'bram', meters: -0.55, duration: 0.55 },
      { at: 0.22, kind: 'pose', actor: 'ash', pose: 'react' },
    ],
    camera: { focus: 'ash', distance: 12, pitchDeg: 17, yaw: -0.24, fov: 23, lift: 0.2, orbitSpeed: 0, mood: 'normal' },
  },
  {
    speaker: 'bram',
    name: '布拉姆',
    side: 'right',
    text: '他们已经把你的名字从碑上刮了。我叫一声，总得有人愿意听。',
    camera: { focus: [0, 1.2, 0], distance: 20, pitchDeg: 25, yaw: 0.4, orbitSpeed: 0.09, mood: 'epic' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'left',
    text: '我们找到一段重铸过的锁链，拉得动钟楼下街的门闩。布拉姆，你以前碰过它？',
    camera: { focus: 'ash', distance: 16, pitchDeg: 22, yaw: -0.2, orbitSpeed: 0.06, mood: 'normal' },
  },
  {
    speaker: 'bram',
    name: '布拉姆',
    side: 'right',
    text: '碰过。我把该说的话压了三年。去霜庭找塞拉斯以前，到炉边来。我有件东西要还。',
    banner: '解锁「第二幕 · 霜庭对峙」· 获得「星辉团长重铠」与「旧团誓约印记」',
    camera: { focus: 'ash', distance: 22, pitchDeg: 28, yaw: 0, orbitSpeed: 0.08, mood: 'epic' },
  },
];

export const ACT2_INTRO_SCRIPT: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '第二幕 · 霜庭对峙',
    side: 'center',
    text: '霜庭埋了半截蓝旗。塞拉斯站在寒风里，等布拉姆把重锤搁在雪地上，才让众人走过断阶。',
    hold: 0.72,
    cues: [
      { kind: 'music', theme: 'none' },
      { kind: 'face', actor: 'silas', target: 'ash' },
    ],
    camera: { focus: 'silas', distance: 19, pitchDeg: 22, yaw: 0.32, fov: 32, lift: 0, orbitSpeed: 0, mood: 'tense' },
  },
  {
    speaker: 'narrator',
    name: '霜雪孤影',
    side: 'center',
    text: '他拔剑时，霜刃越过布拉姆，只在艾什胸口那枚新铸的王室扣上停了一停。',
    hold: 0.75,
    cues: [
      { kind: 'pose', actor: 'silas', pose: 'draw' },
      { at: 0.26, kind: 'sound', sound: 'strike' },
    ],
    camera: { focus: 'silas', distance: 12, pitchDeg: 18, yaw: 0.28, fov: 24, lift: 0.4, orbitSpeed: 0, mood: 'tense' },
  },
  {
    speaker: 'silas',
    name: '塞拉斯（霜刃副团长）',
    side: 'right',
    text: '那晚南门底下有四十七个人。我听见你让人下闩，转眼你就满手是血。如今换了身王室新甲，就忘了自己姓什么了？',
    camera: { focus: 'boss', distance: 15, pitchDeg: 20, yaw: 0.25, orbitSpeed: 0.05, mood: 'flashback' },
  },
  {
    speaker: 'sera',
    name: '塞拉（晨星圣骑士 · 王城护卫长）',
    side: 'left',
    text: '副团长，且慢动剑！我从王城守备司翻出了当晚的交接簿——南门的外闩不是从内落锁的，而是被议会禁卫提前灌了铅。',
    camera: { focus: 'ash', distance: 15, pitchDeg: 21, yaw: -0.22, orbitSpeed: 0.05, mood: 'tense' },
  },
  {
    speaker: 'bram',
    name: '布拉姆',
    side: 'left',
    text: '炉子烧了三夜。你躲在北境霜雪里守着旧恨，真觉得一个人拿剑把真相封在冰里，那些人就能活到天亮？',
    hold: 0.72,
    cues: [
      { kind: 'face', actor: 'bram', target: 'silas' },
      { at: 0.15, kind: 'step', actor: 'bram', toward: 'silas', meters: 0.65, duration: 0.52 },
    ],
    camera: { focus: 'bram', distance: 12, pitchDeg: 20, yaw: -0.28, fov: 26, lift: 0.26, orbitSpeed: 0, mood: 'normal' },
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '你们讲的是同一个人，而我只剩这只握剑的手还认得他。塞拉斯，走近些——用你的霜刃把那天斩回来给我看。',
    hold: 0.95,
    cues: [
      { kind: 'face', actor: 'ash', target: 'silas' },
      { at: 0.1, kind: 'step', actor: 'ash', toward: 'silas', meters: 1.1, duration: 0.68 },
      { at: 0.52, kind: 'pose', actor: 'ash', pose: 'draw' },
    ],
    camera: { focus: 'ash', distance: 12, pitchDeg: 16, yaw: -0.32, fov: 23, lift: 0.25, orbitSpeed: 0, mood: 'tense' },
  },
  {
    speaker: 'silas',
    name: '塞拉斯',
    side: 'right',
    text: '好！那晚你叫我撤，我没照做。今天如果你还能接住我的霜星三式，我就亲手把那份真证词交还给你，团长！',
    hold: 0.68,
    cues: [
      { kind: 'face', actor: 'silas', target: 'ash' },
      { at: 0.25, kind: 'pose', actor: 'silas', pose: 'attack' },
      { kind: 'music', theme: 'battle' },
    ],
    camera: { focus: 'silas', distance: 13, pitchDeg: 18, yaw: 0.26, fov: 27, lift: 0.25, orbitSpeed: 0, mood: 'tense' },
  },
];

export const ACT2_VICTORY_SCRIPT: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '霜寂星坛 · 风雪停了一刻',
    side: 'center',
    text: '剑落在雪里。塞拉斯双手空空，却等到艾什也把剑放低，才肯挪开目光。',
    hold: 0.8,
    cues: [
      { kind: 'music', theme: 'none' },
      { kind: 'face', actor: 'silas', target: 'ash' },
    ],
    camera: { focus: 'silas', distance: 14, pitchDeg: 18, yaw: 0.36, fov: 28, lift: 0.3, orbitSpeed: 0, mood: 'normal' },
  },
  {
    speaker: 'silas',
    name: '塞拉斯',
    side: 'right',
    text: '我逼你退到台阶边，你还是下意识地拽了我一下。那晚也是这样。',
    camera: { focus: 'ash', distance: 14, pitchDeg: 20, yaw: -0.3, orbitSpeed: 0.06, mood: 'normal' },
  },
  {
    speaker: 'narrator',
    name: '纸里的旧印',
    side: 'center',
    text: '霜封的纹章里夹着一张复写纸。艾什两指贴上旧印时，钟楼火光里只剩他抬起的左手。',
    hold: 1.0,
    cues: [
      { at: 0.18, kind: 'sound', sound: 'chime' },
      { at: 0.45, kind: 'flash', intensity: 0.55 },
      { at: 0.48, kind: 'pose', actor: 'ash', pose: 'react' },
    ],
    camera: { focus: 'ash', distance: 11.5, pitchDeg: 17, yaw: -0.32, fov: 22, lift: 0.28, orbitSpeed: 0, mood: 'flashback' },
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '我签了先封门的令，议会说就试一刻钟。第三响过后钟已经坠了。第四下是锁死的绞盘在响。我只能砍断星环的链。',
    hold: 0.82,
    cues: [
      { kind: 'step', actor: 'ash', toward: 'silas', meters: -0.5, duration: 0.55 },
    ],
    camera: { focus: 'ash', distance: 12, pitchDeg: 18, yaw: -0.3, fov: 24, lift: 0.24, orbitSpeed: 0, mood: 'tense' },
  },
  {
    speaker: 'silas',
    name: '塞拉斯',
    side: 'right',
    text: '复写纸后面还有一张。上头写着「延命」，下头列的是议员的名字。南门底下的人，我用自己的手抄了一份。',
    hold: 0.79,
    cues: [
      { kind: 'face', actor: 'silas', target: 'ash' },
      { at: 0.23, kind: 'step', actor: 'silas', toward: 'ash', meters: 0.62, duration: 0.6 },
    ],
    banner: '解锁「终章 · 虚空钟楼」· 塞拉斯归队（四人全员集结！）',
    camera: { focus: 'silas', distance: 13, pitchDeg: 21, yaw: 0.26, fov: 28, lift: 0.23, orbitSpeed: 0, mood: 'normal' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'left',
    text: '议会把同一张命令送到了今晚的钟楼。我们把两张纸都带回去。我来记名字。布拉姆，南门交给你。我们在钟楼下会合。',
    camera: { focus: [0, 1.0, 0], distance: 26, pitchDeg: 30, yaw: 0, orbitSpeed: 0.08, mood: 'epic' },
  },
];

export const FINALE_INTRO_SCRIPT: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '终章 · 虚空钟楼',
    side: 'center',
    text: '钟楼的门又上了闩。可这一次，街上有人喊名字，活着的人便从一扇扇窗里应声——三年前沉寂的王都终于醒了。',
    hold: 0.72,
    cues: [
      { kind: 'music', theme: 'none' },
      { at: 0.2, kind: 'sound', sound: 'chime' },
    ],
    camera: { focus: [0, 1.8, 0], distance: 38, pitchDeg: 34, yaw: -0.5, orbitSpeed: 0.14, mood: 'epic' },
  },
  {
    speaker: 'narrator',
    name: '星核裁决者苏醒',
    side: 'center',
    text: '星环下悬着四根新铸的链。星核裁决者扯断第一根，整座钟楼在紫金风暴中向南倾斜。',
    hold: 0.76,
    cues: [
      { kind: 'sound', sound: 'rumble' },
      { at: 0.35, kind: 'flash', intensity: 0.38 },
    ],
    camera: { focus: 'boss', distance: 22, pitchDeg: 20, yaw: 0.32, fov: 33, lift: 0.65, orbitSpeed: 0, mood: 'tense' },
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '我当年落过印。今晚我会留到最后，等下街最后一家人走出阴影，再斩断最后那根锁链。',
    hold: 0.75,
    cues: [
      { kind: 'face', actor: 'ash', target: 'boss' },
      { at: 0.28, kind: 'pose', actor: 'ash', pose: 'draw' },
    ],
    camera: { focus: 'ash', distance: 12.5, pitchDeg: 17, yaw: -0.24, fov: 25, lift: 0.32, orbitSpeed: 0, mood: 'normal' },
  },
  {
    speaker: 'silas',
    name: '塞拉斯',
    side: 'right',
    text: '真证词我散给全城了，每户一份。议会里谁想拦，就让他到钟楼底下当着全城的面念名字。',
    hold: 0.62,
    cues: [
      { kind: 'face', actor: 'silas', target: 'bram' },
    ],
    camera: { focus: 'silas', distance: 13, pitchDeg: 18, yaw: 0.28, fov: 28, lift: 0.26, orbitSpeed: 0, mood: 'normal' },
  },
  {
    speaker: 'sera',
    name: '塞拉（晨星圣骑士）',
    side: 'left',
    text: '下街撤离阵线已由圣盾守住，凯尔也占住了钟楼尖顶的制高点！这一战，整个星辉骑士团六人齐聚！',
    camera: { focus: 'bram', distance: 15, pitchDeg: 22, yaw: -0.2, orbitSpeed: 0.06, mood: 'epic' },
  },
  {
    speaker: 'kael',
    name: '凯尔（苍风游侠）',
    side: 'right',
    text: '高空风向正好，我的苍风箭随时补刀。团长，放手去砍吧——今晚不会再有任何人被丢在黑暗里！',
    camera: { focus: 'ash', distance: 16, pitchDeg: 23, yaw: 0.22, orbitSpeed: 0.06, mood: 'epic' },
  },
  {
    speaker: 'bram',
    name: '布拉姆',
    side: 'left',
    text: '南门我已经把闩整个拆了！塞拉斯，跟我并肩顶上去，让这铁疙瘩听见城里人的脚步声！',
    hold: 0.8,
    cues: [
      { kind: 'face', actor: 'bram', target: 'silas' },
      { at: 0.1, kind: 'step', actor: 'bram', toward: 'silas', meters: 0.8, duration: 0.66 },
    ],
    banner: 'FULL PARTY DEPLOYED · 星辉骑士团六人全员集结！',
    camera: { focus: 'bram', distance: 14, pitchDeg: 20, yaw: -0.26, fov: 29, lift: 0.25, orbitSpeed: 0, mood: 'normal' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '三响之后，我把星环从钟架上拉开。艾什，抬头看——这一次，我们所有人都在你身旁。',
    hold: 0.64,
    cues: [
      { at: 0.14, kind: 'pose', actor: 'lyra', pose: 'cast' },
      { kind: 'music', theme: 'battle' },
    ],
    camera: { focus: 'lyra', distance: 16, pitchDeg: 24, yaw: 0.2, fov: 30, lift: 0.32, orbitSpeed: 0, mood: 'epic' },
  },
];

export const FINALE_VICTORY_SCRIPT: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '虚空钟楼 · 星环终焉',
    side: 'center',
    text: '裁决者的手还攥着一截钟链。盔甲散落后，钟楼终于静下来。下街的回音里，有人喊最后一家也过去了。',
    hold: 0.7,
    cues: [
      { kind: 'music', theme: 'none' },
      { kind: 'sound', sound: 'rumble' },
    ],
    camera: { focus: 'boss', distance: 20, pitchDeg: 24, yaw: 0.28, fov: 32, lift: 0.45, orbitSpeed: 0, mood: 'normal' },
  },
  {
    speaker: 'narrator',
    name: '原初星环的抉择',
    side: 'center',
    text: '星环落在艾什面前，里面犹有一条完整的街。灯火照着玻璃，风一过却听不见一点人声。',
    hold: 0.72,
    cues: [
      { at: 0.28, kind: 'sound', sound: 'chime' },
    ],
    camera: { focus: 'ash', distance: 12, pitchDeg: 17, yaw: -0.24, fov: 24, lift: 0.35, orbitSpeed: 0, mood: 'tense' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '保存星环，我们能接回城里的灯。斩开它，城里以后得自己生火。艾什，等街上的人都听得见，再告诉我你选什么。',
    hold: 0.65,
    cues: [
      { kind: 'face', actor: 'lyra', target: 'ash' },
    ],
    camera: { focus: 'lyra', distance: 14, pitchDeg: 20, yaw: 0.25, fov: 27, lift: 0.26, orbitSpeed: 0, mood: 'normal' },
    choices: [
      {
        label: '留下星环，把守灯的权力交给城里的人',
        sub: '获得终极圣印「晨星王冠圣印」（+120HP +20攻击 25%减伤 闪避回血）',
        rewardItemId: 'dawnstar_crown',
        choiceTag: 'crown',
        followUp: [
          {
            speaker: 'narrator',
            name: '晨星重光',
            side: 'center',
            text: '星环收进剑锷。一盏灯先在下街亮起，紧跟着亮的是纪念碑旁的那盏。',
            hold: 0.85,
            cues: [
              { at: 0.3, kind: 'flash', intensity: 0.45 },
              { at: 0.38, kind: 'sound', sound: 'chime' },
              { kind: 'music', theme: 'victory' },
            ],
            camera: { focus: 'ash', distance: 14, pitchDeg: 20, yaw: -0.31, fov: 28, lift: 0.3, orbitSpeed: 0, mood: 'epic' },
          },
          {
            speaker: 'bram',
            name: '布拉姆',
            side: 'left',
            text: '把守灯的人一户户写上去。谁想叫他们关门，就得来广场亲口说。',
            banner: 'TRUE ENDING A · 晨星重光（通关达成！）',
            camera: { focus: 'ash', distance: 15, pitchDeg: 22, yaw: -0.25, orbitSpeed: 0.08, mood: 'epic' },
          },
          {
            speaker: 'lyra',
            name: '莱拉',
            side: 'right',
            text: '我给你留了一行。你签名以前，把上面每一个名字都读一遍。',
            camera: { focus: [0, 1.0, 0], distance: 26, pitchDeg: 28, yaw: 0, orbitSpeed: 0.1, mood: 'epic' },
          },
        ],
      },
      {
        label: '斩开星环，让每户人家自己点灯',
        sub: '获得终极神剑「虚空终焉之刃」（+30攻击 +30%暴击 -20%冷却 紫金剑气）',
        rewardItemId: 'void_end_blade',
        choiceTag: 'shatter',
        followUp: [
          {
            speaker: 'narrator',
            name: '碎星黎明',
            side: 'center',
            text: '星环被斩开以后，两侧屋里黑了一会儿。一双手推开窗，点起自己的油灯。',
            hold: 0.87,
            cues: [
              { kind: 'pose', actor: 'ash', pose: 'attack' },
              { at: 0.31, kind: 'sound', sound: 'strike' },
              { at: 0.38, kind: 'flash', intensity: 0.59 },
              { kind: 'music', theme: 'victory' },
            ],
            camera: { focus: 'ash', distance: 14, pitchDeg: 20, yaw: 0.32, fov: 28, lift: 0.32, orbitSpeed: 0, mood: 'epic' },
          },
          {
            speaker: 'silas',
            name: '塞拉斯',
            side: 'right',
            text: '这把剑我收起来了。谁要问那晚少了什么，就让他来找我。',
            hold: 0.64,
            cues: [
              { kind: 'face', actor: 'silas', target: 'ash' },
              { at: 0.3, kind: 'pose', actor: 'silas', pose: 'idle' },
            ],
            banner: 'TRUE ENDING B · 碎星黎明（通关达成！）',
            camera: { focus: 'silas', distance: 13, pitchDeg: 19, yaw: 0.26, fov: 26, lift: 0.3, orbitSpeed: 0, mood: 'normal' },
          },
          {
            speaker: 'ash',
            name: '艾什',
            side: 'left',
            text: '等天亮，我们把碑上的空位补齐。最后那一个，我签在下面。',
            camera: { focus: [0, 1.0, 0], distance: 25, pitchDeg: 26, yaw: 0, orbitSpeed: 0.1, mood: 'epic' },
          },
        ],
      },
    ],
  },
];

export const HUB_MEMORIAL_FLASHBACK: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '晨星王都 · 骑士团阵亡纪念碑',
    side: 'center',
    text: '艾什的手在白色凿痕前停住。他听见石面下传来第三下钟声，紧跟着是铁闩砸落的闷响。',
    hold: 1.1,
    cues: [
      { kind: 'music', theme: 'none' },
      { at: 0.2, kind: 'sound', sound: 'bell' },
      { at: 0.42, kind: 'flash', intensity: 0.5 },
    ],
    camera: { focus: 'memorial', distance: 12, pitchDeg: 22, yaw: 1.42, fov: 23, lift: 0.38, orbitSpeed: 0, mood: 'flashback' },
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '别关门。下面还有人……那句话是我说的吗？',
    hold: 0.76,
    cues: [
      { kind: 'pose', actor: 'ash', pose: 'react' },
      { at: 0.18, kind: 'step', actor: 'ash', toward: 'lyra', meters: -0.65, duration: 0.55 },
    ],
    camera: { focus: 'ash', distance: 12, pitchDeg: 18, yaw: -0.33, fov: 25, lift: 0.18, orbitSpeed: 0, mood: 'flashback' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '看着我，艾什。你摸到的是戒指。碑上的字已经被人凿掉了。',
    hold: 0.6,
    cues: [
      { kind: 'face', actor: 'lyra', target: 'ash' },
      { at: 0.23, kind: 'pose', actor: 'lyra', pose: 'cast' },
    ],
    camera: { focus: 'lyra', distance: 14, pitchDeg: 20, yaw: 0.24, fov: 29, lift: 0.2, orbitSpeed: 0, mood: 'normal' },
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '戒内还刻着一句话。「日出前，最后一人过门。」他们连这句也想凿掉。',
    hold: 0.65,
    cues: [
      { kind: 'face', actor: 'ash', target: 'lyra' },
      { kind: 'music', theme: 'kingdom' },
    ],
    banner: '发现王都隐藏回忆！获得传说饰品「星辉旧誓戒」（+55HP +14攻 +14%暴击）',
    camera: { focus: 'ash', distance: 12, pitchDeg: 19, yaw: -0.3, fov: 23, lift: 0.3, orbitSpeed: 0, mood: 'normal' },
  },
];

export const HUB_SECRET_MONOLITH_DISCOVER: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '王都东南角 · 隐秘星渊裂隙石碑',
    side: 'center',
    text: '隐藏在王都城墙阴影下的古老石碑突然泛起刺目紫金裂光，空间被撕开一道通往古代试炼秘境的星渊裂隙！',
    camera: { focus: 'shrine', distance: 15, pitchDeg: 22, yaw: -0.4, orbitSpeed: 0.1, shake: 0.4, mood: 'tense' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '这是王室秘卷里记载的「星辉双影试炼」！古代骑士团长曾在此同时迎战“遗迹守卫”与“霜刃幻影”两位首领级强敌！',
    camera: { focus: 'lyra', distance: 15, pitchDeg: 22, yaw: 0.3, orbitSpeed: 0.07, mood: 'epic' },
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '双首领同场试炼……正好拿它来磨砺我们的战棋配合。走吧，踏进去看看！',
    banner: 'HIDDEN DUNGEON UNLOCKED · 解锁隐藏秘境「星辉双影试炼」！',
    camera: { focus: 'shrine', distance: 18, pitchDeg: 25, yaw: 0.15, orbitSpeed: 0.08, mood: 'epic' },
  },
];

export const SECRET_SHRINE_VICTORY_SCRIPT: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '隐藏秘境 · 双影试炼突破',
    side: 'center',
    text: '遗迹守卫与霜刃幻影在合击星光下同时化作星尘消散，祭坛中央缓缓降下一柄流转极光星焰的传世神剑。',
    camera: { focus: 'boss', distance: 22, pitchDeg: 25, yaw: 0.35, orbitSpeed: 0.11, mood: 'epic' },
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '双首领的夹击也不过如此……这柄「双星陨落圣剑」，就由星辉骑士团收下了！',
    banner: '隐藏秘境通关！获得终极传说武器「双星陨落圣剑」（+36攻 +32%暴击）',
    camera: { focus: 'ash', distance: 14, pitchDeg: 20, yaw: -0.25, orbitSpeed: 0.07, mood: 'epic' },
  },
];

export const WILDERNESS_CAMP_DIALOGUE: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '边境荒野 · 旅人篝火夜话',
    side: 'center',
    text: '风从湿透的松柴里掏出一点火声。莱拉把水壶挪到艾什两手之间。',
    hold: 0.7,
    cues: [
      { kind: 'music', theme: 'none' },
    ],
    camera: { focus: 'camp', distance: 13, pitchDeg: 24, yaw: -0.44, fov: 27, lift: 0.25, orbitSpeed: 0, mood: 'normal' },
  },
  {
    speaker: 'lyra',
    name: '莱拉（旅人营地篝火）',
    side: 'right',
    text: '我把你送回去那晚，你一直叫人去南门。我以为你在做梦，后来才知道王都那天也有一扇南门没按时开。',
    hold: 0.65,
    cues: [
      { kind: 'face', actor: 'ash', target: 'lyra' },
      { at: 0.18, kind: 'face', actor: 'lyra', target: 'ash' },
    ],
    camera: { focus: 'lyra', distance: 12, pitchDeg: 21, yaw: 0.26, fov: 24, lift: 0.16, orbitSpeed: 0, mood: 'normal' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '如果他们当时听见的是我的声音呢？……再坐一会儿。等我把这个问题说完。',
    hold: 0.85,
    cues: [
      { at: 0.2, kind: 'pose', actor: 'ash', pose: 'react' },
    ],
    banner: 'CAMP REST · 全队生命与状态已完全恢复！',
    camera: { focus: 'ash', distance: 12, pitchDeg: 19, yaw: -0.3, fov: 23, lift: 0.18, orbitSpeed: 0, mood: 'normal' },
  },
];

/** Auto-triggers the FIRST time Ash steps into the Central Shattered-Star Ruin Plaza in Border Wilderness! */
export const WILDERNESS_RUINS_RESONANCE: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '边境荒野 · 碎星古遗迹共鸣',
    side: 'center',
    text: '残晶在圈里亮到第三枚。第四枚还没亮，断柱上的影子已经朝钟楼倒了回去。',
    hold: 0.95,
    cues: [
      { kind: 'music', theme: 'none' },
      { at: 0.18, kind: 'sound', sound: 'chime' },
      { at: 0.44, kind: 'flash', intensity: 0.42 },
    ],
    camera: { focus: 'ruins', distance: 17, pitchDeg: 23, yaw: 0.28, fov: 30, lift: 0.34, orbitSpeed: 0, mood: 'flashback' },
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '档案写着碎片从城外打进钟楼。可这面石头烧的是朝王都的一面。它从城里飞出来。',
    hold: 0.7,
    cues: [
      { at: 0.18, kind: 'pose', actor: 'lyra', pose: 'cast' },
    ],
    camera: { focus: 'lyra', distance: 13, pitchDeg: 22, yaw: 0.25, fov: 26, lift: 0.2, orbitSpeed: 0, mood: 'normal' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '刚才一闪，我看见一个人挡在钟前。他抬的是左手。',
    hold: 0.65,
    cues: [
      { kind: 'pose', actor: 'ash', pose: 'react' },
      { at: 0.2, kind: 'step', actor: 'ash', toward: 'lyra', meters: -0.55, duration: 0.48 },
    ],
    camera: { focus: 'ash', distance: 12, pitchDeg: 17, yaw: -0.26, fov: 23, lift: 0.25, orbitSpeed: 0, mood: 'tense' },
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '你的手也在抖。先把碎片交给我。下次看见那个人，试着看看他的脸。',
    banner: '荒野隐藏事件完成 · 获得传说饰品「碎星残片护符」（+18攻 +18%暴击 -14%冷却）',
    camera: { focus: 'cave', distance: 24, pitchDeg: 27, yaw: 0.25, orbitSpeed: 0.09, mood: 'epic' },
  },
];

export const WILDERNESS_CAVE_INTRO_SCRIPT: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '荒野秘境 · 碎星古窟',
    side: 'center',
    text: '古窟的墙上留着一道新凿的搬运槽。槽口从封死的石门下钻过去，守卫的眼睛在暗处一双双亮了。',
    hold: 0.65,
    cues: [
      { kind: 'sound', sound: 'rumble' },
    ],
    camera: { focus: 'boss', distance: 18, pitchDeg: 20, yaw: 0.28, fov: 33, lift: 0.45, orbitSpeed: 0, mood: 'tense' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '它们搬运碎片时有人替它们开门。艾什，刚才那道门闩又落下来了。',
    camera: { focus: [0, 1.0, 0], distance: 28, pitchDeg: 36, yaw: 0, orbitSpeed: 0.06, mood: 'epic' },
  },
];

export const WILDERNESS_CAVE_VICTORY_SCRIPT: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '碎星古窟 · 秘境净化',
    side: 'center',
    text: '古窟领主倒下后，搬运槽停止震动。祭坛空了一半，残留的金属边缘还是温的。',
    camera: { focus: 'boss', distance: 22, pitchDeg: 25, yaw: 0.35, orbitSpeed: 0.1, mood: 'epic' },
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '他们赶在我们开打前运走了一批。把这柄剑带回去，我要让看守王都仓库的人认认上面的戳记。',
    banner: '荒野秘境通关 · 获得传说武器「远古星陨大剑」（+28攻 +24%暴击）',
    camera: { focus: 'ash', distance: 15, pitchDeg: 21, yaw: -0.25, orbitSpeed: 0.07, mood: 'epic' },
  },
];

/** Auto-plays the FIRST time Ash arrives at Dawnstar Citadel — full 6-shot cinematic camera tour! */
export const HUB_FIRST_ARRIVAL_SCRIPT: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '晨星王都 · 黄金时代最后的孤城',
    side: 'center',
    text: '入城时，门卫念了一遍艾什的名字。他翻过名册，又念了一遍，才肯放行。',
    hold: 0.8,
    cues: [
      { at: 0.36, kind: 'sound', sound: 'chime' },
    ],
    camera: { focus: 'south_gate', distance: 26, pitchDeg: 30, yaw: -0.12, fov: 33, lift: 0, orbitSpeed: 0, mood: 'normal' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '你刚才把手伸向剑柄了。当年也是有人这么念你的名字吗？',
    hold: 0.65,
    cues: [
      { kind: 'face', actor: 'ash', target: 'lyra' },
      { at: 0.25, kind: 'pose', actor: 'ash', pose: 'react' },
    ],
    camera: { focus: 'ash', distance: 11.5, pitchDeg: 24, yaw: 1.05, fov: 25, lift: 0.24, orbitSpeed: 0, mood: 'normal' },
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '门卫念第二遍的时候，我差点答「领命」。这两个字，倒比我自己的名字更熟。',
    camera: { focus: 'ash', distance: 11.5, pitchDeg: 24, yaw: 0.79, fov: 26, lift: 0.24, orbitSpeed: 0, mood: 'tense' },
  },
  {
    speaker: 'narrator',
    name: '广场纪念碑',
    side: 'center',
    text: '碑上刻满了碎星之夜死者的名字。最上方有一道新凿的白痕，还沾着石粉。',
    hold: 0.75,
    cues: [
      { kind: 'music', theme: 'none' },
    ],
    camera: { focus: 'memorial', distance: 13, pitchDeg: 24, yaw: 1.53, fov: 27, lift: 0.45, orbitSpeed: 0, mood: 'tense' },
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '那里应该有一个字。我记不起是什么，只知道它有几笔。',
    hold: 0.55,
    cues: [
      { at: 0.22, kind: 'sound', sound: 'chime' },
    ],
    camera: { focus: 'ash', distance: 11, pitchDeg: 21, yaw: 1.03, fov: 24, lift: 0.24, orbitSpeed: 0, mood: 'flashback' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '去看看那道凿痕。我见过这碑刚立起来的样子。以前刻在第一排的，是负责敲钟的人。',
    hold: 0.6,
    cues: [
      { kind: 'face', actor: 'lyra', target: 'ash' },
      { kind: 'music', theme: 'kingdom' },
    ],
    banner: 'DAWNSTAR CITADEL · 王都全设施已开放（按 M 打开星图 / E 整备装备）',
    camera: { focus: 'lyra', distance: 11.5, pitchDeg: 23, yaw: 0.88, fov: 30, lift: 0.12, orbitSpeed: 0, mood: 'normal' },
  },
];

/** Auto-plays the FIRST time Ash steps out into Border Wilderness — sweeping establishing shots! */
export const WILDERNESS_FIRST_ARRIVAL_SCRIPT: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '边境荒野 · 霜雪古道',
    side: 'center',
    text: '出了南门，车辙仍向荒野延伸。路旁每隔几步就有一个刻过数字的界石，末尾的数被锤平了。',
    hold: 0.65,
    cues: [
      { at: 0.35, kind: 'sound', sound: 'rumble' },
    ],
    camera: { focus: 'ruins', distance: 29, pitchDeg: 23, yaw: 0.16, fov: 33, lift: 0, orbitSpeed: 0, mood: 'normal' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '那晚抬你回镇上，我就是数着这些界石走的。我在数到十三时见到你。那块石头本来写着十四。',
    hold: 0.6,
    cues: [
      { kind: 'face', actor: 'lyra', target: 'ash' },
    ],
    camera: { focus: 'lyra', distance: 13, pitchDeg: 24, yaw: 1.12, fov: 29, lift: 0.12, orbitSpeed: 0, mood: 'normal' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '我记得有人走在我前头。听着像一队人，从响钟一直走到天亮。我想知道谁没走到。',
    banner: 'BORDER WILDERNESS · 探索 3 座传说宝箱、4 支巡逻队与东北秘境古窟',
    camera: { focus: 'cave', distance: 20, pitchDeg: 24, yaw: 0.2, orbitSpeed: 0.08, mood: 'normal' },
  },
];
