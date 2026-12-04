// Single-player narrative data: "Return of the Shattered-Star Knights" (碎星骑士团的归来)
// Ash wakes with amnesia in a border town nursed by Lyra, unleashes lost Starlight
// swordsmanship to save the town, enters Dawnstar Citadel as a Royal Knight, and
// gradually uncovers that he was once the Kingdom's strongest Knight Commander.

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
};

export interface DialogueChoice {
  label: string;
  sub: string;
  rewardItemId: string;
  choiceTag: 'purify' | 'absorb' | 'crown' | 'shatter';
  followUp: DialogueLine[];
}

export interface DialogueLine {
  speaker: CharacterId | 'warden' | 'narrator';
  name: string;
  side: 'left' | 'right' | 'center';
  text: string;
  banner?: string;
  choices?: DialogueChoice[];
}

export const PROLOGUE_INTRO_SCRIPT: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '晨星历 · 序章：边境苏醒',
    side: 'center',
    text: '三年前那场撕裂天穹的“碎星之战”后，你在王国最偏远的边境小镇重伤醒来，彻底失去了过去的一切记忆……',
  },
  {
    speaker: 'lyra',
    name: '莱拉（边境奥术学者）',
    side: 'right',
    text: '艾什！快拿上剑！镇外遗迹里那尊沉睡百年的巨型守卫突然暴走了，它正朝小镇逼近！',
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '……奇怪，我明明记不起自己是谁，可一握住剑柄，胸口就像有雷火在烧。莱拉，退后，我去拦住它。',
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '小心！它体型太庞大了——看准它的重砸前摇闪避，削空它的金色韧性条或诱使它冲锋撞柱，就能打出 BREAK 破防！',
  },
];

export const PROLOGUE_VICTORY_SCRIPT: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '边境遗迹 · 剑技惊世',
    side: 'center',
    text: '最后一记天雷与烈焰龙卷撕裂巨像核心。赶来增援的王室传令官目瞪口呆——你刚才本能挥出的，正是三年前失传的「星辉碎星剑技」。',
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '太不可思议了，艾什！王室刚刚发来征召令，破格任命你为王国骑兵，邀我们即刻前往「晨星王都」！我也随你同行，帮你查清你的身世！',
    banner: 'NEW PARTY MEMBER · 奥术学者「莱拉」正式同行！',
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '晨星王都吗……或许踏进那座城，就能想起三年前我究竟失去了什么。',
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '王室还赐下了「晨星断罪大剑」与「星辉龙卷·极意」卷轴。在回王都前，这枚巨像遗留的炽热星核，你要怎么处置？',
    banner: '解锁主城「晨星王都」· 获得传说武器「晨星断罪大剑」',
    choices: [
      {
        label: '以星光净化星核，献给晨星王都守护民众',
        sub: '获得传说护符「晨星守护印」（闪避回血 +30HP +10%减伤）',
        rewardItemId: 'sanctum_seal',
        choiceTag: 'purify',
        followUp: [
          {
            speaker: 'lyra',
            name: '莱拉',
            side: 'right',
            text: '果然是真正的骑士气度。我们回「晨星王都」广场吧——西侧有铁匠铺可以换装，东侧演武场还能打木桩试招！',
          },
        ],
      },
      {
        label: '直接汲取星核中的狂暴战意，唤醒沉睡本能',
        sub: '获得传说护符「碎星逆刃核心」（攻击+10 暴击+20% 冷却-22%）',
        rewardItemId: 'void_heart',
        choiceTag: 'absorb',
        followUp: [
          {
            speaker: 'ash',
            name: '艾什',
            side: 'left',
            text: '脑海里闪过一瞬火海与断旗的画面……不管当年发生了什么，我需要更强的力量。走吧，去晨星王都！',
          },
        ],
      },
    ],
  },
];
