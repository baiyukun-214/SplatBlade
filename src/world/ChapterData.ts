// Multi-chapter & Biome Palette Registry for SplatBlade:
// - Hub: Dawnstar Citadel Plaza (晨星王都 · 中央广场)
// - Prologue: Border Town Outskirts (序章 · 边境苏醒)
// - Act I: Molten Forge Expedition (第一幕 · 熔核征讨 · 布拉姆 3D 并肩)
// - Act II: Frost Sanctum Duel (第二幕 · 霜庭对峙 · 塞拉斯揭晓团长身世)
// - Finale: Void Clocktower (终章 · 虚空钟楼 · 四人全员出击 · 双结局)

import { BACKGROUND, LIGHT_ONLY, SURFACE } from '../palette';
import type { DialogueLine } from '../story/StoryData';

export type ChapterId = 'hub' | 'wilderness' | 'prologue' | 'act1' | 'act2' | 'finale' | 'spire' | 'secret_shrine' | 'wilderness_cave';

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
};

export const HUB_LYRA_DIALOGUE: DialogueLine[] = [
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '这就是「晨星王都」的中央广场啊！西侧铁匠铺可以换装备和技能流派（连锁闪电/冲天火柱），东侧演武场还有木桩可以随便试招！',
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
    text: '王国军务部刚贴出了「第一幕 · 熔核征讨」的讨伐令，带队的是老将布拉姆。整备好了就去北侧星门出征吧！',
  },
];

export const HUB_LYRA_AFTER_ACT1_DIALOGUE: DialogueLine[] = [
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '艾什，布拉姆已经确认了——你就是三年前失踪的王国最强「星辉骑士团团长」！北侧星门已经锁定了「第二幕 · 霜庭对峙」，昔日副团长塞拉斯就在那里！',
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '星辉骑士团团长……走吧，去霜庭见见塞拉斯，把三年前失去的一切亲手问清楚。',
  },
];

export const HUB_BRAM_DIALOGUE: DialogueLine[] = [
  {
    speaker: 'bram',
    name: '布拉姆（王室铁匠铺旁）',
    side: 'right',
    text: '哈哈哈，团长！铁匠铺里我给你备好了「连锁闪电」和「冲天火柱」两卷秘技，换完去东边演武场砍两刀木桩试试手感！',
  },
];

export const HUB_SILAS_DIALOGUE: DialogueLine[] = [
  {
    speaker: 'silas',
    name: '塞拉斯（演武场北侧）',
    side: 'right',
    text: '团长，议会在虚空钟楼顶层启动了终极星核兵器。我和布拉姆、莱拉都已经整备完毕——只要你踏进北侧星门，星辉骑士团就全员随你杀上钟楼。',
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
    banner: 'NEW PARTY MEMBER · 重斧老将「布拉姆」加入战斗（三人小队出击！）',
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
    text: '不会错的……三年前碎星之夜失踪的王国最强「星辉骑士团团长」……你居然还活着！去极北霜庭找副团长塞拉斯，他手握当年王室背叛的全部铁证！',
    banner: '解锁「第二幕 · 霜庭对峙」· 获得「星辉团长重铠」',
  },
];

export const ACT2_INTRO_SCRIPT: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '第二幕 · 霜庭对峙',
    side: 'center',
    text: '凛冽的极北寒风卷过冰封祭坛。一道黑衣孤影立于霜雪中央，手中长剑直指艾什眉心——正是星辉骑士团昔日副团长，塞拉斯。',
  },
  {
    speaker: 'silas',
    name: '塞拉斯（霜刃副团长）',
    side: 'right',
    text: '……艾什团长。三年前议会清洗骑士团、把你推下星渊那天，我以为你已经死了。如今你替背叛我们的王室效命，真是讽刺。',
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '我失去了记忆，但我绝不会任人摆布。塞拉斯，把三年前的真相告诉我！',
  },
  {
    speaker: 'silas',
    name: '塞拉斯',
    side: 'right',
    text: '光凭嘴说没用！让我用剑试一试，失忆后的你——还配不配当星辉骑士团的团长！',
  },
];

export const ACT2_VICTORY_SCRIPT: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '霜寂星坛 · 真相大白',
    side: 'center',
    text: '寒霜散尽，塞拉斯单膝点地收剑入鞘，将一枚冰蓝与金辉交织的旧骑士团纹章郑重交到艾什掌心。',
  },
  {
    speaker: 'silas',
    name: '塞拉斯',
    side: 'right',
    text: '……还是当年的那一剑，一点都没迟钝。三年前议会为了独吞星核之力，在虚空钟楼设局围杀星辉骑士团。从今天起，我的剑重新归你调遣，团长。',
    banner: '解锁「终章 · 虚空钟楼」· 塞拉斯归队（四人全员集结！）',
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'left',
    text: '四个人终于集齐了……艾什、布拉姆、塞拉斯，我们先回晨星王都整备，准备向虚空钟楼发起最终决战！',
  },
];

export const FINALE_INTRO_SCRIPT: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '终章 · 虚空钟楼',
    side: 'center',
    text: '紫金星辉撕裂夜空，你们踏上悬浮在王都之巅的虚空钟楼。巨大的「星核裁决者」在齿轮轰鸣中苏醒。',
  },
  {
    speaker: 'silas',
    name: '塞拉斯',
    side: 'right',
    text: '三年前未竟之战，今日在此了结。团长，我从侧翼切入牵制，布拉姆顶住正面！',
  },
  {
    speaker: 'bram',
    name: '布拉姆',
    side: 'left',
    text: '哈哈哈，星辉骑士团全员到齐！这辈子能再跟团长并肩砍翻这铁疙瘩，值了！',
    banner: 'FULL PARTY DEPLOYED · 星辉骑士团四人全员出击！',
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '艾什，星光会一直照亮你的剑锋——让我们一起赢下这场最终决战！',
  },
];

export const FINALE_VICTORY_SCRIPT: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '虚空钟楼 · 星环终焉',
    side: 'center',
    text: '随着最后一记星陨奥义落下，星核裁决者彻底化为漫天金尘。悬浮在钟楼核心的巨大原初星环，正静静等待你的最终裁决……',
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '艾什，三年前引发一切悲剧的原初星环就在你面前。作为重归的星辉骑士团团长，你要如何决定晨星王国的命运？',
    choices: [
      {
        label: '【结局 A · 晨星重光】接掌星核王冠，重建公正的晨星王国',
        sub: '获得终极圣印「晨星王冠圣印」（+120HP +20攻击 25%减伤 闪避回血）',
        rewardItemId: 'dawnstar_crown',
        choiceTag: 'crown',
        followUp: [
          {
            speaker: 'bram',
            name: '布拉姆',
            side: 'left',
            text: '这才是我们追随的团长！晨星王都的旗帜将永远为你而扬起！',
            banner: 'TRUE ENDING A · 晨星重光（通关达成！）',
          },
          {
            speaker: 'lyra',
            name: '莱拉',
            side: 'right',
            text: '新的时代开始了，艾什。无论未来还有多少风浪，我们四人都会一直守在晨星王都等你归来。',
          },
        ],
      },
      {
        label: '【结局 B · 碎星黎明】一剑粉碎原初星核，让凡人亲手主宰未来',
        sub: '获得终极神剑「虚空终焉之刃」（+30攻击 +30%暴击 -20%冷却 紫金剑气）',
        rewardItemId: 'void_end_blade',
        choiceTag: 'shatter',
        followUp: [
          {
            speaker: 'silas',
            name: '塞拉斯',
            side: 'right',
            text: '……干脆利落。没有神明与星核束缚的世界，才配得上星辉骑士团的剑。',
            banner: 'TRUE ENDING B · 碎星黎明（通关达成！）',
          },
          {
            speaker: 'ash',
            name: '艾什',
            side: 'left',
            text: '过去已经彻底画上句号了。走吧，莱拉、布拉姆、塞拉斯——去看看没有星环束缚的黎明！',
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
    text: '刚踏近这座刻满剑痕的玄石碑，艾什的脚步猛然顿住——耳畔仿佛响起三年前碎星之夜的雷鸣与嘶喊……',
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '……唔！头好痛……碑文最上方那个被刻意凿去的名字……为什么我看着这块碑，胸口像被撕裂一样？',
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '艾什，快看碑座石缝里！有一枚刻着星辉团长纹章的旧戒指正在对你发出共鸣！先收好它吧。',
    banner: '发现王都隐藏回忆！获得传说饰品「星辉旧誓戒」',
  },
];

export const HUB_SECRET_MONOLITH_DISCOVER: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '王都东南角 · 隐秘星渊裂隙石碑',
    side: 'center',
    text: '隐藏在王都城墙阴影下的古老石碑突然泛起紫金裂光，空间被撕开一道通往远古试炼秘境的裂隙！',
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '这是王都密卷里记载的「隐藏秘境 · 星辉双影试炼」！里面封印着双首领级强敌——准备好随时可以踏入挑战！',
    banner: 'HIDDEN DUNGEON UNLOCKED · 解锁隐藏秘境「星辉双影试炼」！',
  },
];

export const SECRET_SHRINE_VICTORY_SCRIPT: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '隐藏秘境 · 双影试炼突破',
    side: 'center',
    text: '遗迹守卫与霜刃幻影同时化作星尘消散，祭坛中央降下一柄流转极光星焰的传世神剑。',
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '双首领的夹击也不过如此……这柄「双星陨落圣剑」，就由星辉骑士团收下了！',
    banner: '隐藏秘境通关！获得终极传说武器「双星陨落圣剑」',
  },
];

export const WILDERNESS_CAMP_DIALOGUE: DialogueLine[] = [
  {
    speaker: 'lyra',
    name: '莱拉（旅人营地篝火）',
    side: 'right',
    text: '在野外篝火旁稍微喘口气吧。大家的状态都已经恢复如初——西边林子里和北边断崖好像还有没开启的古宝箱，东北角山崖也有奇怪的紫光洞口！',
    banner: 'CAMP REST · 全队状态已恢复！',
    camera: { focus: 'camp', distance: 15, pitchDeg: 24, yaw: 0.35, orbitSpeed: 0.08 },
  },
];

/** Auto-plays the FIRST time Ash arrives at Dawnstar Citadel — full 6-shot cinematic camera tour! */
export const HUB_FIRST_ARRIVAL_SCRIPT: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '晨星王都 · 黄金时代最后的孤城',
    side: 'center',
    text: '穿过高耸的城门，晨星王都的中央广场在暮光中徐徐展开。蓝金战旗猎猎作响，可老兵们谈起三年前的“碎星之夜”时，依然讳莫如深……',
    camera: { focus: 'fountain', distance: 32, pitchDeg: 32, yaw: -0.5, orbitSpeed: 0.14, mood: 'epic' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '这就是晨星王都的「晨星喷泉广场」！艾什，你看北边台阶上那座宏伟的凯旋星门——王国军务部的远征讨伐令全在那里接取。',
    camera: { focus: 'portal', distance: 19, pitchDeg: 24, yaw: 0.12, orbitSpeed: 0.08, mood: 'normal' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '广场西侧是「王室铁匠铺」，炉火日夜不熄——你可以随时在那里更换武器、重甲，甚至切换「连锁闪电」和「冲天火柱」等秘传剑技流派。',
    camera: { focus: 'smithy', distance: 17, pitchDeg: 24, yaw: -0.45, orbitSpeed: 0.07, mood: 'normal' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '东边是「骑士团演武场」，换完新装备可以直接砍木桩试手感；而西北角阴影里……立着一座刻满剑痕的旧骑士团纪念碑。',
    camera: { focus: 'memorial', distance: 16, pitchDeg: 22, yaw: 0.4, orbitSpeed: 0.07, mood: 'flashback' },
  },
  {
    speaker: 'ash',
    name: '艾什',
    side: 'left',
    text: '……那座纪念碑。刚一看到它，掌心里这枚旧徽章就烫得吓人。回头我一定要过去看看碑文上写了什么。',
    camera: { focus: 'ash', distance: 13, pitchDeg: 19, yaw: -0.25, orbitSpeed: 0.06, mood: 'flashback' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '另外，走出南门石拱门就能直接去城外的「边境荒野」自由探险寻宝！整备好了就随你安排——我们随时准备出发，艾什。',
    banner: 'DAWNSTAR CITADEL · 王都全设施已开放（按 M 打开星图 / E 整备装备）',
    camera: { focus: 'ash', distance: 20, pitchDeg: 28, yaw: 0, orbitSpeed: 0.05, mood: 'epic' },
  },
];

/** Auto-plays the FIRST time Ash steps out into Border Wilderness — sweeping establishing shots! */
export const WILDERNESS_FIRST_ARRIVAL_SCRIPT: DialogueLine[] = [
  {
    speaker: 'narrator',
    name: '边境荒野 · 霜雪古道',
    side: 'center',
    text: '踏出王都南门，石板古道蜿蜒没入连绵的荒野草坡。三年前星环坠落的碎片，至今仍在这片土地上散发着微弱的共鸣……',
    camera: { focus: 'ruins', distance: 32, pitchDeg: 30, yaw: 0.35, orbitSpeed: 0.12, mood: 'epic' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '前方中央是「碎星古遗迹」，有好几支黑曜巡逻队在附近游荡——撞上它们就会直接展开战棋遭遇战！',
    camera: { focus: 'ruins', distance: 21, pitchDeg: 24, yaw: -0.35, orbitSpeed: 0.08, mood: 'tense' },
  },
  {
    speaker: 'lyra',
    name: '莱拉',
    side: 'right',
    text: '东北山崖深处隐约透出紫金裂光，多半藏着一座远古秘境洞窟；打累了就回西边的旅人篝火休整。祝我们好运，艾什！',
    banner: 'BORDER WILDERNESS · 探索 3 座传说宝箱、4 支巡逻队与东北秘境古窟',
    camera: { focus: 'cave', distance: 20, pitchDeg: 24, yaw: 0.2, orbitSpeed: 0.08, mood: 'normal' },
  },
];
