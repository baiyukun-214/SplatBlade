// A lamp survey in the plaza leads to the missing ferry manifest in the market.
import type { GameProgress, SaveData } from './GameProgress';
import type { DialogueChoice, DialogueLine } from './StoryData';
import type { ChapterId } from '../world/ChapterData';

const LAMP_STEPS = ['new', 'survey', 'checked_ferry', 'checked_gate', 'surveyed', 'ferry', 'gate'] as const;
const REGISTRY_STEPS = ['new', 'search', 'matched', 'posted', 'sealed'] as const;
type LampStep = typeof LAMP_STEPS[number];
type RegistryStep = typeof REGISTRY_STEPS[number];
export interface BridgeQuestState { lamps: LampStep; registry: RegistryStep }

export function readBridgeQuests(saved?: Partial<BridgeQuestState> | null): BridgeQuestState {
  const lamps = LAMP_STEPS.find(step => step === saved?.lamps) ?? 'new';
  const registry = (lamps === 'ferry' || lamps === 'gate')
    ? REGISTRY_STEPS.find(step => step === saved?.registry) ?? 'new' : 'new';
  return { lamps, registry };
}

const POINT_LABELS = {
  bridge_lamplighter: '与掌灯人阿榛交谈',
  bridge_registrar: '与登记员砚秋交谈',
  bridge_ferry_lamp: '察看渡船灯',
  bridge_gate_lamp: '察看门楼灯',
  bridge_counterfoil: '察看卸货处的旧船票夹',
};
export type BridgeQuestPoint = keyof typeof POINT_LABELS;

export function isBridgeQuestPoint(id: string | null): id is BridgeQuestPoint {
  return id !== null && Object.hasOwn(POINT_LABELS, id);
}

export function getBridgeQuestPrompt(id: BridgeQuestPoint, { bridgeQuests: q }: SaveData): string {
  if (id === 'bridge_lamplighter' && q.lamps === 'surveyed') return '告诉阿榛先给哪边点灯';
  if (id === 'bridge_registrar' && q.registry === 'matched') return '把两半船票交给砚秋';
  if (id === 'bridge_counterfoil' && q.registry === 'search') return '比对夹中的旧船票';
  return POINT_LABELS[id];
}

export interface BridgeQuestInteraction {
  script: DialogueLine[];
  onChoice?: (choice: DialogueChoice) => void;
  onComplete?: () => void;
}

function line(name: string, text: string): DialogueLine {
  return { speaker: 'narrator', name, side: 'center', text };
}

const KEEPER = '掌灯人 · 阿榛';
const CLERK = '登记员 · 砚秋';
const LIGHT_TITLE = '第一盏灯';
const ROLL_TITLE = '船票的另一半';

const LIGHT_CHOICES: DialogueChoice[] = [
  { label: '先给渡船点灯', sub: '让船先进港，船家送来星露果和霜雪菌各 2 份。', choiceTag: 'ferry', followUp: [
    { ...line(KEEPER, '看，那头晃了两下，是船老大的回灯。果子和菌子是她托我留的。她说船上还有张旧票，要我带给市集的砚秋。'), banner: '星露果 ×2 · 霜雪菌 ×2' },
  ] },
  { label: '先给门楼点灯', sub: '让队伍先过门，守门人付 30 星尘添作路费。', choiceTag: 'gate', followUp: [
    { ...line(KEEPER, '瞧见没有？最后那辆小车也过了。守门人送来路费，还从门缝里拾了半张旧票，让你去市集找砚秋。'), banner: '星尘 +30' },
  ] },
];

const ROLL_CHOICES: DialogueChoice[] = [
  { label: '把船次贴到告示板', sub: '让家属照着票角来相认。卸货的人送 2 份荒野鲜肉和 2 份晨星香料。', choiceTag: 'posted', followUp: [
    { ...line(CLERK, '我只抄船次，让认得票角的人自己开口。第一张揭下去，天亮我就再贴一张。食材是卸货班大家凑的。'), banner: '荒野鲜肉 ×2 · 晨星香料 ×2' },
  ] },
  { label: '封入登记册，凭票查阅', sub: '只让拿着另一半船票的人翻看原页。登记处付抄录费 45 星尘。', choiceTag: 'sealed', followUp: [
    { ...line(CLERK, '把票夹在这页，封蜡交给我。谁拿着对得上的半张来，我就亲手拆给他看。这是登记处拨的抄录费。'), banner: '星尘 +45' },
  ] },
];

function lightsDone(q: BridgeQuestState): boolean {
  return q.lamps === 'ferry' || q.lamps === 'gate';
}

function keeperInteraction(progress: GameProgress): BridgeQuestInteraction {
  const q = progress.data.bridgeQuests;
  if (q.lamps === 'new') return {
    script: [line(KEEPER, '这盏母灯只够点亮一处。西南的渡船灯等船靠岸，东南的门楼灯等人过门。替我看看灯底压着什么，再回来拿火。')],
    onComplete: () => {
      if (q.lamps !== 'new') return;
      q.lamps = 'survey';
      progress.save();
    },
  };
  if (q.lamps === 'surveyed') return {
    script: [{ ...line(KEEPER, '一边是等潮的船，一边是抱孩子排队的人。先把这根灯捻送给谁？'), choices: LIGHT_CHOICES }],
    onChoice: ({ choiceTag }) => {
      if (q.lamps !== 'surveyed' || (choiceTag !== 'ferry' && choiceTag !== 'gate')) return;
      q.lamps = choiceTag;
      if (choiceTag === 'ferry') {
        progress.data.ingredients.starberry += 2;
        progress.data.ingredients.frost_shroom += 2;
      } else progress.data.stardust += 30;
      progress.save();
    },
  };
  if (lightsDone(q)) {
    const news = q.registry === 'posted' ? '市集卸货处有人把两只半票钉在一块儿。我明早多带几枚钉子。'
      : q.registry === 'sealed' ? '昨晚有人攥着半票问路。我送她到登记桌，站在门外替她提灯。'
      : '那半张旧票交给市集的砚秋了。从广场西侧进市集，进门左手就是她的桌。';
    return { script: [line(KEEPER, news)] };
  }
  const hint = q.lamps === 'checked_ferry' ? '东南的门楼灯还没看。'
    : q.lamps === 'checked_gate' ? '西南的渡船灯还没看。' : '两盏都在广场南边，渡船灯靠西，门楼灯靠东。';
  return { script: [line(KEEPER, hint + '两边的消息都听清了，我才敢递火。')] };
}

function lampInteraction(ferry: boolean, progress: GameProgress): BridgeQuestInteraction {
  const q = progress.data.bridgeQuests;
  const name = ferry ? '渡船灯' : '门楼灯';
  if (lightsDone(q)) {
    const lit = q.lamps === (ferry ? 'ferry' : 'gate');
    const text = ferry
      ? (lit ? '灯下靠着两根湿船篙。第一班渡船已经进港。' : '一只船还系在对岸。船家把白布绑上篙头，等下一班灯。')
      : (lit ? '门楼应了三声铃。缠白绳的小车已经过门，车辙一路往城里去。' : '守门人把队伍引到檐下。他把头一张号牌留给了抱孩子的妇人。');
    return { script: [line(name, text)] };
  }
  const ownStep = ferry ? 'checked_ferry' : 'checked_gate';
  const otherStep = ferry ? 'checked_gate' : 'checked_ferry';
  const survey = q.lamps === 'survey' || q.lamps === otherStep;
  const text = ferry ? '铜夹下压着一小截湿缆绳。船家等着把最后两筐药材运进来，退潮就得再等半日。'
    : '白绳上系着三张号牌。最后那张画了只歪歪的小手，门外还有一户人家抱着孩子。';
  return {
    script: [line(name, text + (survey ? (q.lamps === otherStep ? ' 两盏灯都看过了，回去找阿榛。' : ' 把这条消息记下来。') : ''))],
    onComplete: survey ? () => {
      if (q.lamps === 'survey') q.lamps = ownStep;
      else if (q.lamps === otherStep) q.lamps = 'surveyed';
      else return;
      progress.save();
    } : undefined,
  };
}

function registrarInteraction(progress: GameProgress): BridgeQuestInteraction {
  const q = progress.data.bridgeQuests;
  if (!lightsDone(q)) return { script: [line(CLERK, '三年前的船票都夹在卸货处。先去中央广场问问阿榛，那夜是谁传的灯。')] };
  if (q.registry === 'new') {
    const lead = q.lamps === 'ferry' ? '第一班渡船捎来半张旧票。摸摸这两个豁口，再看蓝印里那截燕尾。'
      : '守门人从车底拾了半张票。撕边有两个豁口，朱印里露着半个门环。';
    return {
      script: [line(CLERK, lead + '上头写着「末班」，登记册上这一行却空着。带上它，去市集北侧卸货处翻翻旧船票夹，看看哪一道撕口能合上。')],
      onComplete: () => {
        if (q.registry !== 'new') return;
        q.registry = 'search';
        progress.save();
      },
    };
  }
  if (q.registry === 'search') return { script: [line(CLERK, '沿市集往北走，卸货处有只铁夹。' + (q.lamps === 'ferry'
    ? '记住，两个豁口，蓝印燕尾。' : '记住，两个豁口，朱印门环。'))] };
  if (q.registry === 'matched') return {
    script: [{ ...line(CLERK, '拼起来了。「末班，十二人到岸。」三年前有人把这行从册上刮了。我能把船次贴出去，也能把原票封在这里，等家属带票来。'), choices: ROLL_CHOICES }],
    onChoice: ({ choiceTag }) => {
      if (q.registry !== 'matched' || (choiceTag !== 'posted' && choiceTag !== 'sealed')) return;
      q.registry = choiceTag;
      if (choiceTag === 'posted') {
        progress.data.ingredients.wild_meat += 2;
        progress.data.ingredients.dawn_spice += 2;
      } else progress.data.stardust += 45;
      progress.save();
    },
  };
  return { script: [line(CLERK, q.registry === 'posted'
    ? '有人在告示板上添了一行小字：「娘，我记得那条船。」我给那行字空出了地方。'
    : '今天来了个带半张票的老人。我把封蜡启开，他在那一页前坐了很久。')] };
}

function counterfoilInteraction(progress: GameProgress): BridgeQuestInteraction {
  const q = progress.data.bridgeQuests;
  if (q.registry !== 'search') {
    const text = q.registry === 'posted' ? '卸货班把「末班，十二人到岸」抄在票夹旁。纸角压着一块圆河石。'
      : q.registry === 'sealed' ? '旧船票已经收进登记册。票夹里留着一张便条：「持票可向砚秋查阅。」'
      : q.registry === 'matched' ? '印记和撕口都对上了。把拼好的船票带回入口的登记桌。' : '铁夹里收着成叠的半票，撕口长短各异。';
    return { script: [line('卸货处 · 旧船票夹', text)] };
  }
  const ferry = q.lamps === 'ferry';
  const match = ferry ? 'ticket_boat' : 'ticket_gate';
  const evidence = ferry ? '手里的票有两个豁口，蓝印上留着一截燕尾。' : '手里的票有两个豁口，朱印上留着半个门环。';
  const tickets = [
    { choiceTag: 'ticket_goods', label: '取右侧窄票', sub: '撕边只缺一角。蓝墨里有半片燕翼。', mismatch: '蓝燕印是渡口常用的货印，这道斜口却接不上手里的两个豁口。' },
    { choiceTag: 'ticket_gate', label: '取中间厚票', sub: '撕边有两齿。红纸角印着半圆铜环。', mismatch: '两道豁口虽然合上，门环上的朱砂和手里那截蓝燕尾却对不到一起。' },
    { choiceTag: 'ticket_boat', label: '取左侧薄票', sub: '撕边有两齿。纸角透出半片蓝燕翼。', mismatch: '撕边合上了，蓝色燕翼拼不出手里那枚朱红门环。' },
  ] as const;
  const name = '卸货处 · 旧船票夹';
  const choices: DialogueChoice[] = tickets.map(ticket => ({
    choiceTag: ticket.choiceTag, label: ticket.label, sub: ticket.sub,
    followUp: [ticket.choiceTag === match
      ? { ...line(name, '两齿扣合，整枚印正好骑在那条细缝上！你揭开折角，看见留底的四个小字：「十二到岸」。带回去给砚秋。'), banner: '已核对 · 末班船票' }
      : line(name, ticket.mismatch + ' 另挑一张试试。')],
  }));
  return {
    script: [{ ...line(name, evidence + '铁夹下排着三张存根。取哪一张来拼？'), choices }],
    onChoice: ({ choiceTag }) => {
      if (q.registry !== 'search' || choiceTag !== match) return;
      q.registry = 'matched';
      progress.save();
    },
  };
}

export function getBridgeQuestInteraction(id: BridgeQuestPoint, progress: GameProgress): BridgeQuestInteraction {
  switch (id) {
    case 'bridge_lamplighter': return keeperInteraction(progress);
    case 'bridge_registrar': return registrarInteraction(progress);
    case 'bridge_ferry_lamp': return lampInteraction(true, progress);
    case 'bridge_gate_lamp': return lampInteraction(false, progress);
    case 'bridge_counterfoil': return counterfoilInteraction(progress);
  }
}

export function getBridgeQuestGuide(chapter: ChapterId, q: BridgeQuestState): { title: string; step: string; active: boolean } | null {
  if (chapter !== 'hub' && chapter !== 'hub_market') return null;
  const title = '委托 · ' + (lightsDone(q) ? ROLL_TITLE : LIGHT_TITLE);
  if (!lightsDone(q)) {
    if (chapter !== 'hub' && q.lamps === 'new') return null;
    let step = '到中央广场找掌灯人阿榛。';
    if (q.lamps === 'survey') step = '查看广场西南的渡船灯和东南的门楼灯。';
    if (q.lamps === 'checked_gate') step = '到广场西南查看渡船灯。';
    if (q.lamps === 'checked_ferry') step = '到广场东南查看门楼灯。';
    if (q.lamps === 'surveyed') step = '回到中央广场找阿榛，决定先点哪盏灯。';
    return { title, step, active: q.lamps !== 'new' };
  }
  if (q.registry === 'posted' || q.registry === 'sealed') return null;
  let step = '去市集入口西侧的登记桌找砚秋。';
  if (q.registry === 'search') step = '到市集北侧卸货处比对旧船票。';
  if (q.registry === 'matched') step = '回市集入口向砚秋交还船票。';
  if (chapter === 'hub') step = '从广场西侧进市集。' + step;
  return { title, step, active: q.registry !== 'new' };
}
