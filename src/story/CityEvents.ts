import type { DialogueLine } from './StoryData';

export const FORGE_COMMISSION_ACCEPT: DialogueLine[] = [
  {
    speaker: 'bram', name: '布拉姆', side: 'right',
    text: '军务部让我铸新扣，把旧印都磨毛。我想私下留一枚。团长，搭把手，把这块布按在砧上。',
    camera: { focus: 'bram', distance: 12, pitchDeg: 24, yaw: 0.75, orbitSpeed: 0 },
  },
  {
    speaker: 'bram', name: '布拉姆', side: 'right',
    text: '炉火至少要过一夜才能退。明天黎明来，或者你哪天醒得够早。我要你亲手把扣从灰里剥出来。',
    camera: { focus: 'smithy', distance: 14, pitchDeg: 25, yaw: 0.68, orbitSpeed: 0 },
    cues: [{ at: 0.34, kind: 'sound', sound: 'strike' }],
    hold: 0.6,
  },
];

export const FORGE_COMMISSION_WAIT: DialogueLine[] = [
  {
    speaker: 'bram', name: '布拉姆', side: 'right',
    text: '扣还在灰里。明早等天刚泛白再来，要是睡过头，就等下一次黎明。',
    camera: { focus: 'bram', distance: 13, pitchDeg: 24, orbitSpeed: 0 },
  },
];

export const FORGE_COMMISSION_REWARD: DialogueLine[] = [
  {
    speaker: 'bram', name: '布拉姆', side: 'right',
    text: '用手拨开。小心烫……看见没有？外头是新铸的扣，里面那几个字，还是你当年亲手打的。',
    camera: { focus: 'bram', distance: 12, pitchDeg: 23, yaw: 0.72, orbitSpeed: 0 },
    cues: [{ kind: 'face', actor: 'bram', target: 'ash' }, { at: 0.36, kind: 'sound', sound: 'chime' }],
    hold: 0.75,
  },
  {
    speaker: 'ash', name: '艾什', side: 'left',
    text: '「最后一人过门」。我答应过的人里，还有谁活着？等你有空，带我去见他们。',
    banner: '获得「晨锻誓扣」',
    camera: { focus: 'ash', distance: 11, pitchDeg: 22, yaw: 0.63, orbitSpeed: 0 },
  },
];

export const RAIN_MEMORIAL_INTRO: DialogueLine[] = [
  {
    speaker: 'narrator', name: '雨中的纪念碑', side: 'center',
    text: '雨水流过纪念碑的凿痕。地面多出一双湿脚印，走到碑前就断了。',
    camera: { focus: 'memorial', distance: 12, pitchDeg: 22, yaw: 1.42, orbitSpeed: 0, fov: 25, mood: 'flashback' },
    cues: [{ kind: 'music', theme: 'none' }, { at: 0.32, kind: 'sound', sound: 'chime' }],
    hold: 0.8,
  },
  {
    speaker: 'narrator', name: '守夜人的残影', side: 'center',
    text: '我替人守着最后一扇门。关门的人走了，等门的人还在。带剑的，你愿不愿意站过来？',
    camera: { focus: 'memorial', distance: 11, pitchDeg: 20, yaw: 1.15, orbitSpeed: 0, fov: 23, lift: 0.3, mood: 'tense' },
    cues: [{ at: 0.3, kind: 'flash', intensity: 0.36 }, { at: 0.43, kind: 'sound', sound: 'rumble' }],
    hold: 0.85,
  },
  {
    speaker: 'ash', name: '艾什', side: 'left',
    text: '我记得在哪儿站。你先把灯举高一点，给后面的人照路。',
    camera: { focus: 'ash', distance: 11, pitchDeg: 20, yaw: 0.94, orbitSpeed: 0 },
    cues: [{ kind: 'pose', actor: 'ash', pose: 'draw' }, { at: 0.22, kind: 'sound', sound: 'strike' }],
    hold: 0.7,
  },
];

export const RAIN_MEMORIAL_VICTORY: DialogueLine[] = [
  {
    speaker: 'narrator', name: '守夜人的残影', side: 'center',
    text: '灯里有什么东西终于熄了。湿脚印重新出现在门槛外，一步一步向街尽头延伸。',
    camera: { focus: 'ash', distance: 15, pitchDeg: 24, orbitSpeed: 0, mood: 'flashback' },
    cues: [{ kind: 'music', theme: 'none' }, { at: 0.36, kind: 'sound', sound: 'chime' }],
    hold: 0.75,
  },
  {
    speaker: 'ash', name: '艾什', side: 'left',
    text: '他把守夜的印留了下来。找张纸，把灯下那些名字再拓一次吧。',
    banner: '获得「雨夜守印」',
    camera: { focus: 'ash', distance: 11, pitchDeg: 21, orbitSpeed: 0, fov: 24 },
  },
];

export const MARKET_INFORMANT_DIALOGUE: DialogueLine[] = [
  {
    speaker: 'narrator', name: '后巷的线人', side: 'center',
    text: '我曾替议会送过两份报丧的帖子。三年了，纪念碑上一份名字也没见着。有人说下雨的晚上，那些名字会自己回来。',
  },
];

export const SERA_GATE_DIALOGUE: DialogueLine[] = [
  {
    speaker: 'narrator', name: '塞拉', side: 'center',
    text: '南门快换岗了。我等最后一辆摊车过去才走。每次看他们出城，我都数到最后一个。',
  },
];

export const SERA_MARKET_DIALOGUE: DialogueLine[] = [
  {
    speaker: 'narrator', name: '塞拉', side: 'center',
    text: '摊主嫌夜巡的靴声吵，叫我走里巷。那里有两家总给失踪的人留饭。我走得慢一点，免得把他们惊动。',
  },
];

export const SERA_OBSERVATORY_DIALOGUE: DialogueLine[] = [
  {
    speaker: 'narrator', name: '塞拉', side: 'center',
    text: '这里收着三年前最后一班守门人的灯。谁来借我都登记。急着搬走它的人，一个也不肯写自己的名字。',
  },
];

export const LYRA_OBSERVATORY_DIALOGUE: DialogueLine[] = [
  {
    speaker: 'lyra', name: '莱拉', side: 'right',
    text: '星盘记下了那一夜的星位。我把时间拨回去看过三次，有一颗星的位置每次都对不上。你来看看，偏的方向像不像钟楼。',
    camera: { focus: 'lyra', distance: 12, pitchDeg: 22, yaw: 0.68, orbitSpeed: 0, fov: 27 },
    cues: [{ kind: 'pose', actor: 'lyra', pose: 'cast' }],
    hold: 0.65,
  },
];

export const BRAM_TAVERN_DIALOGUE: DialogueLine[] = [
  {
    speaker: 'bram', name: '布拉姆', side: 'right',
    text: '炉上还温着。夜里去掀开，火就又喘上来了。酒放这儿，你想问那扇门的事，我今晚还能再说一遍。',
    camera: { focus: 'bram', distance: 12, pitchDeg: 23, yaw: 0.78, orbitSpeed: 0 },
  },
];
