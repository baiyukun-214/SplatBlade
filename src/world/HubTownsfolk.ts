// Living-city outdoor townsfolk for Dawnstar Citadel (hub) synchronized with WorldClock.
// Daytime: Luna plays by the central fountain, Renn drills by the east training yard,
// Martha dries herbs near the SE market shop, and Lucian plays lute along the plaza.
// Nighttime: townsfolk return indoors (e.g. Luna in sw_cottage, Lucian in west_tavern).

import * as THREE from 'three';
import { kingdomFloorY } from '../authoring/kingdomLayout';
import type { NpcSpeakerId } from '../story/StoryData';
import type { TimeOfDay } from './WorldClock';
import { tryLoadHdGlbActor, type HdGlbActor } from './HdGlbActor';

export interface HubTownsfolkSpec {
  id: NpcSpeakerId;
  name: string;
  role: string;
  x: number;
  z: number;
  yaw: number;
  height: number;
  schedule: 'day' | 'night' | 'always';
  greeting: string;
  chatter: readonly string[];
}

const HUB_TOWNSFOLK_SPECS: readonly HubTownsfolkSpec[] = [
  {
    id: 'luna',
    name: '露娜',
    role: '抱着星灯的小女孩',
    x: 2.8,
    z: -2.6,
    yaw: -0.5,
    height: 1.42,
    schedule: 'day',
    greeting: '大哥哥！白天的喷泉水花里会映出小星星哦！等天黑我就回西南边的小屋帮妈妈点星灯啦！',
    chatter: [
      '喷泉水花里有星星在闪！',
      '银发大哥哥，你刚才挥剑的样子好帅呀！',
      '等天黑我就要回家帮妈妈点星灯啦！',
    ],
  },
  {
    id: 'renn',
    name: '雷恩',
    role: '王都近卫队长',
    x: 10.6,
    z: -4.4,
    yaw: -1.1,
    height: 1.98,
    schedule: 'day',
    greeting: '演武场木桩随时开放。记住，把敌人击退撞上石柱才是战棋里最省力的破防手段！',
    chatter: [
      '重心沉下去！把敌人撞上石柱才是真本事！',
      '演武场木桩随时可以试招，别偷懒。',
      '近卫团今天巡逻一切正常。',
    ],
  },
  {
    id: 'martha',
    name: '玛莎婆婆',
    role: '王都草药与炼金师',
    x: 8.2,
    z: 12.6,
    yaw: -0.8,
    height: 1.8,
    schedule: 'day',
    greeting: '日头正好，我搬了些熏衣星草出来晒晒。出征前记得进后面的草药铺看看药水呀，孩子。',
    chatter: [
      '刚晒好的熏衣星草，闻着真舒心！',
      '孩子，出征前记得进铺子里看看药水呀。',
      '今天的日头正好，适合晒星露果。',
    ],
  },
  {
    id: 'lucian',
    name: '卢西恩',
    role: '王都吟游诗人',
    x: -3.6,
    z: 3.2,
    yaw: 0.7,
    height: 1.84,
    schedule: 'day',
    greeting: '白天在广场找找灵感，晚上我就去碎星酒馆弹新编的《熔核谣》——到时候一定来捧场！',
    chatter: [
      '♪ 晨星照耀古老石桥，银发骑士归来之时… ♪',
      '晚上去碎星酒馆听我唱新编的《熔核谣》吧！',
    ],
  },
];

interface LoadedTownsfolk {
  spec: HubTownsfolkSpec;
  actor: HdGlbActor;
  chatterCd: number;
}

export class HubTownsfolk {
  readonly group = new THREE.Group();
  private entries: LoadedTownsfolk[] = [];
  private loaded = false;

  constructor() {
    this.group.name = 'HubTownsfolk';
    this.group.visible = false;
  }

  async init(): Promise<void> {
    if (this.loaded) return;
    this.loaded = true;
    const results = await Promise.all(
      HUB_TOWNSFOLK_SPECS.map(async (spec) => {
        const actor = await tryLoadHdGlbActor(spec.id, spec.height);
        return actor ? { spec, actor, chatterCd: 4 + Math.random() * 4 } : null;
      }),
    );
    for (const item of results) {
      if (!item) continue;
      const y = kingdomFloorY(item.spec.x, item.spec.z);
      item.actor.root.position.set(item.spec.x, y, item.spec.z);
      item.actor.root.rotation.y = item.spec.yaw;
      this.group.add(item.actor.root);
      this.entries.push(item);
    }
  }

  update(
    dt: number,
    inHubOutdoor: boolean,
    timeOfDay: TimeOfDay,
    playerPos: THREE.Vector3,
    onChatter: (text: string) => void,
  ): void {
    this.group.visible = inHubOutdoor;
    if (!inHubOutdoor) return;
    const isNight = timeOfDay === 'night';

    for (const entry of this.entries) {
      const visible =
        entry.spec.schedule === 'always' ||
        (entry.spec.schedule === 'day' && !isNight) ||
        (entry.spec.schedule === 'night' && isNight);
      entry.actor.root.visible = visible;
      if (!visible) continue;
      entry.actor.update(dt);

      if (entry.chatterCd > 0) entry.chatterCd -= dt;
      const d = Math.hypot(playerPos.x - entry.spec.x, playerPos.z - entry.spec.z);
      if (d < 4.2 && entry.chatterCd <= 0) {
        const line = entry.spec.chatter[Math.floor(Math.random() * entry.spec.chatter.length)];
        onChatter(`${entry.spec.name}：${line}`);
        entry.chatterCd = 18;
      }
    }
  }

  findNear(playerPos: THREE.Vector3, radius = 2.45): HubTownsfolkSpec | null {
    if (!this.group.visible) return null;
    for (const entry of this.entries) {
      if (!entry.actor.root.visible) continue;
      if (Math.hypot(playerPos.x - entry.spec.x, playerPos.z - entry.spec.z) <= radius) {
        return entry.spec;
      }
    }
    return null;
  }

  dispose(): void {
    for (const entry of this.entries) entry.actor.dispose();
    this.entries = [];
  }
}
