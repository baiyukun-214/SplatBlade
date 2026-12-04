import { KINGDOM_LANDMARKS } from '../authoring/kingdomLayout';
import { CITY_DISTRICTS } from './CityDistricts';
import type { WorldClockState } from './WorldClock';

export type ScheduledNpc = 'bram' | 'lyra' | 'sera' | 'informant';

export interface NpcStop {
  area: 'hub' | 'hub_market' | 'hub_observatory';
  x: number;
  z: number;
  yaw: number;
  place: string;
}

type TimeOfDay = WorldClockState['timeOfDay'];

const marketDistrict = CITY_DISTRICTS.hub_market;
const observatoryDistrict = CITY_DISTRICTS.hub_observatory;

const forge: NpcStop = { area: 'hub', x: KINGDOM_LANDMARKS.smithyPos.x + 3.35, z: KINGDOM_LANDMARKS.smithyPos.z + 2.25, yaw: -0.35, place: '王都铁匠铺' };
const tavern: NpcStop = { area: 'hub_market', ...marketDistrict.tavern, yaw: 1.1, place: '市集酒馆门廊' };
const fountain: NpcStop = { area: 'hub', ...KINGDOM_LANDMARKS.lyraPos, yaw: Math.PI * 0.15, place: '晨星喷泉' };
const observatory: NpcStop = { area: 'hub_observatory', ...observatoryDistrict.starView, yaw: 0.46, place: '观星台' };
const temple: NpcStop = { area: 'hub_observatory', ...observatoryDistrict.temple, yaw: Math.PI, place: '圣殿' };
const southGate: NpcStop = { area: 'hub', x: 3.0, z: 18.3, yaw: 0.4, place: '王都南门' };
const market: NpcStop = { area: 'hub_market', x: 3.0, z: 4.6, yaw: 0.38, place: '市集入口' };
const alley: NpcStop = { area: 'hub_market', ...marketDistrict.alley, yaw: -0.45, place: '市集后巷' };

const SCHEDULE: Record<ScheduledNpc, Partial<Record<TimeOfDay, NpcStop>>> = {
  bram: { dawn: forge, noon: forge, dusk: forge, night: tavern },
  lyra: { dawn: fountain, noon: fountain, dusk: fountain, night: observatory },
  sera: { dawn: temple, noon: temple, dusk: southGate, night: market },
  informant: { night: alley },
};

export function getNpcStop(npc: ScheduledNpc, timeOfDay: TimeOfDay): NpcStop | null {
  return SCHEDULE[npc][timeOfDay] ?? null;
}

type ForgeCommissionProgress = {
  forgeInscriptionDay: number | null;
  forgeInscriptionClaimed: boolean;
};

export function getForgeCommissionState(
  clock: Pick<WorldClockState, 'day' | 'timeOfDay'>,
  progress: ForgeCommissionProgress,
): 'available' | 'waiting' | 'ready' | 'claimed' | 'closed' {
  if (progress.forgeInscriptionClaimed) return 'claimed';
  if (progress.forgeInscriptionDay == null) {
    return clock.timeOfDay === 'dawn' || clock.timeOfDay === 'noon' ? 'available' : 'closed';
  }
  return clock.day > progress.forgeInscriptionDay && clock.timeOfDay === 'dawn' ? 'ready' : 'waiting';
}

export function isRainMemorialAvailable(clock: WorldClockState, cleared: boolean): boolean {
  return !cleared && clock.timeOfDay === 'night' && clock.weather === 'rain';
}
