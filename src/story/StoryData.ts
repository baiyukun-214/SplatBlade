// Single-player narrative data: "Return of the Shattered-Star Knights" (碎星骑士团的归来)
// Ash wakes with amnesia in a border town nursed by Lyra, unleashes lost Starlight
// swordsmanship to save the town, enters Dawnstar Citadel as a Royal Knight, and
// gradually uncovers that he was once the Kingdom's strongest Knight Commander.

import type { BgmTheme } from '../core/BgmSynth';

export type Rarity = 'common' | 'rare' | 'epic' | 'legendary';
export type EquipSlot = 'weapon' | 'armor' | 'relic' | 'spell';
export type CharacterId = 'ash' | 'lyra' | 'bram' | 'silas';

export interface ItemStats {
  atk?: number;
  hp?: number;
  crit?: number;
  speed?: number;
  cdReduce?: number;
  dmgReduce?: number;
}

export interface GearItem {
  id: string;
  name: string;
  slot: EquipSlot;
  rarity: Rarity;
  owner?: CharacterId;
  icon: string;
  desc: string;
  stats: ItemStats;
  slashPalette?: string[];
  passive?: 'dodge_heal' | 'void_crit' | 'starfall_slam' | 'chain_lightning' | 'flame_pillar';
}

export interface CharacterProfile {
  id: CharacterId;
  name: string;
  title: string;
  role: string;
  portrait: string;
  accentColor: string;
  unlockHint: string;
  baseHp: number;
  baseAtk: number;
  baseCrit: number;
}

export const CHARACTERS: Record<CharacterId, CharacterProfile> = {
  ash: {
    id: 'ash',
    name: '艾什',
    title: '失忆骑士 · 星辉旧主',
    role: '近战破防 / 主控',
    portrait: '/portraits/ash.jpg',
    accentColor: '#d8484e',
    unlockHint: '初始主角',
    baseHp: 100,
    baseAtk: 20,
    baseCrit: 12,
  },
  lyra: {
    id: 'lyra',
    name: '莱拉',
    title: '边境奥术学者',
    role: '远程奥术 / 支援回血',
    portrait: '/portraits/lyra.jpg',
    accentColor: '#5fa8e8',
    unlockHint: '序章守护边境小镇后同行',
    baseHp: 85,
    baseAtk: 18,
    baseCrit: 18,
  },
  bram: {
    id: 'bram',
    name: '布拉姆',
    title: '王国重斧老将',
    role: '重锤削韧 / 护盾',
    portrait: '/portraits/bram.jpg',
    accentColor: '#e8893a',
    unlockHint: '第一幕 · 熔核征讨 入队',
    baseHp: 140,
    baseAtk: 24,
    baseCrit: 8,
  },
  silas: {
    id: 'silas',
    name: '塞拉斯',
    title: '昔日星辉副团长',
    role: '高速背刺 / 易伤',
    portrait: '/portraits/silas.jpg',
    accentColor: '#8b909c',
    unlockHint: '第二幕 · 霜庭对峙 解锁',
    baseHp: 90,
    baseAtk: 22,
    baseCrit: 28,
  },
};

export const ITEMS: Record<string, GearItem> = {
  rust_greatsword: {
    id: 'rust_greatsword',
    name: '边境残刃',
    slot: 'weapon',
    rarity: 'rare',
    owner: 'ash',
    icon: '⚔',
    desc: '三年前随艾什一同坠落在边境废墟的旧大剑，剑柄刻着半枚被磨去的星辉骑士团纹章。',
    stats: { atk: 4, crit: 5 },
  },
  warden_emberblade: {
    id: 'warden_emberblade',
    name: '晨星断罪大剑',
    slot: 'weapon',
    rarity: 'legendary',
    owner: 'ash',
    icon: '🔥',
    desc: '以遗迹守卫熔核重铸的王室授勋大剑。斩击轨迹燃起炽烈紫金星火，大幅提升攻击与暴击。',
    stats: { atk: 16, crit: 18 },
    slashPalette: ['#1a0b2e', '#5c144a', '#a3214c', '#e84855', '#ff9f1c', '#ffe66d', '#ffffff'],
  },
  starlight_astrolabe: {
    id: 'starlight_astrolabe',
    name: '星轨星盘杖',
    slot: 'weapon',
    rarity: 'epic',
    owner: 'lyra',
    icon: '✦',
    desc: '莱拉随身携带的古老星象法器，能将星光凝聚成奥术飞弹支援艾什。',
    stats: { atk: 10, cdReduce: 12 },
  },
  ash_mantle: {
    id: 'ash_mantle',
    name: '边境旅人披风',
    slot: 'armor',
    rarity: 'rare',
    icon: '🛡',
    desc: '边境小镇缝制的暗红斗篷，轻便耐寒，遮掩着艾什肩甲上残留的旧王室伤痕。',
    stats: { hp: 20, dmgReduce: 5 },
  },
  obsidian_plate: {
    id: 'obsidian_plate',
    name: '王国骑兵胸甲',
    slot: 'armor',
    rarity: 'epic',
    icon: '⛨',
    desc: '晨星王室授予新晋骑兵的精钢胸甲，厚实稳重，提供可观的生命与减伤。',
    stats: { hp: 50, dmgReduce: 15 },
  },
  ember_brooch: {
    id: 'ember_brooch',
    name: '残缺星徽胸针',
    slot: 'relic',
    rarity: 'rare',
    icon: '◆',
    desc: '艾什苏醒时紧紧攥在掌心的旧徽章，偶尔会在战斗中发出灼热共鸣。',
    stats: { speed: 8, crit: 4 },
  },
  sanctum_seal: {
    id: 'sanctum_seal',
    name: '晨星守护印',
    slot: 'relic',
    rarity: 'legendary',
    icon: '❂',
    desc: '【净化残核抉择奖励】王都圣殿赐福的徽记。翻滚闪避命中时回血 +8 HP，稳健续航。',
    stats: { hp: 30, dmgReduce: 10 },
    passive: 'dodge_heal',
  },
  void_heart: {
    id: 'void_heart',
    name: '碎星逆刃核心',
    slot: 'relic',
    rarity: 'legendary',
    icon: '❖',
    desc: '【汲取残核抉择奖励】呼应艾什失落记忆的暴烈星核。暴击 +20%、技能冷却 -22%。',
    stats: { atk: 10, crit: 20, cdReduce: 22 },
    passive: 'void_crit',
  },
  spell_ground_slam: {
    id: 'spell_ground_slam',
    name: '烈焰龙卷·初式',
    slot: 'spell',
    rarity: 'rare',
    icon: '🌪',
    desc: '【基础剑技 · 3键】向前释放追踪敌人的烈焰龙卷风，造成多段火焰灼烧与削韧。',
    stats: { atk: 4 },
  },
  spell_starfall_nova: {
    id: 'spell_starfall_nova',
    name: '星辉龙卷·极意',
    slot: 'spell',
    rarity: 'legendary',
    icon: '☄',
    desc: '【3键模组 · 星辉奥义】强化烈焰龙卷！持续时间延长至 3.2 秒、每段伤害 +30%。',
    stats: { atk: 12, cdReduce: 10 },
    passive: 'starfall_slam',
  },
  spell_chain_lightning: {
    id: 'spell_chain_lightning',
    name: '连锁闪电·雷网',
    slot: 'spell',
    rarity: 'epic',
    icon: '⚡',
    desc: '【2键模组 · 雷电链】将 [2] 天雷突刺替换为三段高频「连锁闪电」，大范围电弧连劈 + 高额削韧！',
    stats: { atk: 10, crit: 12, cdReduce: 12 },
    passive: 'chain_lightning',
  },
  spell_flame_pillar: {
    id: 'spell_flame_pillar',
    name: '冲天火柱·熔岩裂',
    slot: 'spell',
    rarity: 'legendary',
    icon: '🌋',
    desc: '【3键模组 · 爆炎爆发】将 [3] 烈焰龙卷替换为三连「冲天火柱」，沿直线引爆三道巨型熔岩火柱，超高瞬间爆发！',
    stats: { atk: 15, crit: 8 },
    passive: 'flame_pillar',
  },
  bram_warhammer: {
    id: 'bram_warhammer',
    name: '熔炉破军战斧',
    slot: 'weapon',
    rarity: 'epic',
    owner: 'bram',
    icon: '🔨',
    desc: '布拉姆征战半生的王国重战斧，曾与星辉骑士团并肩守卫北境。',
    stats: { atk: 14, hp: 30 },
  },
  forge_king_plate: {
    id: 'forge_king_plate',
    name: '星辉团长重铠',
    slot: 'armor',
    rarity: 'legendary',
    icon: '👑',
    desc: '【第一幕 Boss 掉落】布拉姆在熔炉深处重铸的传说重铠，隐约浮现星辉团长纹章，+85 HP 与 22% 减伤。',
    stats: { hp: 85, dmgReduce: 22 },
  },
  forge_soul_sigil: {
    id: 'forge_soul_sigil',
    name: '旧团誓约印记',
    slot: 'relic',
    rarity: 'legendary',
    icon: '🜂',
    desc: '【第一幕通关奖励】象征星辉骑士团不灭誓约的炽热印记，大幅强化攻击、暴击与移速。',
    stats: { atk: 14, crit: 16, speed: 12 },
  },
  silas_frostblade: {
    id: 'silas_frostblade',
    name: '霜星裂隙刃',
    slot: 'weapon',
    rarity: 'legendary',
    icon: '❄',
    desc: '【第二幕霜庭掉落】塞拉斯珍藏的极北霜星名剑，斩击燃起冰蓝苍炎，大幅提升暴击与技能冷却。',
    stats: { atk: 22, crit: 24, cdReduce: 15 },
    slashPalette: ['#0d1a2e', '#1a3a66', '#2e6eb8', '#68b8f0', '#b8ebff', '#ffffff'],
  },
  frost_crest: {
    id: 'frost_crest',
    name: '星辉副团长纹章',
    slot: 'relic',
    rarity: 'legendary',
    icon: '✦',
    desc: '【第二幕通关奖励】塞拉斯交还的星辉骑士团正统纹章，大幅提升生命、攻击与暴击。',
    stats: { hp: 60, atk: 16, crit: 18 },
  },
  dawnstar_crown: {
    id: 'dawnstar_crown',
    name: '晨星王冠圣印',
    slot: 'relic',
    rarity: 'legendary',
    icon: '👑',
    desc: '【终章结局 A · 晨星重光】接掌原初星环铸就的至高王权圣印。+120 HP、+20 攻击、25% 减伤，并附带闪避回血。',
    stats: { hp: 120, atk: 20, dmgReduce: 25 },
    passive: 'dodge_heal',
  },
  void_end_blade: {
    id: 'void_end_blade',
    name: '虚空终焉之刃',
    slot: 'weapon',
    rarity: 'legendary',
    owner: 'ash',
    icon: '🌌',
    desc: '【终章结局 B · 碎星黎明】斩碎原初星环后重铸的终极神剑。紫金星芒斩击，+30 攻击、+30% 暴击、冷却 -20%。',
    stats: { atk: 30, crit: 30, cdReduce: 20 },
    slashPalette: ['#120624', '#3b1066', '#7b2cbf', '#c77dff', '#ffda66', '#ffffff'],
  },
  starlight_oath_ring: {
    id: 'starlight_oath_ring',
    name: '星辉旧誓戒',
    slot: 'relic',
    rarity: 'legendary',
    icon: '💍',
    desc: '【王都纪念碑隐藏回忆】三年前骑士团长遗落在碑前的誓约之戒。+55 HP、+14 攻击、+14% 暴击。',
    stats: { hp: 55, atk: 14, crit: 14 },
  },
  astral_twinblade: {
    id: 'astral_twinblade',
    name: '双星陨落圣剑',
    slot: 'weapon',
    rarity: 'legendary',
    owner: 'ash',
    icon: '🌠',
    desc: '【隐藏秘境 · 双影试炼通关奖励】同时战胜遗迹守卫与霜刃塞拉斯的至高证明！+36 攻击、+32% 暴击、极光星焰斩击！',
    stats: { atk: 36, crit: 32, cdReduce: 18 },
    slashPalette: ['#0b162c', '#20488a', '#6a38b8', '#e85888', '#ffda66', '#ffffff'],
  },
  wilderness_bow_charm: {
    id: 'wilderness_bow_charm',
    name: '苍风游侠符',
    slot: 'relic',
    rarity: 'epic',
    icon: '🏹',
    desc: '【边境荒野西林宝箱】风行游侠遗留的星风护符，+12 攻击、+15% 移速与 +10% 暴击。',
    stats: { atk: 12, speed: 15, crit: 10 },
  },
  paladin_aegis_crest: {
    id: 'paladin_aegis_crest',
    name: '晨星圣盾徽',
    slot: 'armor',
    rarity: 'legendary',
    icon: '🛡',
    desc: '【边境荒野碎星废墟宝箱】古老圣骑士团的精金护甲，+105 HP 与 24% 减伤！',
    stats: { hp: 105, dmgReduce: 24 },
  },
  ancient_star_blade: {
    id: 'ancient_star_blade',
    name: '远古星陨大剑',
    slot: 'weapon',
    rarity: 'legendary',
    owner: 'ash',
    icon: '☄',
    desc: '【边境荒野北崖战箱】埋藏在断崖古道下的远古大剑，+28 攻击、+24% 暴击，翠金星火斩击！',
    stats: { atk: 28, crit: 24, cdReduce: 12 },
    slashPalette: ['#0c291a', '#1e6e46', '#48c77e', '#ecc453', '#ffffff'],
  },
  forge_vow_talisman: {
    id: 'forge_vow_talisman',
    name: '熔炉誓约护符',
    slot: 'relic',
    rarity: 'legendary',
    icon: '⚒',
    desc: '【王都支线 · 炉火往事】布拉姆以当年星辉骑士团残刃重铸的誓约护符。+65 HP、+16 攻击、+12% 减伤。',
    stats: { hp: 65, atk: 16, dmgReduce: 12 },
  },
  dawnforge_clasp: {
    id: 'dawnforge_clasp',
    name: '晨锻誓扣',
    slot: 'relic',
    rarity: 'legendary',
    icon: '⚒',
    desc: '【明晨再会的炉火】从黎明的炉灰里取出的誓扣。内侧那行字三年前就刻好了。+30 HP、+9 攻击、+8% 减伤。',
    stats: { hp: 30, atk: 9, dmgReduce: 8 },
  },
  rainwatch_mark: {
    id: 'rainwatch_mark',
    name: '雨夜守印',
    slot: 'relic',
    rarity: 'epic',
    icon: '✧',
    desc: '【雨夜纪念碑的回声】守夜人留在碑缝里的旧印，雨干以后还能闻到灯油。+45 HP、+10% 暴击、冷却 -8%。',
    stats: { hp: 45, crit: 10, cdReduce: 8 },
  },
  shattered_star_shard: {
    id: 'shattered_star_shard',
    name: '碎星残片护符',
    slot: 'relic',
    rarity: 'legendary',
    icon: '✦',
    desc: '【荒野事件 · 古遗迹共鸣】三年前原初星环坠落留下的共鸣残片，蕴藏惊人星力。+18 攻击、+18% 暴击、冷却 -14%。',
    stats: { atk: 18, crit: 18, cdReduce: 14 },
  },
};

export type CutsceneFocus =
  | 'ash'
  | 'lyra'
  | 'bram'
  | 'silas'
  | 'boss'
  | 'fountain'
  | 'portal'
  | 'smithy'
  | 'dummy'
  | 'memorial'
  | 'shrine'
  | 'south_gate'
  | 'ruins'
  | 'camp'
  | 'cave';

export interface CutsceneCameraCue {
  focus?: CutsceneFocus | [number, number, number];
  distance?: number;
  pitchDeg?: number;
  yaw?: number;
  orbitSpeed?: number;
  shake?: number;
  fov?: number;
  lift?: number;
  mood?: 'normal' | 'flashback' | 'tense' | 'epic';
}

export interface DialogueChoice {
  label: string;
  sub: string;
  rewardItemId: string;
  choiceTag: 'purify' | 'absorb' | 'crown' | 'shatter';
  followUp: DialogueLine[];
}

export type StoryActorId = CharacterId | 'boss';

export type CutsceneCue = { at?: number } & (
  | { kind: 'face'; actor: StoryActorId; target: StoryActorId }
  | { kind: 'step'; actor: StoryActorId; toward: StoryActorId; meters: number; duration?: number }
  | { kind: 'pose'; actor: StoryActorId; pose: 'draw' | 'cast' | 'react' | 'idle' | 'attack' }
  | { kind: 'sound'; sound: 'strike' | 'chime' | 'rumble' }
  | { kind: 'flash'; intensity?: number }
  | { kind: 'music'; theme: BgmTheme }
);

export interface DialogueLine {
  speaker: CharacterId | 'kael' | 'sera' | 'warden' | 'narrator';
  name: string;
  side: 'left' | 'right' | 'center';
  text: string;
  banner?: string;
  camera?: CutsceneCameraCue;
  cues?: readonly CutsceneCue[];
  hold?: number;
  choices?: DialogueChoice[];
}

export const PROLOGUE_INTRO_SCRIPT: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '晨星历 · 序章：碎星之后的第三年',
    side: 'center',
    text: '晨星历四百一十二年，钟楼敲了四下。王都公报说，星辉骑士团当夜擅启星环，全团伏诛。有人记得，第四下响起以前，钟已经坠落。',
    hold: 0.9,
    cues: [
      { kind: 'music', theme: 'none' },
      { at: 0.3, kind: 'sound', sound: 'chime' },
    ],
    camera: { focus: [0, 1.5, 0], distance: 38, pitchDeg: 34, yaw: -0.55, orbitSpeed: 0.14, mood: 'flashback' },
  },
  {
    speaker: 'narrator',
    name: '边境小镇 · 残星荒原',
    side: 'center',
    text: '三年后，边境废墟。莱拉从瓦砾下拉出一个人。他连自己的名字都要问她，右手却攥着半枚烧焦的骑士徽章。',
    camera: { focus: 'ash', distance: 15, pitchDeg: 22, yaw: 0.35, orbitSpeed: 0.08, mood: 'normal' },
  },
  {
    speaker: 'lyra',
    name: '莱拉（边境奥术学者）',
    side: 'right',
    text: '艾什，先别拔剑。听见了吗？那声音跟你昏过去时数的钟声一样。',
    hold: 0.7,
    cues: [
      { kind: 'face', actor: 'lyra', target: 'ash' },
      { at: 0.2, kind: 'face', actor: 'ash', target: 'lyra' },
    ],
    camera: { focus: 'lyra', distance: 13.5, pitchDeg: 21, yaw: -0.23, fov: 28, lift: 0.2, orbitSpeed: 0, mood: 'normal' },
  },
  {
    speaker: 'narrator',
    name: '大地剧震',
    side: 'center',
    text: '巨像拖着断链穿出雾幕。第一记重踏落下，镇上的吊灯一盏接一盏熄灭。',
    hold: 0.75,
    cues: [
      { kind: 'sound', sound: 'rumble' },
      { at: 0.2, kind: 'flash', intensity: 0.35 },
    ],
    camera: { focus: 'boss', distance: 19, pitchDeg: 18, yaw: 0.25, fov: 32, lift: 0.65, orbitSpeed: 0, mood: 'tense' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '镇民还没过桥。我能维持一道屏障，你说一声，我就撤。',
    camera: { focus: 'boss', distance: 26, pitchDeg: 28, yaw: -0.2, orbitSpeed: 0.08, mood: 'tense' },
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '它举剑前要数三下……我为什么知道？',
    hold: 0.8,
    cues: [
      { kind: 'face', actor: 'ash', target: 'boss' },
      { at: 0.2, kind: 'pose', actor: 'ash', pose: 'draw' },
      { at: 0.32, kind: 'sound', sound: 'strike' },
    ],
    camera: { focus: 'ash', distance: 11.5, pitchDeg: 17, yaw: 0.35, fov: 23, lift: 0.32, orbitSpeed: 0, mood: 'tense' },
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '莱拉，退一步。桥上还有人。等它看着我，你再把屏障抬起来。',
    hold: 0.85,
    cues: [
      { kind: 'step', actor: 'lyra', toward: 'boss', meters: -0.8, duration: 0.55 },
      { at: 0.18, kind: 'step', actor: 'ash', toward: 'boss', meters: 1.1, duration: 0.65 },
    ],
    camera: { focus: 'ash', distance: 13, pitchDeg: 21, yaw: -0.25, fov: 27, lift: 0.25, orbitSpeed: 0, mood: 'normal' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '我会等你的信号。万一你又认错了什么，我喊你的名字。',
    hold: 0.6,
    cues: [
      { kind: 'face', actor: 'lyra', target: 'boss' },
      { at: 0.1, kind: 'pose', actor: 'lyra', pose: 'cast' },
      { kind: 'music', theme: 'battle' },
    ],
    camera: { focus: 'lyra', distance: 13, pitchDeg: 23, yaw: 0.2, fov: 29, lift: 0.15, orbitSpeed: 0, mood: 'normal' },
  },
];

export const PROLOGUE_VICTORY_SCRIPT: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '边境遗迹 · 失传剑技重现',
    side: 'center',
    text: '巨像俯身落进碎石。铁链终于停住，镇子的孩子从桥墩底下爬了出来。',
    hold: 0.75,
    cues: [
      { kind: 'sound', sound: 'rumble' },
      { kind: 'music', theme: 'none' },
    ],
    camera: { focus: 'boss', distance: 22, pitchDeg: 25, yaw: 0.35, fov: 31, lift: 0.3, orbitSpeed: 0, mood: 'normal' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '艾什。刚才那一剑，我在王室密档见过。画旁边有句批注：持此剑式者，应即送回王都。',
    camera: { focus: 'ash', distance: 13.5, pitchDeg: 20, yaw: -0.35, orbitSpeed: 0.07, mood: 'normal' },
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '你提起过我的徽章，唯独没提这句。你当时就认出我了吗？',
    hold: 0.65,
    cues: [
      { kind: 'face', actor: 'ash', target: 'lyra' },
      { at: 0.22, kind: 'pose', actor: 'ash', pose: 'react' },
    ],
    camera: { focus: 'ash', distance: 11.7, pitchDeg: 17, yaw: 0.36, fov: 25, lift: 0.25, orbitSpeed: 0, mood: 'tense' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '我认出了徽章。你人还没醒，我们就接到搜捕令。现在他们换了一张纸，叫征召。',
    banner: 'NEW PARTY MEMBER · 奥术学者「莱拉」正式同行！',
    camera: { focus: 'ash', distance: 17, pitchDeg: 24, yaw: 0.15, orbitSpeed: 0.1, mood: 'epic' },
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '那就回去问问。问完了，谁欠谁一条命，我们自己算。',
    camera: { focus: 'ash', distance: 14, pitchDeg: 21, yaw: -0.2, orbitSpeed: 0.06, mood: 'normal' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '走之前，把巨像胸口的星核处置了。隔着手套都能感觉到它在跳。',
    banner: '解锁主城「晨星王都」· 获得传说武器「晨星断罪大剑」',
    camera: { focus: 'boss', distance: 18, pitchDeg: 25, yaw: 0, orbitSpeed: 0.08, mood: 'epic' },
    choices: [
      {
        label: '净化星核，让它成为边境的灯',
        sub: '获得传说护符「晨星守护印」（闪避回血 +30HP +10%减伤）',
        rewardItemId: 'sanctum_seal',
        choiceTag: 'purify',
        followUp: [
          {
            speaker: 'lyra',
            name: '莱拉',
            side: 'right',
            text: '它安静了。交给我吧。进了王都，让征召你的人先把那份旧搜捕令拿出来。',
            camera: { focus: 'ash', distance: 16, pitchDeg: 22, yaw: 0.3, orbitSpeed: 0.09, mood: 'epic' },
          },
        ],
      },
      {
        label: '汲取星核，追索闪回里的旧事',
        sub: '获得传说护符「碎星逆刃核心」（攻击+10 暴击+20% 冷却-22%）',
        rewardItemId: 'void_heart',
        choiceTag: 'absorb',
        followUp: [
          {
            speaker: 'ash',
            name: '艾什',
            side: 'left',
            text: '刚才我看见了钟楼。有人递给我一方印。我好像伸手接了。',
            hold: 0.75,
            cues: [
              { kind: 'flash', intensity: 0.4 },
              { at: 0.21, kind: 'sound', sound: 'chime' },
              { at: 0.15, kind: 'pose', actor: 'ash', pose: 'react' },
            ],
            camera: { focus: 'ash', distance: 11.5, pitchDeg: 17, yaw: -0.25, fov: 23, lift: 0.3, orbitSpeed: 0, mood: 'flashback' },
          },
        ],
      },
    ],
  },
];
