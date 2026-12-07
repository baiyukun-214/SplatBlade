// Single-player save state & derived combat stats calculator (localStorage persisted).

import { ACHIEVEMENTS, STARTER_CARDS, type AchievementDef, type IngredientId, type MealBuff } from './AchievementData';
import { CHARACTERS, ITEMS, type CharacterId, type EquipSlot, type GearItem } from './StoryData';
import { INITIAL_CLOCK, readWorldClock, type WorldClockState } from '../world/WorldClock';
import type { PrologueRoute } from './PrologueInterlude';
import { readBridgeQuests, type BridgeQuestState } from './BridgeDistrictQuests';

const SAVE_KEY = 'splatblade_save_v1';

export type Loadout = Record<EquipSlot, string | null>;

export interface SaveData extends WorldClockState {
  version: 1;
  chapter: number;
  introSeen: boolean;
  prologueCleared: boolean;
  prologueRoute: PrologueRoute | null;
  prologueChoicePending: boolean;
  act1IntroSeen: boolean;
  act1Cleared: boolean;
  act2IntroSeen: boolean;
  act2Cleared: boolean;
  finaleIntroSeen: boolean;
  finaleCleared: boolean;
  storyChoice: 'purify' | 'absorb' | null;
  endingTag: 'crown' | 'shatter' | null;
  unlockedParty: CharacterId[];
  inventory: string[];
  loadouts: Record<CharacterId, Loadout>;
  victories: number;
  bestSpireFloor: number;
  memorialSeen: boolean;
  secretShrineUnlocked: boolean;
  secretShrineCleared: boolean;
  openedChests: string[];
  foundEasterEggs: string[];
  wildernessCaveCleared: boolean;
  wildernessRuinsSeen: boolean;
  wildernessCaveIntroSeen: boolean;
  bramForgeSidequestDone: boolean;
  hubTourSeen: boolean;
  wildernessTourSeen: boolean;
  forgeInscriptionDay: number | null;
  forgeInscriptionClaimed: boolean;
  rainMemorialCleared: boolean;
  bridgeQuests: BridgeQuestState;
  stardust: number;
  ingredients: Record<IngredientId, number>;
  activeMealBuff: MealBuff | null;
  weaponEnhanceLevel: Record<string, number>;
  ownedCards: string[];
  tavernWins: number;
  perfectMeals: number;
  darkMeals: number;
  perfectForges: number;
  unlockedAchievements: string[];
  claimedAchievements: string[];
}

export interface ComputedStats {
  maxHp: number;
  atk: number;
  atkMult: number;
  critChance: number;
  speedMult: number;
  cdMult: number;
  dmgReduce: number;
  slashPalette?: string[];
  hasDodgeHeal: boolean;
  hasStarfallSlam: boolean;
  skill2Mod: 'thunder_lance' | 'chain_lightning';
  skill3Mod: 'fire_tornado' | 'flame_pillar';
}

function defaultSave(): SaveData {
  return {
    ...INITIAL_CLOCK,
    version: 1,
    chapter: 0,
    introSeen: false,
    prologueCleared: false,
    prologueRoute: null,
    prologueChoicePending: false,
    act1IntroSeen: false,
    act1Cleared: false,
    act2IntroSeen: false,
    act2Cleared: false,
    finaleIntroSeen: false,
    finaleCleared: false,
    storyChoice: null,
    endingTag: null,
    unlockedParty: ['ash'],
    inventory: ['rust_greatsword', 'ash_mantle', 'ember_brooch', 'spell_ground_slam', 'spell_chain_lightning', 'spell_flame_pillar'],
    loadouts: {
      ash: {
        weapon: 'rust_greatsword',
        armor: 'ash_mantle',
        relic: 'ember_brooch',
        spell: 'spell_ground_slam',
      },
      lyra: {
        weapon: 'starlight_astrolabe',
        armor: null,
        relic: null,
        spell: 'spell_starfall_nova',
      },
      bram: {
        weapon: 'bram_warhammer',
        armor: null,
        relic: null,
        spell: null,
      },
      silas: { weapon: null, armor: null, relic: null, spell: null },
    },
    victories: 0,
    bestSpireFloor: 0,
    memorialSeen: false,
    secretShrineUnlocked: false,
    secretShrineCleared: false,
    openedChests: [],
    foundEasterEggs: [],
    wildernessCaveCleared: false,
    wildernessRuinsSeen: false,
    wildernessCaveIntroSeen: false,
    bramForgeSidequestDone: false,
    hubTourSeen: false,
    wildernessTourSeen: false,
    forgeInscriptionDay: null,
    forgeInscriptionClaimed: false,
    rainMemorialCleared: false,
    bridgeQuests: readBridgeQuests(),
    stardust: 60,
    ingredients: { starberry: 2, frost_shroom: 2, wild_meat: 2, dawn_spice: 2 },
    activeMealBuff: null,
    weaponEnhanceLevel: {},
    ownedCards: [...STARTER_CARDS],
    tavernWins: 0,
    perfectMeals: 0,
    darkMeals: 0,
    perfectForges: 0,
    unlockedAchievements: [],
    claimedAchievements: [],
  };
}

export class GameProgress {
  data: SaveData;

  constructor() {
    this.data = this.load();
  }

  private load(): SaveData {
    try {
      const raw = window.localStorage.getItem(SAVE_KEY);
      if (!raw) return defaultSave();
      const parsed = JSON.parse(raw) as Partial<SaveData>;
      if (parsed.version !== 1) return defaultSave();
      const base = defaultSave();
      const mergedInv = Array.from(new Set([...(parsed.inventory ?? base.inventory), 'spell_chain_lightning', 'spell_flame_pillar']));
      return {
        ...base,
        ...parsed,
        ...readWorldClock(parsed),
        prologueRoute: parsed.prologueRoute === 'rescue' || parsed.prologueRoute === 'orders' ? parsed.prologueRoute : null,
        prologueChoicePending: parsed.prologueChoicePending === true,
        storyChoice: parsed.storyChoice === 'purify' || parsed.storyChoice === 'absorb' ? parsed.storyChoice : null,
        forgeInscriptionDay: typeof parsed.forgeInscriptionDay === 'number' && Number.isSafeInteger(parsed.forgeInscriptionDay) && parsed.forgeInscriptionDay > 0
          ? parsed.forgeInscriptionDay : null,
        forgeInscriptionClaimed: parsed.forgeInscriptionClaimed === true,
        rainMemorialCleared: parsed.rainMemorialCleared === true,
        bridgeQuests: readBridgeQuests(parsed.bridgeQuests),
        stardust: typeof parsed.stardust === 'number' && Number.isFinite(parsed.stardust) ? Math.max(0, Math.floor(parsed.stardust)) : base.stardust,
        ingredients: { ...base.ingredients, ...(parsed.ingredients ?? {}) },
        activeMealBuff: parsed.activeMealBuff ?? null,
        weaponEnhanceLevel: { ...(parsed.weaponEnhanceLevel ?? {}) },
        ownedCards: Array.from(new Set([...STARTER_CARDS, ...(parsed.ownedCards ?? [])])),
        tavernWins: typeof parsed.tavernWins === 'number' ? parsed.tavernWins : 0,
        perfectMeals: typeof parsed.perfectMeals === 'number' ? parsed.perfectMeals : 0,
        darkMeals: typeof parsed.darkMeals === 'number' ? parsed.darkMeals : 0,
        perfectForges: typeof parsed.perfectForges === 'number' ? parsed.perfectForges : 0,
        foundEasterEggs: Array.isArray(parsed.foundEasterEggs) ? [...parsed.foundEasterEggs] : [],
        unlockedAchievements: Array.isArray(parsed.unlockedAchievements) ? [...parsed.unlockedAchievements] : [],
        claimedAchievements: Array.isArray(parsed.claimedAchievements) ? [...parsed.claimedAchievements] : [],
        inventory: mergedInv,
        loadouts: { ...base.loadouts, ...(parsed.loadouts ?? {}) },
      };
    } catch {
      return defaultSave();
    }
  }

  save(): void {
    try {
      window.localStorage.setItem(SAVE_KEY, JSON.stringify(this.data));
    } catch {
      // ignore quota/private-mode errors
    }
  }

  resetSave(): void {
    this.data = defaultSave();
    this.save();
  }

  hasPartyMember(id: CharacterId): boolean {
    return this.data.unlockedParty.includes(id);
  }

  unlockPartyMember(id: CharacterId): boolean {
    if (this.hasPartyMember(id)) return false;
    this.data.unlockedParty.push(id);
    this.save();
    return true;
  }

  grantItem(itemId: string): boolean {
    if (!ITEMS[itemId] || this.data.inventory.includes(itemId)) return false;
    this.data.inventory.push(itemId);
    this.save();
    return true;
  }

  equip(charId: CharacterId, itemId: string): boolean {
    const item = ITEMS[itemId];
    if (!item || !this.data.inventory.includes(itemId)) return false;
    if (item.owner && item.owner !== charId) return false;
    this.data.loadouts[charId][item.slot] = itemId;
    this.save();
    return true;
  }

  getEquippedItem(charId: CharacterId, slot: EquipSlot): GearItem | null {
    const id = this.data.loadouts[charId]?.[slot];
    return id ? (ITEMS[id] ?? null) : null;
  }

  get needsPrologueChoice(): boolean {
    return this.data.storyChoice === null && (this.data.prologueChoicePending || this.data.prologueCleared);
  }

  completePrologue(choice: 'purify' | 'absorb', reward: string, ingredient: IngredientId): void {
    if (!this.needsPrologueChoice || !ITEMS[reward]) return;
    const data = this.data;
    if (!data.prologueCleared) {
      data.prologueCleared = true;
      data.victories++;
      if (!data.unlockedParty.includes('lyra')) data.unlockedParty.push('lyra');
      const rewards = ['warden_emberblade', 'obsidian_plate', 'starlight_astrolabe', 'spell_starfall_nova'];
      data.inventory = [...new Set([...data.inventory, ...rewards])];
      data.stardust += 45;
      data.ingredients[ingredient]++;
      const buff = data.activeMealBuff;
      if (buff && --buff.remainingBattles <= 0) data.activeMealBuff = null;
    }
    if (!data.inventory.includes(reward)) data.inventory.push(reward);
    data.storyChoice = choice;
    data.prologueChoicePending = false;
    this.save();
  }

  grantAct1ClearRewards(): void {
    this.data.act1Cleared = true;
    this.data.victories++;
    this.unlockPartyMember('bram');
    this.grantItem('bram_warhammer');
    this.grantItem('forge_king_plate');
    this.grantItem('forge_soul_sigil');
    this.save();
  }

  grantAct2ClearRewards(): void {
    this.data.act2Cleared = true;
    this.data.victories++;
    this.unlockPartyMember('silas');
    this.grantItem('silas_frostblade');
    this.grantItem('frost_crest');
    this.save();
  }

  grantFinaleClearRewards(ending: 'crown' | 'shatter', rewardId: string): void {
    this.data.finaleCleared = true;
    this.data.endingTag = ending;
    this.data.victories++;
    this.grantItem(rewardId);
    this.save();
  }

  recordSpireFloor(floor: number): void {
    if (floor > (this.data.bestSpireFloor ?? 0)) {
      this.data.bestSpireFloor = floor;
      this.save();
    }
  }

  grantSecretShrineRewards(): void {
    this.data.secretShrineCleared = true;
    this.data.victories++;
    this.grantItem('astral_twinblade');
    this.save();
  }

  openChest(chestId: string, itemId: string): boolean {
    if (this.data.openedChests.includes(chestId)) return false;
    this.data.openedChests.push(chestId);
    this.grantItem(itemId);
    this.save();
    return true;
  }

  recordEasterEgg(eggId: string): boolean {
    if (this.data.foundEasterEggs.includes(eggId)) return false;
    this.data.foundEasterEggs.push(eggId);
    this.save();
    return true;
  }

  addStardust(delta: number): void {
    this.data.stardust = Math.max(0, Math.floor(this.data.stardust + delta));
    this.save();
  }

  addIngredient(id: IngredientId, delta = 1): void {
    const cur = this.data.ingredients[id] ?? 0;
    this.data.ingredients[id] = Math.max(0, cur + delta);
    this.save();
  }

  getWeaponLevel(weaponId: string): number {
    return Math.max(0, Math.min(5, this.data.weaponEnhanceLevel[weaponId] ?? 0));
  }

  enhanceWeapon(weaponId: string, cost: number, masterwork: boolean): number {
    const cur = this.getWeaponLevel(weaponId);
    if (cur >= 5) return cur;
    const actualCost = masterwork ? Math.ceil(cost * 0.5) : cost;
    if (this.data.stardust < actualCost) return cur;
    this.data.stardust -= actualCost;
    const next = cur + 1;
    this.data.weaponEnhanceLevel[weaponId] = next;
    if (masterwork) this.data.perfectForges++;
    this.save();
    return next;
  }

  setMealBuff(buff: MealBuff): void {
    this.data.activeMealBuff = { ...buff };
    this.save();
  }

  consumeMealBattle(): void {
    const buff = this.data.activeMealBuff;
    if (!buff) return;
    buff.remainingBattles--;
    if (buff.remainingBattles <= 0) this.data.activeMealBuff = null;
    this.save();
  }

  unlockCard(cardId: string): boolean {
    if (this.data.ownedCards.includes(cardId)) return false;
    this.data.ownedCards.push(cardId);
    this.save();
    return true;
  }

  checkAchievements(): AchievementDef[] {
    const newlyUnlocked: AchievementDef[] = [];
    for (const ach of ACHIEVEMENTS) {
      if (!this.data.unlockedAchievements.includes(ach.id) && ach.check(this.data)) {
        this.data.unlockedAchievements.push(ach.id);
        newlyUnlocked.push(ach);
      }
    }
    if (newlyUnlocked.length > 0) this.save();
    return newlyUnlocked;
  }

  claimAchievement(id: string): boolean {
    if (!this.data.unlockedAchievements.includes(id) || this.data.claimedAchievements.includes(id)) return false;
    const ach = ACHIEVEMENTS.find((a) => a.id === id);
    if (!ach) return false;
    this.data.claimedAchievements.push(id);
    this.data.stardust += ach.rewardStardust;
    if (ach.rewardCardId) this.unlockCard(ach.rewardCardId);
    this.save();
    return true;
  }

  getUnclaimedAchievementCount(): number {
    return this.data.unlockedAchievements.filter((id) => !this.data.claimedAchievements.includes(id)).length;
  }

  computeStats(charId: CharacterId): ComputedStats {
    const prof = CHARACTERS[charId];
    const loadout = this.data.loadouts[charId];
    let maxHp = prof.baseHp;
    let atk = prof.baseAtk;
    let crit = prof.baseCrit;
    let speedPct = 0;
    let cdReduce = 0;
    let dmgReduce = 0;
    let slashPalette: string[] | undefined;
    let hasDodgeHeal = false;
    let hasStarfallSlam = false;
    let skill2Mod: 'thunder_lance' | 'chain_lightning' = 'thunder_lance';
    let skill3Mod: 'fire_tornado' | 'flame_pillar' = 'fire_tornado';

    for (const slot of ['weapon', 'armor', 'relic', 'spell'] as const) {
      const id = loadout?.[slot];
      const item = id ? ITEMS[id] : undefined;
      if (!item) continue;
      maxHp += item.stats.hp ?? 0;
      atk += item.stats.atk ?? 0;
      crit += item.stats.crit ?? 0;
      if (slot === 'weapon' && id) {
        const enh = this.getWeaponLevel(id);
        atk += enh * 4;
        crit += enh * 2;
      }
      speedPct += item.stats.speed ?? 0;
      cdReduce += item.stats.cdReduce ?? 0;
      dmgReduce += item.stats.dmgReduce ?? 0;
      if (item.slashPalette) slashPalette = item.slashPalette;
      if (item.passive === 'dodge_heal') hasDodgeHeal = true;
      if (item.passive === 'starfall_slam') hasStarfallSlam = true;
      if (item.passive === 'chain_lightning') skill2Mod = 'chain_lightning';
      if (item.passive === 'flame_pillar') skill3Mod = 'flame_pillar';
    }

    return {
      maxHp,
      atk,
      atkMult: atk / prof.baseAtk,
      critChance: Math.min(85, crit),
      speedMult: 1 + speedPct / 100,
      cdMult: Math.max(0.45, 1 - cdReduce / 100),
      dmgReduce: Math.min(0.55, dmgReduce / 100),
      slashPalette,
      hasDodgeHeal,
      hasStarfallSlam,
      skill2Mod,
      skill3Mod,
    };
  }
}
