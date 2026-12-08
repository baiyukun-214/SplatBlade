// Owns the scene, renderer, multi-chapter Story/Hub/Party/Equipment flow,
// Boss Rush combat loop, AI Companion Lyra, Dual Link Burst, VFX, HUD, and audio.

import * as THREE from 'three';
import { AudioSynth } from '../core/AudioSynth';
import { BgmSynth, type BgmTheme } from '../core/BgmSynth';
import { Input } from '../core/Input';
import { Loop } from '../core/Loop';
import { Boss, BOSS_RADIUS, type BossCallbacks } from '../entities/Boss';
import { BramCompanion } from '../entities/BramCompanion';
import { Companion } from '../entities/Companion';
import { MinionWaveManager } from '../entities/Minions';
import { Player, PLAYER_TUNING, type Bounds } from '../entities/Player';
import { ProjectilePool } from '../entities/Projectiles';
import { SilasCompanion } from '../entities/SilasCompanion';
import { frameIllustratedActors, type SpriteLightingEnv } from '../render/Hd2dSpriteActor';
import { ExplorationAtmosphere } from '../render/ExplorationAtmosphere';
import { PixelRenderer } from '../render/PixelRenderer';
import { shadeUniforms } from '../render/SplatShade';
import { settings } from '../settings';
import { INGREDIENTS, type IngredientId } from '../story/AchievementData';
import { GameProgress, type ComputedStats } from '../story/GameProgress';
import { CutsceneDirector } from '../story/CutsceneDirector';
import {
  BRAM_TAVERN_DIALOGUE, FORGE_COMMISSION_ACCEPT, FORGE_COMMISSION_REWARD, FORGE_COMMISSION_WAIT,
  LYRA_OBSERVATORY_DIALOGUE, MARKET_INFORMANT_DIALOGUE, RAIN_MEMORIAL_INTRO, RAIN_MEMORIAL_VICTORY,
  SERA_GATE_DIALOGUE, SERA_MARKET_DIALOGUE, SERA_OBSERVATORY_DIALOGUE,
} from '../story/CityEvents';
import { OpeningCgOverlay } from '../story/OpeningCgOverlay';
import { PrologueEstablishing, PROLOGUE_ESTABLISHING_SHOTS } from '../story/PrologueEstablishing';
import { PrologueInterlude, type PrologueRoute } from '../story/PrologueInterlude';
import { ITEMS, PROLOGUE_CORE_CHOICE, PROLOGUE_INTRO_SCRIPT, PROLOGUE_VICTORY_SCRIPT, type CutsceneFocus, type DialogueLine } from '../story/StoryData';
import { CameraRig } from '../systems/CameraRig';
import { DeployModal } from '../tactics/DeployModal';
import {
  BlessingModal,
  generateSpireEncounter,
  getSpireFloorPalette,
  rollBlessingChoices,
  type BlessingId,
} from '../tactics/RogueliteSpire';
import { TacticsEngine } from '../tactics/TacticsEngine';
import { AchievementModal } from '../ui/AchievementModal';
import { BattleHud } from '../ui/BattleHud';
import { CampCookingModal } from '../ui/CampCookingModal';
import { ForgeQteModal } from '../ui/ForgeQteModal';
import { QuestTracker } from '../ui/QuestTracker';
import { BRIDGE_CITY_SITES, BridgeCitySet } from '../world/BridgeCitySet';
import { getBridgeQuestInteraction, getBridgeQuestPrompt, isBridgeQuestPoint, type BridgeQuestPoint } from '../story/BridgeDistrictQuests';
import { ScreenFade } from '../ui/ScreenFade';
import { ChapterMapModal } from '../ui/ChapterMapModal';
import { DevPanel } from '../ui/DevPanel';
import { DialogueOverlay, type DialogueCallbacks } from '../ui/DialogueOverlay';
import { EquipmentModal } from '../ui/EquipmentModal';
import { TicketMatchDialog } from '../ui/TicketMatchDialog';
import { TavernCardModal } from '../ui/TavernCardModal';
import { TouchControls } from '../ui/TouchControls';
import { WorldClockHud } from '../ui/WorldClockHud';
import { AmbientAndHeroFx } from '../vfx/AmbientAndHeroFx';
import { CombatVfxManager } from '../vfx/CombatVfxManager';
import { WeaponAuraFx } from '../vfx/WeaponAuraFx';
import { WeatherSystem } from '../vfx/WeatherSystem';
import { KINGDOM_LANDMARKS, kingdomFloorY } from '../authoring/kingdom';
import { wildernessFloorY } from '../authoring/wildernessLayout';
import { loadArena, type Arena } from '../world/Arena';
import { BorderBridgeSet } from '../world/BorderBridgeSet';
import { constrainBorderWalk } from '../world/BorderCrossing';
import { BattleStageBuilder, themeForChapter } from '../world/BattleStageBuilder';
import {
  ACT1_INTRO_SCRIPT,
  ACT1_VICTORY_SCRIPT,
  ACT2_INTRO_SCRIPT,
  ACT2_VICTORY_SCRIPT,
  CHAPTERS,
  FINALE_INTRO_SCRIPT,
  FINALE_VICTORY_SCRIPT,
  HUB_BRAM_DIALOGUE,
  HUB_BRAM_FORGE_SIDEQUEST,
  HUB_LYRA_AFTER_ACT1_DIALOGUE,
  HUB_LYRA_AFTER_ACT2_DIALOGUE,
  HUB_LYRA_DIALOGUE,
  HUB_LYRA_POST_FINALE_DIALOGUE,
  HUB_MEMORIAL_FLASHBACK,
  HUB_SECRET_MONOLITH_DISCOVER,
  HUB_FIRST_ARRIVAL_SCRIPT,
  HUB_SILAS_DIALOGUE,
  HUB_SILAS_POST_FINALE_DIALOGUE,
  SECRET_SHRINE_VICTORY_SCRIPT,
  WILDERNESS_CAMP_DIALOGUE,
  WILDERNESS_CAVE_INTRO_SCRIPT,
  WILDERNESS_CAVE_VICTORY_SCRIPT,
  WILDERNESS_FIRST_ARRIVAL_SCRIPT,
  WILDERNESS_RUINS_RESONANCE,
  type ChapterId,
} from '../world/ChapterData';
import { CityDistricts, getDistrict, type DistrictId } from '../world/CityDistricts';
import { ExplorationDetail } from '../world/ExplorationDetail';
import { HubProps } from '../world/HubProps';
import { HubTownsfolk, type HubTownsfolkSpec } from '../world/HubTownsfolk';
import { InteriorManager, type InteriorInteractTarget } from '../world/InteriorManager';
import type { InteriorId } from '../authoring/interiors';
import type { ExteriorId } from '../authoring/exteriors';
import { tryLoadHdGlbActor, type HdGlbActor } from '../world/HdGlbActor';
import { getForgeCommissionState, getNpcStop, isRainMemorialAvailable, type ScheduledNpc } from '../world/NpcSchedule';
import { WorldClock } from '../world/WorldClock';
import {
  WILDERNESS_FALLBACK_RADIUS,
  WILDERNESS_SPOTS,
  WildernessManager,
  type WildernessPatrol,
} from '../world/WildernessManager';
import { KingdomMinimap } from '../ui/KingdomMinimap';
import { ToastDialogue } from '../ui/ToastDialogue';

const SHADOW_RX = 0.44, SHADOW_RZ = 0.32;
const HERO_RADIUS = 0.34;
const PROLOGUE_RESPONSES: Record<PrologueRoute, DialogueLine[]> = {
  rescue: [
    {
      speaker: 'lyra', name: '莱拉', side: 'right',
      text: '别回头，米娅，看南岸的白旗——踩稳桥板过去！艾什，我们替她守住桥头！',
      camera: { focus: 'mia', distance: 9.6, pitchDeg: 14, yaw: 0.1, fov: 22, lift: -0.22, orbitSpeed: 0, mood: 'tense' },
      cues: [{ at: 0.2, kind: 'sound', sound: 'strike' }],
      hold: 1.85,
    },
    {
      speaker: 'warden', name: '遗迹守卫', side: 'center',
      text: '桥门未闭。执行官艾什，您的名字将被列入违令名单。',
      cues: [{ kind: 'sound', sound: 'rumble' }, { kind: 'flash', intensity: 0.2 }],
      camera: { focus: 'boss', distance: 11.5, pitchDeg: 15, yaw: 0.3, fov: 28, lift: 0.7, shake: 0.16, orbitSpeed: 0, mood: 'tense' },
      hold: 0.7,
    },
  ],
  orders: [
    {
      speaker: 'ash', name: '艾什', side: 'left',
      text: '撤回也要我的签名。守卫每念完一道命令，胸前的锁就会松一下。',
      camera: { focus: [3.5, 1.05, 3.2], distance: 9.2, pitchDeg: 18, yaw: 0.5, fov: 22, lift: 0.3, orbitSpeed: 0, mood: 'tense' },
      cues: [{ at: 0.15, kind: 'sound', sound: 'chime' }],
      hold: 0.65,
    },
    {
      speaker: 'lyra', name: '莱拉', side: 'right',
      text: '米娅，先躲到桥台后面！……就是现在，艾什——打那道锁。',
      cues: [{ kind: 'pose', actor: 'lyra', pose: 'cast' }, { at: 0.25, kind: 'sound', sound: 'strike' }],
      camera: { focus: 'mia', distance: 9.8, pitchDeg: 14, yaw: 0.12, fov: 23, lift: -0.2, orbitSpeed: 0, mood: 'tense' },
      hold: 1.5,
    },
  ],
};
const PLAZA_EXITS: Partial<Record<DistrictId, THREE.Vector3>> = {
  hub_market: new THREE.Vector3(-19, 0, 4.9),
  hub_observatory: new THREE.Vector3(17.7, 0, -5.6),
};

function isCityDistrict(id: ChapterId): id is DistrictId {
  return id === 'hub_market' || id === 'hub_observatory' || id === 'hub_vault' || id === 'hub_outpost';
}

export class Game {
  private readonly pixel: PixelRenderer;
  private readonly scene = new THREE.Scene();
  private readonly atmosphere: ExplorationAtmosphere;
  private readonly weather = new WeatherSystem();
  private frameDelta = 1 / 60;
  private readonly explorationDetail = new ExplorationDetail();
  private readonly districts = new CityDistricts();
  private readonly interiors = new InteriorManager();
  private readonly townsfolk = new HubTownsfolk();
  private activeTownsfolk: HubTownsfolkSpec | null = null;
  private readonly exteriorCache = new Map<ExteriorId, Arena>();
  private readonly exteriorWorldGroup = new THREE.Group();
  private activeExteriorId: ExteriorId | null = null;
  private pendingInteriorDoor: InteriorId | null = null;
  private activeInteriorTarget: InteriorInteractTarget | null = null;
  private bridgeCity: BridgeCitySet | null = null;
  private readonly districtFade = new ScreenFade();
  private seraNpc: HdGlbActor | null = null;
  private informant: HdGlbActor | null = null;
  private memorialGhost: HdGlbActor | null = null;
  private scheduleKey = '';
  private readonly islandGroup = new THREE.Group();
  private readonly fx = new AmbientAndHeroFx();
  private readonly weaponAura = new WeaponAuraFx();
  private readonly hubProps = new HubProps();
  private readonly minions = new MinionWaveManager();
  private readonly projectiles = new ProjectilePool();
  private readonly audio = new AudioSynth();
  private readonly bgm = new BgmSynth();
  private readonly progress = new GameProgress();
  private readonly worldClock = new WorldClock(
    () => this.progress.data,
    (state) => {
      Object.assign(this.progress.data, state);
      this.progress.save();
    },
  );
  private readonly clockHud = new WorldClockHud(
    () => this.openWorldClock(),
    (choice) => {
      this.worldClock.wait(choice);
      this.clockHud.close();
    },
    () => this.clockHud.close(),
    {
      onCook: () => this.openCooking(),
      onTavernCard: () => this.openTavernCards(),
    },
  );
  private readonly dialogue = new DialogueOverlay();
  private readonly cutsceneDirector = new CutsceneDirector(
    (cue) => {
      if (cue.kind === 'music') this.bgm.setTheme(cue.theme);
      else if (cue.kind === 'flash') this.dialogue.flash(cue.intensity);
      else if (cue.sound === 'strike') this.audio.playSlash();
      else if (cue.sound === 'chime') this.audio.playCrit();
      else if (cue.sound === 'bell') this.audio.playBell();
      else this.audio.playSlam();
    },
    (x, z) => this.chapterId === 'hub' ? kingdomFloorY(x, z)
      : this.chapterId === 'wilderness' ? wildernessFloorY(x, z)
      : isCityDistrict(this.chapterId) ? getDistrict(this.chapterId).floorY(x, z) : 0,
  );
  private cutsceneTheme: BgmTheme | null = null;
  private cutsceneFocus: CutsceneFocus | [number, number, number] | undefined;
  private cutsceneDepthOfField = false;
  private cutsceneSilasDuel = false;
  private readonly toast = new ToastDialogue();
  private readonly combatVfx: CombatVfxManager;
  private readonly cameraRig = new CameraRig();
  private readonly input: Input;
  private readonly loop: Loop;
  private readonly projected = new THREE.Vector3();
  private readonly worldFeet = new THREE.Vector3();
  private readonly worldBoss = new THREE.Vector3();
  private readonly camFocus = new THREE.Vector3();

  private arena: Arena | null = null;
  private kingdom: Arena | null = null;
  private wildernessArena: Arena | null = null;
  private readonly battleWorldGroup = new THREE.Group();
  private readonly battleStage = new BattleStageBuilder();
  private readonly kingdomWorldGroup = new THREE.Group();
  private readonly wildernessWorldGroup = new THREE.Group();
  private readonly wildernessMgr = new WildernessManager();
  private activePatrol: WildernessPatrol | null = null;
  private savedWildernessPos: THREE.Vector3 | null = null;
  private activeChestId: string | null = null;
  private player: Player | null = null;
  private golemBoss: Boss | null = null;
  private silasBoss: Boss | null = null;
  private boss: Boss | null = null;
  private companion: Companion | null = null;
  private bram: BramCompanion | null = null;
  private silasAlly: SilasCompanion | null = null;
  private devPanel: DevPanel | null = null;
  private battleHud: BattleHud | null = null;
  private equipModal: EquipmentModal | null = null;
  private mapModal: ChapterMapModal | null = null;
  private campCookingModal: CampCookingModal | null = null;
  private forgeModal: ForgeQteModal | null = null;
  private tavernCardModal: TavernCardModal | null = null;
  private achievementModal: AchievementModal | null = null;
  private ticketMatchDialog: TicketMatchDialog | null = null;
  private touchControls: TouchControls | null = null;
  private minimap: KingdomMinimap | null = null;
  private tactics: TacticsEngine | null = null;
  private deployModal: DeployModal | null = null;
  private blessingModal: BlessingModal | null = null;
  private readonly openingCg = new OpeningCgOverlay();
  private readonly prologueEstablishing = new PrologueEstablishing();
  private borderBridge: BorderBridgeSet | null = null;
  private readonly prologueInterlude = new PrologueInterlude((route) => this.choosePrologueRoute(route));
  private openingWalkActive = false;
  private readonly questTracker = new QuestTracker();
  private spireFloor = 1;
  private spireBlessings: BlessingId[] = [];
  private spireHeroIds: string[] = [];
  private spireCarryHp: Record<string, number> | undefined;
  private heroStats: ComputedStats;

  private chapterId: ChapterId = 'prologue';
  private activeInteract:
    | BridgeQuestPoint
    | 'portal'
    | 'smithy'
    | 'tavern'
    | 'star_view'
    | 'temple'
    | 'vault_altar'
    | 'outpost_lookout'
    | 'outpost_fire'
    | 'sera'
    | 'informant'
    | 'lyra'
    | 'bram'
    | 'silas'
    | 'secret_shrine'
    | 'south_gate'
    | 'wild_return'
    | 'wild_camp'
    | 'wild_cave'
    | 'wild_chest'
    | null = null;
  private bossIntroTimer = 0;

  private shadowEnabled = settings.shadow;
  private islandBobAmp = 0.14;
  private hitstopTimer = 0;
  private bulletTimeTimer = 0;
  private nextCritEmpowered = false;
  private simTime = 0;
  private frame = 0;

  private mode: 'title' | 'cutscene' | 'playing' | 'paused' | 'ended' = 'title';
  private runElapsed = 0;
  private hitsTaken = 0;
  private comboCount = 0;
  private comboDecay = 0;
  private maxCombo = 0;
  private linkBurstCd = 0;

  constructor(readonly canvas: HTMLCanvasElement) {
    this.heroStats = this.progress.computeStats('ash');
    this.input = new Input(canvas);
    this.pixel = new PixelRenderer(canvas, {
      cssPixel: settings.cssPixel, supersample: settings.supersample, bloom: settings.bloom,
    });
    this.atmosphere = new ExplorationAtmosphere(this.scene, this.pixel.renderer);
    this.pixel.setCrisp(settings.crisp);
    this.applyBiomePalette('prologue');
    this.pixel.pass.setOutline(settings.outline);
    this.pixel.pass.setQuantise(settings.quantise);
    this.pixel.pass.setSky(true);

    this.combatVfx = new CombatVfxManager(this.pixel.impact, this.audio, {
      onHitstop: (sec) => {
        this.hitstopTimer = Math.max(this.hitstopTimer, sec);
      },
      onShake: (trauma, duration) => {
        this.cameraRig.addShake(trauma, duration);
      },
    });

    this.scene.add(this.pixel.spark);
    this.scene.add(this.weather.group);
    this.scene.add(this.islandGroup);
    this.islandGroup.add(this.prologueInterlude.group);
    this.scene.add(this.fx.worldGroup);
    this.islandGroup.add(this.exteriorWorldGroup);
    this.islandGroup.add(this.battleStage.group);
    this.islandGroup.add(this.hubProps.group);
    this.islandGroup.add(this.districts.group);
    this.islandGroup.add(this.townsfolk.group);
    this.islandGroup.add(this.interiors.group);
    this.islandGroup.add(this.wildernessMgr.group);
    this.hubProps.group.add(this.explorationDetail.hub);
    this.wildernessMgr.group.add(this.explorationDetail.wilderness);
    this.islandGroup.add(this.minions.group);
    this.islandGroup.add(this.fx.islandFxGroup);
    this.islandGroup.add(this.weaponAura.group);
    this.islandGroup.add(this.projectiles.mesh);
    this.islandGroup.add(this.combatVfx.group);

    this.loop = new Loop((dt, t) => this.update(dt, t), () => this.render());
    window.addEventListener('resize', this.onResize);

    if (import.meta.env.DEV) {
      const self = this;
      window.__SPLATBLADE_DEBUG__ = {
        THREE,
        scene: this.scene,
        camera: this.cameraRig.camera,
        pixel: this.pixel,
        get player() { return self.player; },
        get boss() { return self.boss; },
        get companion() { return self.companion; },
        advance: () => {},
        resetHero: () => this.restartRun(),
      };
    }
  }

  get camera(): THREE.PerspectiveCamera {
    return this.cameraRig.camera;
  }

  async init(onProgress?: (pct: number, label: string) => void): Promise<void> {
    this.onResize();
    onProgress?.(16, '正在载入星辉战场…');

    const arena = await loadArena('/models/arena.dio');
    this.arena = arena;
    this.battleWorldGroup.add(arena.mesh);
    if (arena.grass) this.battleWorldGroup.add(arena.grass);
    if (arena.still) this.battleWorldGroup.add(arena.still);
    this.islandGroup.add(this.battleWorldGroup);

    onProgress?.(46, '正在唤醒主角艾什…');
    this.player = await Player.create();
    this.player.reset();
    this.applyHeroStats(true);
    this.islandGroup.add(this.player.root);

    onProgress?.(72, '正在集结核心角色…');
    const [golemBoss, companion] = await Promise.all([
      Boss.create('boss'),
      Companion.create(),
    ]);
    this.golemBoss = golemBoss;
    this.boss = golemBoss;
    this.islandGroup.add(golemBoss.root);

    this.companion = companion;
    this.islandGroup.add(this.companion.root);
    this.islandGroup.add(this.companion.boltMesh);
    if (this.progress.hasPartyMember('lyra')) {
      this.companion.setActive(true, this.player.root.position);
    }

    onProgress?.(92, '正在初始化界面与战棋系统…');
    // Preload larger secondary maps & late-game actors silently in background so mobile boots fast
    void this.preloadDeferredAssets();

    this.islandGroup.updateMatrixWorld(true);
    this.player.root.getWorldPosition(this.worldFeet);
    this.boss.root.getWorldPosition(this.worldBoss);
    this.camFocus.lerpVectors(this.worldFeet, this.worldBoss, 0.35);
    this.cameraRig.snapTo(this.camFocus);

    this.battleHud = new BattleHud({
      onStart: () => this.startFromTitle(),
      onTitleResonate: () => this.audio.playTitleResonance(),
      onEnterKingdom: () => {
        this.bgm.unlock();
        this.loadChapter('hub');
      },
      onResume: () => this.setPaused(false),
      onRestart: () => this.restartRun(),
      onToggleMute: () => this.toggleMute(),
      onToggleEquip: () => this.toggleEquipment(),
      onToggleMap: () => this.toggleMap(),
      onInteractClick: () => this.triggerHubInteract(),
    }, this.progress.data.introSeen || this.progress.data.prologueCleared);

    this.touchControls = new TouchControls({
      onSlash: () => this.input.triggerVirtualCombat(1),
      onCrit: () => this.input.triggerVirtualCombat(2),
      onSlam: () => this.input.triggerVirtualCombat(3),
      onDash: () => this.input.triggerVirtualDash(),
      onLinkBurst: () => this.input.triggerVirtualLinkBurst(),
      onParry: () => this.input.triggerVirtualInteract(),
    });
    this.touchControls.setMode('hidden');

    this.equipModal = new EquipmentModal(
      this.progress,
      () => {
        this.audio.playCrit();
        this.applyHeroStats(false);
      },
      () => {
        if (this.mode === 'paused') this.setPaused(false);
      },
      () => this.openForge(),
    );

    this.campCookingModal = new CampCookingModal(
      this.progress,
      (kind) => {
        if (kind === 'good') this.audio.playCrit();
        else if (kind === 'bad') this.audio.playSlam();
        else this.audio.playSlash();
      },
      (speaker, text) => this.toast.say({ speaker, text, duration: 4.5 }, true),
      () => {
        this.checkAndNotifyAchievements();
      },
      () => {
        if (this.mode === 'paused') this.setPaused(false);
      },
    );

    this.forgeModal = new ForgeQteModal(
      this.progress,
      (kind) => {
        if (kind === 'perfect' || kind === 'finish') this.audio.playCrit();
        else this.audio.playSlash();
      },
      (speaker, text) => this.toast.say({ speaker, text, duration: 4.5 }, true),
      () => {
        this.applyHeroStats(false);
        this.checkAndNotifyAchievements();
      },
      () => {
        if (this.mode === 'paused') this.setPaused(false);
      },
    );

    this.tavernCardModal = new TavernCardModal(
      this.progress,
      (kind) => {
        if (kind === 'win' || kind === 'flip') this.audio.playCrit();
        else if (kind === 'lose') this.audio.playSlam();
        else this.audio.playSlash();
      },
      () => {
        this.checkAndNotifyAchievements();
      },
      () => {
        if (this.mode === 'paused') this.setPaused(false);
      },
    );

    this.achievementModal = new AchievementModal(
      this.progress,
      () => this.toggleJournal(),
      () => {
        this.audio.playCrit();
        this.achievementModal?.refreshBadge(true);
      },
      () => {
        if (this.mode === 'paused') this.setPaused(false);
      },
    );

    this.mapModal = new ChapterMapModal(
      this.progress,
      (id) => {
        if (isCityDistrict(id) || (id === 'hub' && isCityDistrict(this.chapterId))) this.travelDistrict(id);
        else this.loadChapter(id);
      },
      () => {
        if (this.mode === 'paused') this.setPaused(false);
      },
    );

    this.minimap = new KingdomMinimap();

    this.tactics = new TacticsEngine({
      canvas: this.canvas,
      islandGroup: this.islandGroup,
      camera: this.cameraRig.camera,
      progress: this.progress,
      combatVfx: this.combatVfx,
      audio: this.audio,
      onOrbit: deltaX => this.cameraRig.orbitDrag(deltaX),
      getPreloadedVisual: (modelId) => {
        if (modelId === 'hero' && this.player) {
          return {
            root: this.player.root,
            model: this.player.model,
            hdGlb: this.player.hdGlb,
            rig: this.player.rig,
            anim: this.player.anim,
            refresh: () => this.player?.refresh(),
            ownedByTactics: false,
          };
        }
        if (modelId === 'lyra' && this.companion) {
          return {
            root: this.companion.root,
            model: this.companion.model,
            hdGlb: this.companion.hdGlb,
            rig: this.companion.rig,
            anim: this.companion.anim,
            refresh: () => this.companion?.refresh(),
            ownedByTactics: false,
          };
        }
        if (modelId === 'bram' && this.bram) {
          return {
            root: this.bram.root,
            model: this.bram.model,
            hdGlb: this.bram.hdGlb,
            rig: this.bram.rig,
            anim: this.bram.anim,
            refresh: () => this.bram?.refresh(),
            ownedByTactics: false,
          };
        }
        if (modelId === 'silas' && this.silasAlly) {
          return {
            root: this.silasAlly.root,
            model: this.silasAlly.model,
            hdGlb: this.silasAlly.hdGlb,
            rig: this.silasAlly.rig,
            anim: this.silasAlly.anim,
            refresh: () => this.silasAlly?.refresh(),
            ownedByTactics: false,
          };
        }
        if (modelId === 'boss' && this.golemBoss) {
          return {
            root: this.golemBoss.root,
            model: this.golemBoss.model,
            hdGlb: this.golemBoss.hdGlb,
            rig: this.golemBoss.rig,
            anim: this.golemBoss.anim,
            refresh: () => this.golemBoss?.refresh(),
            ownedByTactics: false,
          };
        }
        if (modelId === 'silas_boss' && this.silasBoss) {
          return {
            root: this.silasBoss.root,
            model: this.silasBoss.model,
            hdGlb: this.silasBoss.hdGlb,
            rig: this.silasBoss.rig,
            anim: this.silasBoss.anim,
            refresh: () => this.silasBoss?.refresh(),
            ownedByTactics: false,
          };
        }
        return null;
      },
      onFloatText: (text, localPos, kind) => {
        const worldPos = localPos.clone().applyMatrix4(this.islandGroup.matrixWorld);
        this.battleHud?.spawnFloatingText(text, worldPos, this.cameraRig.camera, kind);
      },
      onToast: (speaker, text) => {
        this.toast.say({ speaker, text, duration: 4.6 }, true);
      },
      onZoomPunch: (delta, dur) => this.cameraRig.triggerZoomPunch(delta, dur),
      onBattleEnd: (victory, stats) => {
        this.hitsTaken = stats.hitsTaken;
        this.maxCombo = stats.maxCombo;
        if (victory && (this.chapterId !== 'prologue' || this.progress.data.prologueCleared)) {
          this.progress.consumeMealBattle();
          this.grantBattleLoot(this.chapterId !== 'wilderness' && !this.activePatrol);
        }
        if (this.activePatrol) {
          const patrol = this.activePatrol;
          this.activePatrol = null;
          if (victory) {
            this.wildernessMgr.markPatrolDefeated(patrol.id);
            this.progress.data.victories++;
            this.progress.save();
            this.loadChapter('wilderness');
            this.toast.say({ speaker: 'lyra', text: `击败「${patrol.name}」！获得星尘与食材，继续探索边境荒野吧！`, duration: 4.0 }, true);
            this.checkAndNotifyAchievements();
          } else {
            this.finishRun(false);
          }
          return;
        }
        if (this.chapterId === 'spire') {
          if (victory) {
            this.progress.recordSpireFloor(this.spireFloor);
            this.spireCarryHp = stats.heroHpMap;
            this.mode = 'paused';
            const choices = rollBlessingChoices(new Set(this.spireBlessings));
            this.blessingModal?.show(this.spireFloor, choices, this.spireBlessings);
            this.checkAndNotifyAchievements();
          } else {
            this.finishRun(false);
          }
          return;
        }
        if (victory) {
          this.onBossDefeated();
          this.checkAndNotifyAchievements();
        } else {
          this.finishRun(false, this.chapterId === 'prologue' && this.tactics?.escortFailed
            ? '桥头失守，米娅没能抵达南岸' : undefined);
        }
      },
      onToggleMap: () => this.toggleMap(),
      onToggleEquip: () => this.toggleEquipment(),
      onToggleMute: () => this.toggleMute(),
    });

    this.blessingModal = new BlessingModal((picked) => {
      this.spireBlessings.push(picked);
      this.spireFloor++;
      this.launchSpireFloor();
    });

    this.deployModal = new DeployModal(this.progress, {
      onDeploy: (selectedHeroIds) => {
        if (!this.arena || !this.tactics) return;
        if (this.activePatrol) {
          this.mode = 'playing';
          this.battleHud?.setMode('playing');
          void this.tactics.startChapter(
            'wilderness',
            `野外遭遇 · ${this.activePatrol.name}`,
            this.arena.meta.playRadius,
            this.arena.meta.obstacles,
            selectedHeroIds,
            { customEncounter: this.activePatrol.encounter },
          );
          return;
        }
        if (this.chapterId === 'spire') {
          this.spireFloor = 1;
          this.spireBlessings = [];
          this.spireCarryHp = undefined;
          this.spireHeroIds = selectedHeroIds;
          this.launchSpireFloor();
          return;
        }
        if (this.chapterId === 'prologue' && this.progress.data.prologueRoute) {
          this.startPrologueEncounter(this.progress.data.prologueRoute, selectedHeroIds);
          return;
        }
        const cfg = CHAPTERS[this.chapterId];
        this.mode = 'playing';
        this.battleHud?.setMode('playing');
        void this.tactics.startChapter(
          this.chapterId,
          `${cfg.code} · ${cfg.name}`,
          this.arena.meta.playRadius,
          this.arena.meta.obstacles,
          selectedHeroIds,
        );
      },
      onOpenEquip: () => this.toggleEquipment(),
      onCancelToHub: () => {
        if (this.activePatrol) {
          this.activePatrol = null;
          this.loadChapter('wilderness');
        } else {
          this.loadChapter('hub');
        }
      },
    });

    this.devPanel = new DevPanel(
      {
        cssPixel: this.pixel.cssPixel,
        outline: settings.outline,
        quantise: settings.quantise,
        crisp: settings.crisp,
        shadow: this.shadowEnabled,
        sky: true,
        islandBob: this.islandBobAmp,
        cameraDistance: this.cameraRig.distance,
        cameraPitch: this.cameraRig.pitchDeg,
        moveSpeed: this.player.tuning.speed,
        dashSpeed: this.player.tuning.dashSpeed,
      },
      {
        onChange: (key, value) => {
          switch (key) {
            case 'cssPixel':
              this.pixel.cssPixel = value as number;
              this.onResize();
              break;
            case 'outline':
              this.pixel.pass.setOutline(value as boolean);
              break;
            case 'quantise':
              this.pixel.pass.setQuantise(value as boolean);
              break;
            case 'crisp':
              this.pixel.setCrisp(value as boolean);
              break;
            case 'shadow':
              this.shadowEnabled = value as boolean;
              break;
            case 'sky':
              this.pixel.pass.setSky(value as boolean);
              break;
            case 'islandBob':
              this.islandBobAmp = value as number;
              break;
            case 'cameraDistance':
              this.cameraRig.setDistance(value as number);
              break;
            case 'cameraPitch':
              this.cameraRig.setPitchDeg(value as number);
              break;
            case 'moveSpeed':
              if (this.player) this.player.tuning.speed = value as number;
              break;
            case 'dashSpeed':
              if (this.player) this.player.tuning.dashSpeed = value as number;
              break;
          }
        },
        onResetCamera: () => {
          const isHub = !!CHAPTERS[this.chapterId].isHub;
          const dist = this.chapterId === 'wilderness' ? 27 : isHub ? 24 : 30;
          const pitch = isHub ? 32 : 44;
          this.cameraRig.resetView(dist, pitch);
          this.devPanel?.syncNumber('cameraDistance', dist);
          this.devPanel?.syncNumber('cameraPitch', pitch);
        },
        onResetHero: () => this.restartRun(),
      },
    );
  }

  private async preloadDeferredAssets(): Promise<void> {
    // Load secondary city/wilderness dioramas & additional party/NPC actors in background
    const kingdomPromise = loadArena('/models/kingdom.dio').catch(() => null).then((kingdom) => {
      if (!kingdom) return;
      this.kingdom = kingdom;
      this.atmosphere.applySplatFog(kingdom.mesh, kingdom.grass, kingdom.still);
      this.atmosphere.addGround('hub', this.kingdomWorldGroup, 25, kingdomFloorY);
      this.kingdomWorldGroup.add(kingdom.mesh);
      if (kingdom.grass) this.kingdomWorldGroup.add(kingdom.grass);
      if (kingdom.still) this.kingdomWorldGroup.add(kingdom.still);
      this.kingdomWorldGroup.visible = this.chapterId === 'hub';
      if (this.chapterId === 'hub') this.battleWorldGroup.visible = false;
      this.islandGroup.add(this.kingdomWorldGroup);
    });

    const wildernessPromise = loadArena('/models/wilderness.dio').catch(() => null).then((wildernessArena) => {
      if (!wildernessArena) return;
      this.wildernessArena = wildernessArena;
      this.atmosphere.applySplatFog(wildernessArena.mesh, wildernessArena.grass, wildernessArena.still);
      this.atmosphere.addGround('wilderness', this.wildernessWorldGroup, WILDERNESS_FALLBACK_RADIUS + 3, wildernessFloorY);
      this.wildernessWorldGroup.add(wildernessArena.mesh);
      if (wildernessArena.grass) this.wildernessWorldGroup.add(wildernessArena.grass);
      if (wildernessArena.still) this.wildernessWorldGroup.add(wildernessArena.still);
      const inWild = this.chapterId === 'wilderness';
      this.wildernessWorldGroup.visible = inWild;
      if (inWild) this.wildernessMgr.setVisible(true, true);
      this.islandGroup.add(this.wildernessWorldGroup);
    });

    const actorsPromise = Promise.all([
      Boss.create('silas', 2.65).catch(() => null),
      BramCompanion.create().catch(() => null),
      SilasCompanion.create().catch(() => null),
      tryLoadHdGlbActor('sera', 1.85),
      tryLoadHdGlbActor('kael', 1.75),
      tryLoadHdGlbActor('patrol', 1.92),
    ]).then(([silasBoss, bram, silasAlly, seraNpc, informant, memorialGhost]) => {
      this.silasBoss = silasBoss;
      if (silasBoss) {
        silasBoss.root.visible = false;
        this.islandGroup.add(silasBoss.root);
      }
      this.bram = bram;
      if (bram) {
        this.islandGroup.add(bram.root);
        bram.setActive(false);
      }
      this.silasAlly = silasAlly;
      if (silasAlly) {
        this.islandGroup.add(silasAlly.root);
        silasAlly.setActive(false);
      }
      this.seraNpc = seraNpc;
      this.informant = informant;
      this.memorialGhost = memorialGhost;
      for (const actor of [seraNpc, informant, memorialGhost]) {
        if (!actor) continue;
        actor.root.visible = false;
        this.islandGroup.add(actor.root);
      }
      if (informant?.sockets.weaponBase) {
        const bow = informant.sockets.weaponBase.parent;
        if (bow && bow.name.includes('Bow')) bow.visible = false;
      }
      if (memorialGhost) {
        memorialGhost.root.position.copy(this.hubProps.memorialPos).add(new THREE.Vector3(0.45, 0, 1.35));
        memorialGhost.root.traverse((part) => {
          const mesh = part as THREE.Mesh;
          if (!mesh.isMesh) return;
          for (const material of Array.isArray(mesh.material) ? mesh.material : [mesh.material]) {
            const surface = material as THREE.MeshStandardMaterial;
            if (!surface.isMeshStandardMaterial) continue;
            surface.color.setRGB(0.28, 0.58, 0.86);
            surface.emissive.setRGB(0.08, 0.37, 0.64);
            surface.emissiveIntensity = 0.65;
          }
        });
      }
      this.scheduleKey = '';
      this.updateCitySchedule();
    });

    await Promise.all([kingdomPromise, wildernessPromise, actorsPromise, this.townsfolk.init()]);
  }

  private applyBiomePalette(id: ChapterId): void {
    const pal = CHAPTERS[id].palette;
    this.pixel.pass.setPalette([pal.background, ...pal.surface], [...pal.lightOnly]);
    this.pixel.pass.setBackground(pal.background);
  }

  private applyHeroStats(fullHeal: boolean): void {
    this.heroStats = this.progress.computeStats('ash');
    this.weaponAura.setWeapon(this.progress.getEquippedItem('ash', 'weapon') ?? undefined);
    if (!this.player) return;
    const hpRatio = this.player.maxHp > 0 ? this.player.hp / this.player.maxHp : 1;
    this.player.maxHp = this.heroStats.maxHp;
    this.player.hp = fullHeal ? this.heroStats.maxHp : Math.max(1, Math.round(hpRatio * this.heroStats.maxHp));
    this.player.tuning.speed = PLAYER_TUNING.speed * this.heroStats.speedMult;
  }

  /** Transitions to Hub Sanctum, Prologue, or Act I (swapping 28-color biome palette & Boss config). */
  loadChapter(id: ChapterId): void {
    this.interiors.leave();
    this.minimap?.setInterior(null);
    this.pendingInteriorDoor = null;
    this.activeInteriorTarget = null;
    this.setExteriorStage(null);
    this.openingWalkActive = false;
    this.prologueInterlude.setVisible(false);
    this.prologueInterlude.setDressingVisible(false);
    if (id === 'prologue') {
      this.tactics?.stop();
      this.prologueInterlude.setBattleVisible(false);
      this.prologueInterlude.resetMia();
    }
    this.clockHud.close();
    this.dialogue.cancel();
    this.endCutscene();
    let startIntro: (() => void) | undefined;
    this.chapterId = id;
    if (this.progress.data.prologueCleared && (id === 'hub' || id === 'hub_market') && !this.bridgeCity) {
      this.bridgeCity = new BridgeCitySet();
      this.islandGroup.add(this.bridgeCity.group);
    }
    this.bridgeCity?.setDistrict(id);
    this.refreshBridgeChoices();
    if (id === 'prologue' && !this.borderBridge) {
      this.borderBridge = new BorderBridgeSet();
      this.islandGroup.add(this.borderBridge.group);
    }
    if (this.borderBridge) this.borderBridge.group.visible = id === 'prologue';
    this.scheduleKey = '';
    for (const actor of [this.seraNpc, this.informant, this.memorialGhost]) {
      if (actor) actor.root.visible = false;
    }
    const cfg = CHAPTERS[id];
    this.applyBiomePalette(id);
    this.mapModal?.setCurrent(id);
    this.equipModal?.toggle(false);
    this.mapModal?.toggle(false);

    this.runElapsed = 0;
    this.hitsTaken = 0;
    this.comboCount = 0;
    this.comboDecay = 0;
    this.maxCombo = 0;
    this.hitstopTimer = 0;
    this.bulletTimeTimer = 0;
    this.nextCritEmpowered = false;
    this.bossIntroTimer = 0;
    this.linkBurstCd = 0;
    this.input.clearDashBuffer();
    this.minions.clear();
    this.projectiles.clear();
    this.combatVfx.clear();
    this.toast.clear();
    this.bgm.setPhase2(false);

    this.player?.reset();
    this.applyHeroStats(true);

    this.activePatrol = null;
    this.deployModal?.close();
    const isWilderness = id === 'wilderness';
    const district = isCityDistrict(id) ? getDistrict(id) : null;
    this.districts.setArea(isCityDistrict(id) ? id : null);
    if (isWilderness) {
      this.tactics?.stop();
      this.battleStage.setVisible(false);
      this.battleHud?.setTacticsMode(false);
      const hasWildDio = !!this.wildernessArena;
      this.battleWorldGroup.visible = false;
      this.kingdomWorldGroup.visible = false;
      this.wildernessWorldGroup.visible = hasWildDio;
      this.hubProps.setVisible(false);
      this.wildernessMgr.setVisible(true, hasWildDio);
      this.wildernessMgr.syncOpenedChests(this.progress.data.openedChests);
      this.fx.setIslandAmbient(false);
      this.minimap?.setVisible(false);
      if (this.golemBoss) this.golemBoss.root.visible = false;
      if (this.silasBoss) this.silasBoss.root.visible = false;
      if (this.bram) this.bram.setActive(false);
      if (this.silasAlly) this.silasAlly.setActive(false);
      if (this.player) {
        this.player.root.visible = true;
        const spawn = this.savedWildernessPos ?? WILDERNESS_SPOTS.playerSpawn;
        this.player.root.position.set(spawn.x, 0, spawn.z);
        this.savedWildernessPos = null;
      }
      if (this.companion) {
        this.companion.setActive(true);
        this.companion.root.position.set(WILDERNESS_SPOTS.campPos.x + 1.8, 0, WILDERNESS_SPOTS.campPos.z + 1.2);
        this.companion.root.rotation.y = Math.PI * 0.25;
        this.companion.anim?.pose('idle');
      }
      this.bgm.setTheme('kingdom');
      this.battleHud?.setMode('playing');
      if (!this.progress.data.wildernessTourSeen) {
        this.progress.data.wildernessTourSeen = true;
        this.progress.save();
        startIntro = () => this.playCutscene(WILDERNESS_FIRST_ARRIVAL_SCRIPT, {
          onComplete: () => {
            this.mode = 'playing';
          },
        });
      } else {
        this.toast.say({ speaker: 'lyra', text: '这里是边境荒野古道！撞上巡逻怪会进入战棋遭遇战，四周藏有 3 座传说宝箱与东北隐秘洞窟！', duration: 4.8 });
        this.mode = 'playing';
      }
    } else if (district) {
      this.tactics?.stop();
      this.battleStage.setVisible(false);
      this.battleHud?.setTacticsMode(false);
      this.battleHud?.setMode('playing');
      this.battleWorldGroup.visible = false;
      this.kingdomWorldGroup.visible = false;
      this.wildernessWorldGroup.visible = false;
      this.hubProps.setVisible(false);
      this.wildernessMgr.setVisible(false, false);
      this.fx.setIslandAmbient(false);
      if (this.golemBoss) this.golemBoss.root.visible = false;
      if (this.silasBoss) this.silasBoss.root.visible = false;
      this.companion?.setActive(false);
      this.bram?.setActive(false);
      this.silasAlly?.setActive(false);
      if (this.player) {
        this.player.root.visible = true;
        const { x, y, z } = district.spawn;
        this.player.root.position.set(x, y, z);
      }
      this.bgm.setTheme('kingdom');
      this.mode = 'playing';
    } else if (cfg.isHub) {
      this.tactics?.stop();
      this.battleStage.setVisible(false);
      this.battleHud?.setTacticsMode(false);
      const hasKingdom = !!this.kingdom;
      this.battleWorldGroup.visible = !hasKingdom;
      this.kingdomWorldGroup.visible = hasKingdom;
      this.wildernessWorldGroup.visible = false;
      this.hubProps.setVisible(true);
      this.wildernessMgr.setVisible(false, false);
      this.fx.setIslandAmbient(false);
      if (this.golemBoss) this.golemBoss.root.visible = false;
      if (this.silasBoss) this.silasBoss.root.visible = false;
      if (this.player) {
        this.player.root.visible = true;
        this.player.root.position.set(KINGDOM_LANDMARKS.playerSpawn.x, 0, KINGDOM_LANDMARKS.playerSpawn.z);
      }
      if (this.companion) {
        this.companion.setActive(true);
        this.companion.root.position.set(KINGDOM_LANDMARKS.lyraPos.x, 0, KINGDOM_LANDMARKS.lyraPos.z);
        this.companion.root.rotation.y = Math.PI * 0.15;
        this.companion.anim?.pose('idle');
      }
      if (this.bram) {
        const hasBram = this.progress.hasPartyMember('bram');
        this.bram.setActive(hasBram);
        if (hasBram) {
          this.bram.root.position.set(this.hubProps.smithyPos.x + 2.2, 0, this.hubProps.smithyPos.z + 1.6);
          this.bram.root.rotation.y = -Math.PI * 0.35;
          this.bram.anim?.pose('idle');
        }
      }
      if (this.silasAlly) {
        const hasSilas = this.progress.hasPartyMember('silas');
        this.silasAlly.setActive(hasSilas);
        if (hasSilas) {
          this.silasAlly.root.position.set(this.hubProps.dummyPos.x - 1.4, 0, this.hubProps.dummyPos.z - 3.6);
          this.silasAlly.root.rotation.y = Math.PI * 0.85;
          this.silasAlly.anim?.pose('idle');
        }
      }
      this.bgm.setTheme('kingdom');
      this.battleHud?.setMode('playing');
      if (!this.progress.data.hubTourSeen) {
        this.progress.data.hubTourSeen = true;
        this.progress.save();
        startIntro = () => this.playCutscene(HUB_FIRST_ARRIVAL_SCRIPT, {
          onComplete: () => {
            this.mode = 'playing';
          },
        });
      } else {
        this.toast.say({ speaker: 'lyra', text: '欢迎回到晨星王都！北侧星门出征战棋讨伐，南门可前往「边境荒野」自由探索！', duration: 4.4 });
        this.mode = 'playing';
      }
    } else {
      this.battleWorldGroup.visible = false;
      const extId: ExteriorId | null =
        id === 'act1'
          ? 'red_forge'
          : id === 'act2'
            ? 'frost_lake'
            : id === 'secret_shrine'
              ? 'ashen_coast'
              : id === 'finale' || id === 'spire'
                ? 'astral_rift'
                : null;
      const exteriorReady = this.setExteriorStage(extId);
      if (this.arena) {
        if (id === 'prologue' || exteriorReady) this.battleStage.setVisible(false);
        else this.battleStage.build(themeForChapter(id, this.spireFloor), this.arena.meta.playRadius, this.arena.meta.obstacles);
      }
      this.kingdomWorldGroup.visible = false;
      this.wildernessWorldGroup.visible = false;
      this.hubProps.setVisible(false);
      this.wildernessMgr.setVisible(false, false);
      this.fx.setIslandAmbient(id !== 'prologue');
      this.minimap?.setVisible(false);
      this.bgm.setTheme('battle');

      // Hide real-time actor roots initially; TacticsEngine will position & show active board units
      if (this.golemBoss) this.golemBoss.root.visible = false;
      if (this.silasBoss) this.silasBoss.root.visible = false;
      if (this.companion) this.companion.setActive(false);
      if (this.bram) this.bram.setActive(false);
      if (this.silasAlly) this.silasAlly.setActive(false);

      this.battleHud?.setTacticsMode(true);
      this.battleHud?.setMode('playing');

      const openDeploy = () => {
        if (!this.deployModal) return;
        this.mode = 'paused';
        this.deployModal.showForChapter(cfg);
      };

      if (id === 'prologue' && this.progress.needsPrologueChoice) {
        startIntro = () => this.playPrologueResolution(true);
      } else if (id === 'prologue' && !this.progress.data.prologueCleared) {
        const route = this.progress.data.prologueRoute;
        startIntro = route
          ? () => this.startPrologueEncounter(route)
          : this.progress.data.introSeen
            ? () => this.beginPrologueWalk()
            : () => this.playPrologueCinematic();
      } else if (id === 'act1' && !this.progress.data.act1IntroSeen) {
        this.progress.unlockPartyMember('bram');
        this.progress.grantItem('bram_warhammer');
        startIntro = () => this.playCutscene(ACT1_INTRO_SCRIPT, {
          onComplete: () => {
            this.progress.data.act1IntroSeen = true;
            this.progress.save();
            openDeploy();
          },
        });
      } else if (id === 'act2' && !this.progress.data.act2IntroSeen) {
        startIntro = () => this.playCutscene(ACT2_INTRO_SCRIPT, {
          onComplete: () => {
            this.progress.data.act2IntroSeen = true;
            this.progress.save();
            openDeploy();
          },
        });
      } else if (id === 'finale' && !this.progress.data.finaleIntroSeen) {
        startIntro = () => this.playCutscene(FINALE_INTRO_SCRIPT, {
          onComplete: () => {
            this.progress.data.finaleIntroSeen = true;
            this.progress.save();
            openDeploy();
          },
        });
      } else if (id === 'wilderness_cave' && !this.progress.data.wildernessCaveIntroSeen) {
        startIntro = () => this.playCutscene(WILDERNESS_CAVE_INTRO_SCRIPT, {
          onComplete: () => {
            this.progress.data.wildernessCaveIntroSeen = true;
            this.progress.save();
            openDeploy();
          },
        });
      } else {
        openDeploy();
      }
    }

    const camDist = id === 'wilderness' ? 27 : cfg.isHub ? 24 : 31;
    const camPitch = cfg.isHub ? 32 : 45;
    this.cameraRig.setPreset(camDist, camPitch, true);
    this.devPanel?.syncNumber('cameraDistance', camDist);
    this.devPanel?.syncNumber('cameraPitch', camPitch);

    if (cfg.isHub && this.player) {
      this.islandGroup.updateMatrixWorld(true);
      this.player.root.getWorldPosition(this.worldFeet);
      this.cameraRig.snapTo(this.worldFeet);
    } else {
      this.cameraRig.snapTo(new THREE.Vector3(0, 0, 0));
    }
    this.updateCitySchedule();
    startIntro?.();
  }

  private launchSpireFloor(): void {
    if (!this.arena || !this.tactics) return;
    const gen = generateSpireEncounter(this.spireFloor);
    const pal = getSpireFloorPalette(this.spireFloor);
    this.battleStage.build(themeForChapter('spire', this.spireFloor), this.arena.meta.playRadius, this.arena.meta.obstacles);
    this.pixel.pass.setPalette([pal.background, ...pal.surface], [...pal.lightOnly]);
    this.pixel.pass.setBackground(pal.background);
    this.bgm.setPhase2(gen.isBossFloor);
    this.mode = 'playing';
    this.battleHud?.setMode('playing');
    void this.tactics.startChapter(
      'spire',
      gen.title,
      this.arena.meta.playRadius,
      this.arena.meta.obstacles,
      this.spireHeroIds,
      {
        customEncounter: gen.encounter,
        blessings: this.spireBlessings,
        carryHp: this.spireCarryHp,
      },
    );
  }

  private travelDistrict(id: ChapterId, plazaExit?: DistrictId): void {
    if (this.chapterId === id || this.districtFade.active) return;
    const hp = CHAPTERS[this.chapterId].isHub && this.player ? this.player.hp : null;
    this.input.clearDashBuffer();
    this.districtFade.start(() => {
      this.loadChapter(id);
      if (hp !== null && this.player) this.player.hp = Math.min(hp, this.player.maxHp);
      const exitVec = plazaExit ? PLAZA_EXITS[plazaExit] : undefined;
      if (exitVec && this.player) {
        this.player.root.position.copy(exitVec).multiplyScalar(0.85);
        this.player.root.getWorldPosition(this.worldFeet);
        this.cameraRig.snapTo(this.worldFeet);
      }
    });
  }

  private updateCitySchedule(): void {
    const clock = this.progress.data;
    const key = `${this.chapterId}/${clock.timeOfDay}/${clock.weather}/${clock.rainMemorialCleared}/${clock.unlockedParty.includes('bram')}`;
    if (key === this.scheduleKey) return;
    this.scheduleKey = key;
    if (this.chapterId !== 'hub' && !isCityDistrict(this.chapterId)) return;
    const stopFor = (id: ScheduledNpc) => {
      const stop = getNpcStop(id, clock.timeOfDay);
      return stop?.area === this.chapterId ? stop : null;
    };
    const place = (actor: { root: THREE.Group } | null, id: ScheduledNpc): void => {
      const stop = stopFor(id);
      if (!actor) return;
      actor.root.visible = stop !== null;
      if (!stop) return;
      const y = isCityDistrict(stop.area) ? getDistrict(stop.area).floorY(stop.x, stop.z) : kingdomFloorY(stop.x, stop.z);
      actor.root.position.set(stop.x, y, stop.z);
      actor.root.rotation.y = stop.yaw;
    };
    this.companion?.setActive(stopFor('lyra') !== null);
    this.bram?.setActive(stopFor('bram') !== null && this.progress.hasPartyMember('bram'));
    place(this.companion, 'lyra');
    if (this.bram?.active) place(this.bram, 'bram');
    place(this.seraNpc, 'sera');
    place(this.informant, 'informant');
    if (this.memorialGhost) this.memorialGhost.root.visible =
      this.chapterId === 'hub' && isRainMemorialAvailable(clock, clock.rainMemorialCleared);
  }

  private playCityDialogue(script: DialogueLine[], onComplete?: () => void): void {
    this.playCutscene(script, {
      onComplete: () => {
        this.mode = 'playing';
        onComplete?.();
      },
    });
  }

  startFromTitle(): void {
    this.audio.unlock();
    this.bgm.unlock();
    this.input.clearDashBuffer();
    this.cameraRig.resetView();
    if (this.progress.needsPrologueChoice) {
      this.loadChapter('prologue');
    } else if (!this.progress.data.introSeen && !this.progress.data.prologueCleared) {
      this.mode = 'cutscene';
      this.battleHud?.setMode('playing');
      this.battleHud?.setNarrativeMode(true);
      this.openingCg.play(() => {
        this.input.endFrame();
        this.input.clearDashBuffer();
        this.loadChapter('prologue');
      }, () => this.audio.playBell());
    } else if (this.progress.data.prologueCleared) {
      this.loadChapter('hub');
    } else {
      this.loadChapter('prologue');
    }
  }

  /** Opening CG handoff → in-engine establishing reel → prologue dialogue. */
  private playPrologueCinematic(): void {
    this.mode = 'cutscene';
    this.battleHud?.setNarrativeMode(true);
    this.touchControls?.setMode('hidden');
    this.prologueInterlude.setDressingVisible(true);
    const cast = {
      ash: this.player,
      lyra: this.companion,
      bram: this.bram,
      silas: this.silasAlly,
      boss: this.golemBoss,
    };
    this.cutsceneDirector.begin(cast, {
      ash: [-0.8, 2.7],
      lyra: [1.1, 3.6],
      boss: [0, -4.6],
    });
    // Leave cutsceneTheme null so playCutscene() does not endCutscene() mid-reel.
    this.bgm.setTheme('none');
    this.cameraRig.setPreset(26, 24, true);
    this.cameraRig.snapTo(this.resolveCutsceneFocus([0, 1.1, 0]));
    this.prologueEstablishing.play(PROLOGUE_ESTABLISHING_SHOTS, {
      setShot: (shot, hard) => {
        this.cutsceneFocus = shot.focus;
        this.cutsceneDepthOfField = true;
        this.cameraRig.setCutsceneShot({
          focus: this.resolveCutsceneFocus(shot.focus),
          distance: shot.distance,
          pitchDeg: shot.pitchDeg,
          yaw: shot.yaw,
          fov: shot.fov,
          lift: shot.lift,
          shake: shot.shake,
          orbitSpeed: shot.orbitSpeed ?? 0,
        });
        if (hard) this.cameraRig.snapCutsceneValues();
      },
      playSound: (sound) => {
        if (sound === 'bell') this.audio.playBell();
        else if (sound === 'rumble') this.audio.playSlam();
        else if (sound === 'chime') this.audio.playCrit();
        else this.audio.playSlash();
      },
      onComplete: () => {
        this.playCutscene(PROLOGUE_INTRO_SCRIPT, {
          onComplete: () => {
            this.progress.data.introSeen = true;
            this.progress.save();
            this.beginPrologueWalk();
          },
        });
      },
    });
  }

  private beginPrologueWalk(): void {
    if (!this.player) return;
    this.mode = 'playing';
    this.openingWalkActive = true;
    this.input.clearDashBuffer();
    this.player.root.position.set(0, 0, 7);
    this.player.root.visible = true;
    this.companion?.setActive(true);
    this.companion?.root.position.set(1.2, 0, 5.4);
    if (this.golemBoss) {
      this.golemBoss.root.position.set(0, 0, -4.6);
      this.golemBoss.root.rotation.y = Math.PI;
      this.golemBoss.root.visible = true;
    }
    this.cameraRig.setPreset(19, 42, true);
    this.cameraRig.snapTo(this.player.root.getWorldPosition(this.worldFeet));
    this.prologueInterlude.setVisible(true);
  }

  private choosePrologueRoute(route: PrologueRoute): void {
    if (!this.openingWalkActive || this.mode !== 'playing') return;
    this.openingWalkActive = false;
    this.prologueInterlude.setVisible(false);
    this.progress.data.prologueRoute = route;
    this.progress.save();
    this.playCutscene(PROLOGUE_RESPONSES[route], {
      onComplete: () => this.startPrologueEncounter(route),
    });
  }

  private startPrologueEncounter(route: PrologueRoute, heroIds = ['ash', 'lyra']): void {
    if (!this.tactics || !this.arena) return;
    this.mode = 'playing';
    this.battleHud?.setMode('playing');
    this.cameraRig.setPreset(32, 45, true);
    this.cameraRig.snapTo(new THREE.Vector3());
    void this.tactics.startChapter('prologue', '序章 · 桥门之下',
      this.arena.meta.playRadius, this.arena.meta.obstacles, heroIds, {
        openingRoute: route,
        onEscortPosition: (gx, gz, moving) => this.prologueInterlude.setEscortPosition(gx, gz, moving),
        onEscortCue: cue => this.prologueInterlude.setEscortCue(cue),
      });
  }

  private playPrologueResolution(resume: boolean): void {
    this.tactics?.stop();
    this.prologueInterlude.finishMiaCrossing();
    const script = resume ? [PROLOGUE_CORE_CHOICE] : PROLOGUE_VICTORY_SCRIPT;
    this.playCutscene(script, {
      onChoice: (choice) => {
        if (choice.choiceTag !== 'purify' && choice.choiceTag !== 'absorb') return;
        const ingredients = Object.keys(INGREDIENTS) as IngredientId[];
        this.progress.completePrologue(choice.choiceTag, choice.rewardItemId, ingredients[Math.floor(Math.random() * ingredients.length)]);
        this.audio.playCrit();
        this.checkAndNotifyAchievements();
      },
      onComplete: () => {
        if (resume) this.loadChapter('hub');
        else this.finishRun(true);
      },
    });
  }

  setPaused(paused: boolean): void {
    if (this.mode !== 'playing' && this.mode !== 'paused') return;
    this.mode = paused ? 'paused' : 'playing';
    this.battleHud?.setMode(this.mode);
  }

  toggleEquipment(): void {
    if (!this.equipModal || this.mode === 'cutscene' || this.mode === 'title') return;
    if (this.mapModal?.isOpen) this.mapModal.toggle(false);
    if (this.equipModal.isOpen) {
      this.equipModal.toggle(false);
      if (this.mode === 'paused') this.setPaused(false);
    } else {
      if (this.mode === 'playing') this.mode = 'paused';
      this.equipModal.toggle(true);
    }
  }

  toggleMap(): void {
    if (!this.mapModal || this.mode === 'cutscene' || this.mode === 'title') return;
    if (this.equipModal?.isOpen) this.equipModal.toggle(false);
    if (this.mapModal.isOpen) {
      this.mapModal.toggle(false);
      if (this.mode === 'paused') this.setPaused(false);
    } else {
      if (this.mode === 'playing') this.mode = 'paused';
      this.mapModal.setCurrent(this.chapterId);
      this.mapModal.toggle(true);
    }
  }

  toggleMute(): void {
    this.audio.enabled = !this.audio.enabled;
    if (!this.audio.enabled) this.audio.setWeatherAmbience(null);
    else this.audio.unlock();
    this.bgm.setMuted(!this.audio.enabled);
    this.battleHud?.setMuted(!this.audio.enabled);
  }

  private get isAnySubModalOpen(): boolean {
    return !!(this.campCookingModal?.isOpen || this.forgeModal?.isOpen || this.tavernCardModal?.isOpen || this.achievementModal?.isOpen);
  }

  private closeAllSubModals(): void {
    if (this.campCookingModal?.isOpen) this.campCookingModal.close();
    if (this.forgeModal?.isOpen) this.forgeModal.close();
    if (this.tavernCardModal?.isOpen) this.tavernCardModal.close();
    if (this.achievementModal?.isOpen) this.achievementModal.close();
  }

  private openCooking(): void {
    if (!this.campCookingModal) return;
    this.clockHud.close();
    if (this.mode === 'playing') this.mode = 'paused';
    this.campCookingModal.show();
  }

  private openForge(): void {
    if (!this.forgeModal) return;
    this.clockHud.close();
    if (this.mode === 'playing') this.mode = 'paused';
    this.forgeModal.show();
  }

  private openTavernCards(): void {
    if (!this.tavernCardModal) return;
    this.clockHud.close();
    if (this.mode === 'playing') this.mode = 'paused';
    this.tavernCardModal.show();
  }

  toggleJournal(): void {
    if (!this.achievementModal || this.mode === 'cutscene' || this.mode === 'title') return;
    if (this.equipModal?.isOpen) this.equipModal.toggle(false);
    if (this.mapModal?.isOpen) this.mapModal.toggle(false);
    this.clockHud.close();
    if (this.achievementModal.isOpen) {
      this.achievementModal.close();
      if (this.mode === 'paused') this.setPaused(false);
    } else {
      if (this.mode === 'playing') this.mode = 'paused';
      this.achievementModal.show();
    }
  }

  private checkAndNotifyAchievements(): void {
    const unlocked = this.progress.checkAchievements();
    if (unlocked.length > 0) {
      this.audio.playCrit();
      this.achievementModal?.showUnlockToast(unlocked[0]);
    }
  }

  private grantBattleLoot(isBoss: boolean): void {
    this.progress.addStardust(isBoss ? 45 : 25);
    const ids = Object.keys(INGREDIENTS) as IngredientId[];
    const pick = ids[Math.floor(Math.random() * ids.length)];
    this.progress.addIngredient(pick, 1);
  }

  private openWorldClock(mode: 'default' | 'camp' | 'tavern' = 'default'): void {
    if (this.mode !== 'playing' || !CHAPTERS[this.chapterId].isHub || this.tactics?.active
      || this.equipModal?.isOpen || this.mapModal?.isOpen || this.isAnySubModalOpen) return;
    this.input.clearDashBuffer();
    this.clockHud.open(this.progress.data, mode);
  }

  restartRun(): void {
    this.loadChapter(this.chapterId);
  }

  private resolveCutsceneFocus(focus?: CutsceneFocus | [number, number, number]): THREE.Vector3 {
    const v = new THREE.Vector3();
    const landmark = (local: THREE.Vector3): THREE.Vector3 => this.islandGroup.localToWorld(v.copy(local));
    if (Array.isArray(focus)) return this.islandGroup.localToWorld(v.fromArray(focus));
    switch (focus) {
      case 'lyra':
        if (this.companion) return this.companion.root.getWorldPosition(v);
        break;
      case 'mia':
        return this.prologueInterlude.miaPosition(v);
      case 'bram':
        if (this.bram) return this.bram.root.getWorldPosition(v);
        break;
      case 'silas':
        if (this.cutsceneSilasDuel && this.silasBoss) return this.silasBoss.root.getWorldPosition(v);
        if (this.silasAlly) return this.silasAlly.root.getWorldPosition(v);
        break;
      case 'boss':
        if (this.cutsceneSilasDuel && this.silasBoss) return this.silasBoss.root.getWorldPosition(v);
        if (this.golemBoss) return this.golemBoss.root.getWorldPosition(v);
        break;
      case 'fountain':
        return landmark(this.hubProps.campfirePos);
      case 'portal':
        return landmark(this.hubProps.portalPos);
      case 'smithy':
        return landmark(this.hubProps.smithyPos);
      case 'dummy':
        return landmark(this.hubProps.dummyPos);
      case 'memorial':
        return landmark(this.hubProps.memorialPos);
      case 'shrine':
        return landmark(this.hubProps.secretShrinePos);
      case 'south_gate':
        return this.chapterId === 'wilderness'
          ? landmark(WILDERNESS_SPOTS.returnGatePos)
          : this.islandGroup.localToWorld(v.set(0, 0, 21.8));
      case 'ruins':
        return landmark(WILDERNESS_SPOTS.ruinPlazaPos);
      case 'camp':
        return landmark(WILDERNESS_SPOTS.campPos);
      case 'cave':
        return landmark(WILDERNESS_SPOTS.secretCavePos);
      case 'ash':
      default:
        break;
    }
    return this.player ? this.player.root.getWorldPosition(v) : v.set(0, 0, 0);
  }

  private playCutscene(script: DialogueLine[], cb: DialogueCallbacks, defaultCamera?: DialogueLine['camera']): void {
    this.endCutscene();
    this.prologueInterlude.setDressingVisible(this.chapterId === 'prologue');
    this.mode = 'cutscene';
    this.battleHud?.setNarrativeMode(true);
    this.touchControls?.setMode('hidden');
    this.cutsceneTheme = this.bgm.currentTheme;
    this.cutsceneSilasDuel = script === ACT2_INTRO_SCRIPT;
    const cast = {
      ash: this.player, lyra: this.companion, bram: this.bram,
      silas: this.cutsceneSilasDuel ? this.silasBoss : this.silasAlly,
      boss: this.cutsceneSilasDuel ? null : this.golemBoss,
    };
    if (CHAPTERS[this.chapterId].isHub) {
      const ash = this.player?.root.position;
      const bringLyra = script === HUB_FIRST_ARRIVAL_SCRIPT || script === HUB_MEMORIAL_FLASHBACK
        || script === WILDERNESS_FIRST_ARRIVAL_SCRIPT || script === WILDERNESS_RUINS_RESONANCE
        || script === WILDERNESS_CAMP_DIALOGUE || script === RAIN_MEMORIAL_INTRO;
      this.cutsceneDirector.begin(cast, ash && bringLyra ? { lyra: [ash.x + 1.5, ash.z - 1.2] } : undefined);
    } else {
      const bossEntrance = script === PROLOGUE_INTRO_SCRIPT || script === ACT1_INTRO_SCRIPT
        || script === FINALE_INTRO_SCRIPT || script === WILDERNESS_CAVE_INTRO_SCRIPT;
      const withBram = this.chapterId === 'act1' || this.chapterId === 'act2' || this.chapterId === 'finale';
      const withSilas = this.chapterId === 'act2' || this.chapterId === 'finale';
      this.cutsceneDirector.begin(cast, {
        ash: [-0.8, 2.7], lyra: [1.1, 3.6],
        bram: withBram ? [-2.2, 1.6] : undefined,
        silas: withSilas ? this.cutsceneSilasDuel ? [0.3, -2.4] : [1.5, 1.2] : undefined,
        boss: bossEntrance ? [0, -4.6] : undefined,
      });
    }
    this.dialogue.play(script, {
      onLineChange: (line, index) => {
        const cam = line.camera ?? defaultCamera;
        this.cutsceneDepthOfField = cam?.fov !== undefined && cam.fov <= 34;
        const speakerFocus: CutsceneFocus =
          line.speaker === 'ash' || line.speaker === 'lyra' || line.speaker === 'bram' || line.speaker === 'silas' || line.speaker === 'mia'
            ? line.speaker
            : line.speaker === 'warden'
              ? 'boss'
              : 'ash';
        this.cutsceneFocus = cam?.focus ?? speakerFocus;
        this.cutsceneDirector.playLine(line.cues);
        this.cameraRig.setCutsceneShot({
          focus: this.resolveCutsceneFocus(this.cutsceneFocus),
          distance: cam?.distance ?? 18,
          pitchDeg: cam?.pitchDeg ?? 25,
          yaw: cam?.yaw,
          orbitSpeed: cam?.orbitSpeed ?? 0.08,
          shake: cam?.shake,
          fov: cam?.fov,
          lift: cam?.lift,
        });
        cb.onLineChange?.(line, index);
      },
      onChoice: cb.onChoice,
      onComplete: () => {
        this.endCutscene();
        cb.onComplete();
      },
    });
  }

  private endCutscene(): void {
    if (this.cutsceneTheme === null) return;
    this.prologueInterlude.setDressingVisible(false);
    this.cutsceneDirector.end();
    this.cameraRig.endCutscene();
    this.battleHud?.setNarrativeMode(false);
    this.bgm.setTheme(this.cutsceneTheme);
    this.cutsceneTheme = null;
    this.cutsceneFocus = undefined;
    this.cutsceneDepthOfField = false;
    this.cutsceneSilasDuel = false;
  }

  private startPatrolBattle(patrol: WildernessPatrol): void {
    if (!this.player || !this.deployModal) return;
    this.savedWildernessPos = this.player.root.position.clone();
    this.activePatrol = patrol;
    this.audio.playCrit();
    this.toast.say({ speaker: 'lyra', text: `遭遇「${patrol.name}」！列阵迎敌！`, duration: 3.2 }, true);
    this.battleWorldGroup.visible = false;
    if (this.arena) {
      this.battleStage.build('ruin', this.arena.meta.playRadius, this.arena.meta.obstacles);
    }
    this.kingdomWorldGroup.visible = false;
    this.wildernessWorldGroup.visible = false;
    this.wildernessMgr.setVisible(false, false);
    this.fx.setIslandAmbient(true);
    this.bgm.setTheme('battle');
    if (this.companion) this.companion.setActive(false);
    this.battleHud?.setTacticsMode(true);
    this.cameraRig.setPreset(31, 46, true);
    this.cameraRig.snapTo(new THREE.Vector3(0, 0, 0));
    this.mode = 'paused';
    this.deployModal.showForChapter({
      ...CHAPTERS.wilderness,
      code: 'PATROL ENCOUNTER',
      name: patrol.name,
      subtitle: '野外明雷遭遇战 · 战棋讨伐',
      desc: `击败「${patrol.name}」后将自动返回边境荒野原位继续探索！`,
    });
  }

  private refreshBridgeChoices(): void {
    this.bridgeCity?.setChoices(this.progress.data.bridgeQuests);
  }

  private attachExteriorArena(loaded: Arena): void {
    this.exteriorWorldGroup.clear();
    this.exteriorWorldGroup.add(loaded.mesh);
    if (loaded.grass) this.exteriorWorldGroup.add(loaded.grass);
    if (loaded.still) this.exteriorWorldGroup.add(loaded.still);
  }

  private setExteriorStage(id: ExteriorId | null): boolean {
    this.activeExteriorId = id;
    this.exteriorWorldGroup.clear();
    this.exteriorWorldGroup.visible = id !== null;
    if (!id) return false;
    const cached = this.exteriorCache.get(id);
    if (cached) {
      this.attachExteriorArena(cached);
      return true;
    }
    void loadArena(`/models/exteriors/${id}.dio`).then((loaded) => {
      this.atmosphere.applySplatFog(loaded.mesh, loaded.grass, loaded.still);
      this.exteriorCache.set(id, loaded);
      if (this.activeExteriorId === id) {
        this.attachExteriorArena(loaded);
        this.battleStage.setVisible(false);
      }
    }).catch(() => {});
    return false;
  }

  private enterInteriorRoom(id: InteriorId): void {
    if (this.districtFade.active) return;
    this.input.clearDashBuffer();
    this.districtFade.start(async () => {
      const spec = await this.interiors.enter(id, this.progress.data.timeOfDay, this.progress.data.openedChests);
      if (!spec || this.chapterId !== 'hub') {
        if (this.interiors.active && this.chapterId !== 'hub') this.interiors.leave();
        return;
      }
      this.kingdomWorldGroup.visible = false;
      this.hubProps.setVisible(false);
      this.districts.setArea(null);
      this.bridgeCity?.setDistrict('prologue');
      this.companion?.setActive(false);
      this.bram?.setActive(false);
      this.silasAlly?.setActive(false);
      for (const actor of [this.seraNpc, this.informant, this.memorialGhost]) {
        if (actor) actor.root.visible = false;
      }
      if (this.player) {
        this.player.root.position.set(spec.spawnPos.x, 0, spec.spawnPos.z);
        this.player.root.rotation.y = Math.PI;
        this.player.root.getWorldPosition(this.worldFeet);
        this.cameraRig.setPreset(17, 36, true);
        this.cameraRig.snapTo(this.worldFeet);
      }
      this.minimap?.setInterior(spec, this.progress.data.openedChests);
      this.minimap?.setVisible(true);
      this.toast.say({ speaker: 'lyra', text: `进入「${spec.name}」· ${spec.subtitle}`, duration: 3.2 });
    });
  }

  private exitInteriorRoom(): void {
    const spec = this.interiors.currentSpec;
    if (!spec || this.districtFade.active) return;
    const door = spec.exteriorDoorPos;
    this.input.clearDashBuffer();
    this.districtFade.start(() => {
      this.interiors.leave();
      this.minimap?.setInterior(null);
      this.kingdomWorldGroup.visible = !!this.kingdom;
      this.hubProps.setVisible(true);
      this.bridgeCity?.setDistrict('hub');
      this.scheduleKey = '';
      this.updateCitySchedule();
      if (this.player) {
        const fy = kingdomFloorY(door.x, door.z);
        this.player.root.position.set(door.x, fy, door.z);
        this.player.root.getWorldPosition(this.worldFeet);
        this.cameraRig.setPreset(24, 32, true);
        this.cameraRig.snapTo(this.worldFeet);
      }
    });
  }

  private triggerInteriorInteract(target: InteriorInteractTarget): void {
    if (target.kind === 'exit') {
      this.exitInteriorRoom();
      return;
    }
    if (target.kind === 'npc') {
      const npc = target.npc;
      this.playCutscene([
        {
          speaker: npc.id as DialogueLine['speaker'],
          name: `${npc.name}（${npc.role}）`,
          side: 'right',
          text: npc.greeting,
        },
      ], {
        onComplete: () => {
          this.mode = 'playing';
          if (npc.modal === 'forge_qte') this.openForge();
          else if (npc.modal === 'tavern_card') this.openTavernCards();
          else if (npc.modal === 'camp_cooking') this.openCooking();
          else if (npc.modal === 'equipment') this.toggleEquipment();
          else if (npc.modal === 'chapter_map') this.toggleMap();
        },
      });
      return;
    }
    if (target.kind === 'chest') {
      const chest = target.chest;
      if (this.progress.openChest(chest.id, chest.reward.itemId)) {
        this.interiors.syncOpenedChests(this.progress.data.openedChests);
        this.minimap?.setInterior(this.interiors.currentSpec, this.progress.data.openedChests);
        this.audio.playCrit();
        this.spawnPlayerFloat(`获得「${chest.reward.itemName}」!`, 'crit');
        this.toast.say({ speaker: 'lyra', text: `开启「${chest.name}」获得 ${chest.reward.itemName}（按 C 装备）！`, duration: 4.5 }, true);
        this.checkAndNotifyAchievements();
      }
      return;
    }
    if (target.kind === 'easter_egg') {
      const egg = target.egg;
      this.progress.recordEasterEgg(egg.id);
      this.audio.playCrit();
      this.playCutscene(
        egg.storyLines.map((text, idx) => ({
          speaker: 'narrator' as const,
          name: idx === 0 ? `隐藏彩蛋 · ${egg.name}` : egg.name,
          side: 'center' as const,
          text,
        })),
        {
          onComplete: () => {
            this.mode = 'playing';
            this.checkAndNotifyAchievements();
          },
        },
      );
    }
  }

  private triggerHubInteract(): void {
    if (this.mode !== 'playing' || !CHAPTERS[this.chapterId].isHub) return;
    if (this.interiors.active && this.activeInteriorTarget) {
      this.triggerInteriorInteract(this.activeInteriorTarget);
      return;
    }
    if (this.pendingInteriorDoor) {
      this.enterInteriorRoom(this.pendingInteriorDoor);
      return;
    }
    if (this.activeTownsfolk) {
      const npc = this.activeTownsfolk;
      this.playCutscene([
        {
          speaker: npc.id,
          name: `${npc.name}（${npc.role}）`,
          side: 'right',
          text: npc.greeting,
        },
      ], {
        onComplete: () => {
          this.mode = 'playing';
        },
      });
      return;
    }
    if (this.activeInteract === 'bridge_counterfoil' && this.progress.data.bridgeQuests.registry === 'search') {
      this.ticketMatchDialog ??= new TicketMatchDialog(this.progress, () => {
        this.input.endFrame();
        this.input.clearDashBuffer();
        this.refreshBridgeChoices();
        this.mode = 'playing';
      });
      this.mode = 'paused';
      this.input.clearDashBuffer();
      this.touchControls?.setMode('hidden');
      this.ticketMatchDialog.show();
      return;
    }
    if (isBridgeQuestPoint(this.activeInteract)) {
      const site = BRIDGE_CITY_SITES.find(point => point.id === this.activeInteract)!;
      const interaction = getBridgeQuestInteraction(this.activeInteract, this.progress);
      this.playCutscene(interaction.script, {
        onChoice: (choice) => {
          interaction.onChoice?.(choice);
          this.refreshBridgeChoices();
        },
        onComplete: () => {
          interaction.onComplete?.();
          this.refreshBridgeChoices();
          this.mode = 'playing';
          this.checkAndNotifyAchievements();
        },
      }, { focus: [site.x, .65, site.z], distance: 12, pitchDeg: 42, yaw: 0, orbitSpeed: 0 });
    } else if (this.activeInteract === 'portal') {
      this.toggleMap();
    } else if (this.activeInteract === 'smithy') {
      this.toggleEquipment();
    } else if (this.activeInteract === 'tavern') {
      this.openWorldClock('tavern');
    } else if (this.activeInteract === 'sera') {
      this.playCityDialogue(this.chapterId === 'hub' ? SERA_GATE_DIALOGUE
        : this.chapterId === 'hub_market' ? SERA_MARKET_DIALOGUE : SERA_OBSERVATORY_DIALOGUE);
    } else if (this.activeInteract === 'informant') {
      this.playCityDialogue(MARKET_INFORMANT_DIALOGUE);
    } else if (this.activeInteract === 'vault_altar') {
      const firstLoot = !this.progress.data.openedChests.includes('vault_relic_bonus');
      if (firstLoot) {
        this.progress.data.openedChests.push('vault_relic_bonus');
        this.progress.addStardust(60);
        this.progress.addIngredient('dawn_spice', 2);
        this.audio.playCrit();
      }
      this.playCutscene([{
        speaker: 'narrator',
        name: '王都地下 · 旧星核密库祭坛',
        side: 'center',
        text: firstLoot
          ? '封印箱上的星辉徽记应声而开！密档里夹着三年前的星环校准图，你顺手收起了 ✦60 星尘与 2 份晨星香料。'
          : '古代星核残片仪在密库中央静静旋转，紫金光纹映照着骑士团封存的历史。',
        camera: { focus: [0, 2.2, -6.8], distance: 17, pitchDeg: 22, orbitSpeed: 0.12 },
      }], { onComplete: () => { this.mode = 'playing'; this.checkAndNotifyAchievements(); } });
    } else if (this.activeInteract === 'outpost_lookout') {
      this.playCutscene([{
        speaker: 'narrator',
        name: '北境 · 霜风瞭望哨所',
        side: 'center',
        text: '极北寒风卷着松针掠过冰晶哨塔。远处霜寂星坛的轮廓在雪雾中若隐若现。',
        camera: { focus: [0, 2.2, -8.6], distance: 20, pitchDeg: 20, orbitSpeed: 0.1 },
      }], { onComplete: () => { this.mode = 'playing'; } });
    } else if (this.activeInteract === 'outpost_fire') {
      if (this.player) this.player.hp = this.player.maxHp;
      this.openWorldClock('camp');
    } else if (this.activeInteract === 'star_view' || this.activeInteract === 'temple') {
      const atStars = this.activeInteract === 'star_view';
      this.playCutscene([{
        speaker: 'narrator',
        name: atStars ? '观星台' : '圣殿前庭',
        side: 'center',
        text: atStars ? '黄铜星仪轻轻转动。从这里看，星环横过整座晨星王都。' : '圣殿门前的灯火照着祭阶。石栏上刻着历任守夜人的名字。',
        camera: { focus: atStars ? [0, 1, -3.2] : [-7.5, 1, -8.4], distance: 19, pitchDeg: 22, orbitSpeed: 0.1 },
      }], { onComplete: () => { this.mode = 'playing'; } });
    } else if (this.activeInteract === 'south_gate') {
      this.loadChapter('wilderness');
    } else if (this.activeInteract === 'wild_return') {
      this.loadChapter('hub');
    } else if (this.activeInteract === 'wild_camp') {
      if (this.player) this.player.hp = this.player.maxHp;
      this.audio.playCrit();
      this.playCutscene(WILDERNESS_CAMP_DIALOGUE, {
        onComplete: () => {
          this.mode = 'playing';
          this.openWorldClock('camp');
        },
      });
    } else if (this.activeInteract === 'wild_cave') {
      if (this.player) this.savedWildernessPos = this.player.root.position.clone();
      this.loadChapter('wilderness_cave');
    } else if (this.activeInteract === 'wild_chest' && this.activeChestId) {
      const chest = this.wildernessMgr.chests.find((c) => c.id === this.activeChestId);
      if (chest && !chest.opened && this.progress.openChest(chest.id, chest.itemId)) {
        this.wildernessMgr.syncOpenedChests(this.progress.data.openedChests);
        this.audio.playCrit();
        const itemName = ITEMS[chest.itemId]?.name ?? chest.itemId;
        this.spawnPlayerFloat(`获得「${itemName}」!`, 'crit');
        this.toast.say({ speaker: 'lyra', text: `开启${chest.label}！获得了传说装备「${itemName}」（按 E 装备）！`, duration: 4.5 }, true);
        this.checkAndNotifyAchievements();
      }
    } else if (this.activeInteract === 'lyra') {
      if (this.chapterId === 'hub_observatory') {
        this.playCityDialogue(LYRA_OBSERVATORY_DIALOGUE);
        return;
      }
      const script = this.progress.data.finaleCleared
        ? HUB_LYRA_POST_FINALE_DIALOGUE
        : this.progress.data.act2Cleared
          ? HUB_LYRA_AFTER_ACT2_DIALOGUE
          : this.progress.data.act1Cleared
            ? HUB_LYRA_AFTER_ACT1_DIALOGUE
            : HUB_LYRA_DIALOGUE;
      this.playCutscene(script, {
        onComplete: () => {
          this.mode = 'playing';
        },
      });
    } else if (this.activeInteract === 'bram') {
      const progress = this.progress.data;
      const commission = getForgeCommissionState(progress, progress);
      if (this.chapterId === 'hub_market') {
        this.playCityDialogue(BRAM_TAVERN_DIALOGUE);
      } else if (commission === 'available') {
        this.playCityDialogue(FORGE_COMMISSION_ACCEPT, () => {
          progress.forgeInscriptionDay = progress.day;
          this.progress.save();
        });
      } else if (commission === 'ready') {
        this.playCityDialogue(FORGE_COMMISSION_REWARD, () => {
          progress.forgeInscriptionClaimed = true;
          this.progress.grantItem('dawnforge_clasp');
          this.progress.save();
          this.checkAndNotifyAchievements();
        });
      } else if (this.progress.data.act1Cleared && !this.progress.data.bramForgeSidequestDone) {
        this.progress.data.bramForgeSidequestDone = true;
        this.progress.grantItem('forge_vow_talisman');
        this.progress.save();
        this.audio.playCrit();
        this.playCutscene(HUB_BRAM_FORGE_SIDEQUEST, {
          onComplete: () => {
            this.mode = 'playing';
          },
        });
      } else if (commission === 'waiting') {
        this.playCityDialogue(FORGE_COMMISSION_WAIT);
      } else {
        this.playCutscene(HUB_BRAM_DIALOGUE, {
          onComplete: () => {
            this.mode = 'playing';
          },
        });
      }
    } else if (this.activeInteract === 'silas') {
      const script = this.progress.data.finaleCleared ? HUB_SILAS_POST_FINALE_DIALOGUE : HUB_SILAS_DIALOGUE;
      this.playCutscene(script, {
        onComplete: () => {
          this.mode = 'playing';
        },
      });
    } else if (this.activeInteract === 'secret_shrine') {
      if (!this.progress.data.secretShrineUnlocked) {
        this.progress.data.secretShrineUnlocked = true;
        this.progress.save();
        this.playCutscene(HUB_SECRET_MONOLITH_DISCOVER, {
          onComplete: () => {
            this.loadChapter('secret_shrine');
          },
        });
      } else {
        this.loadChapter('secret_shrine');
      }
    }
  }

  start(): void {
    this.battleHud?.setMode('title');
    this.loop.start();
  }

  dispose(): void {
    this.loop.stop();
    this.endCutscene();
    this.input.dispose();
    this.devPanel?.dispose();
    this.battleHud?.dispose();
    this.equipModal?.dispose();
    this.mapModal?.dispose();
    this.campCookingModal?.dispose();
    this.forgeModal?.dispose();
    this.tavernCardModal?.dispose();
    this.ticketMatchDialog?.dispose();
    this.achievementModal?.dispose();
    this.minimap?.dispose();
    this.tactics?.dispose();
    this.deployModal?.dispose();
    this.blessingModal?.dispose();
    this.openingCg.dispose();
    this.prologueEstablishing.dispose();
    this.prologueInterlude.dispose();
    this.borderBridge?.dispose();
    this.questTracker.dispose();
    this.touchControls?.dispose();
    this.dialogue.dispose();
    this.clockHud.dispose();
    this.districts.dispose();
    this.townsfolk.dispose();
    this.interiors.dispose();
    for (const arena of this.exteriorCache.values()) {
      arena.mesh.dispose?.();
      arena.grass?.dispose?.();
      arena.still?.dispose?.();
    }
    this.exteriorCache.clear();
    this.weaponAura.dispose();
    this.bridgeCity?.dispose();
    this.districtFade.dispose();
    this.toast.dispose();
    this.combatVfx.dispose();
    this.minions.dispose();
    this.projectiles.dispose();
    this.companion?.dispose();
    this.explorationDetail.dispose();
    this.atmosphere.dispose();
    this.weather.dispose();
    for (const actor of [this.seraNpc, this.informant, this.memorialGhost]) actor?.dispose();
    this.battleStage.dispose();
    this.hubProps.dispose();
    this.wildernessMgr.dispose();
    this.fx.dispose();
    this.audio.dispose();
    this.bgm.dispose();
    window.removeEventListener('resize', this.onResize);
    this.scene.traverse((object) => {
      if (object === this.pixel.spark) return;
      const disposable = object as unknown as { dispose?: () => void };
      disposable.dispose?.();
    });
    this.pixel.dispose();
    window.__SPLATBLADE__ = undefined;
    window.__SPLATBLADE_DEBUG__ = undefined;
  }

  private readonly onResize = (): void => {
    this.pixel.resize();
    this.cameraRig.setAspect(this.pixel.artWidth / this.pixel.artHeight);
  };

  private readonly bossCallbacks: BossCallbacks = {
    onSpawnTelegraph: (pos, radius, duration, onDetonate) => {
      this.audio.playCharge();
      this.combatVfx.spawnTelegraph(pos, radius, duration, onDetonate);
    },
    onSpawnChargeTelegraph: (origin, dir, width, length, duration) => {
      this.audio.playCharge();
      this.combatVfx.spawnChargeTelegraph(origin, dir, width, length, duration);
    },
    onSlamImpact: (pos, radius, damage) => {
      this.combatVfx.spawnGroundSlamBurst(pos, 1.15);
      const player = this.player;
      if (!player || player.dead) return;
      const dx = player.root.position.x - pos.x;
      const dz = player.root.position.z - pos.z;
      const d = Math.hypot(dx, dz);
      if (d <= radius + HERO_RADIUS) {
        const len = d || 1;
        this.damagePlayer(damage, new THREE.Vector3(dx / len, 0, dz / len));
      }
    },
    onNovaBurst: (origin, count, phase2) => {
      this.combatVfx.triggerDramaticBurst(origin, 0, false);
      const extra = this.chapterId === 'finale' ? 6 : this.chapterId === 'act1' ? 4 : 0;
      this.projectiles.spawnRing(origin, count + extra, phase2 ? 8.2 : 6.8);
    },
    onChargeStart: (pos) => {
      this.audio.playDash();
      this.fx.emitDashBurst(pos, this.boss?.facing ?? new THREE.Vector3(0, 0, 1));
    },
    onStaggered: (pos, fromPillar) => {
      this.combatVfx.triggerDramaticBurst(pos, 0, true);
      if (this.player) {
        this.player.critCooldown = 0;
        this.player.slamCooldown = 0;
      }
      this.spawnBossFloat(fromPillar ? '撞柱 BREAK! 1.8x · 技能刷新' : 'BREAK! 破防 1.8x · 技能刷新', 'crit');
    },
    onPhase2Roar: (pos) => {
      this.bgm.setPhase2(true);
      this.combatVfx.triggerDramaticBurst(pos, 2, true);
      this.spawnBossFloat('PHASE II · 熔核觉醒!', 'crit');
      this.toast.say({ speaker: 'lyra', text: '二阶段觉醒了！火球飞过来时按 [F] 可以直接弹回去削韧！', duration: 4.0 }, true);
    },
    onFootstep: () => {
      this.cameraRig.addShake(0.14, 0.14);
    },
    onDeath: (pos) => {
      this.combatVfx.triggerDramaticBurst(pos, 1, true);
      this.onBossDefeated();
    },
  };

  private onBossDefeated(): void {
    if (this.chapterId === 'rain_memorial') {
      if (!this.progress.data.rainMemorialCleared) {
        this.progress.data.rainMemorialCleared = true;
        this.progress.data.victories++;
        this.progress.grantItem('rainwatch_mark');
        this.progress.save();
        this.playCutscene(RAIN_MEMORIAL_VICTORY, { onComplete: () => this.finishRun(true) });
      } else {
        this.finishRun(true);
      }
      return;
    }
    if (this.chapterId === 'wilderness_cave') {
      const firstCave = !this.progress.data.wildernessCaveCleared;
      this.progress.data.wildernessCaveCleared = true;
      this.progress.data.victories++;
      this.progress.grantItem('ancient_star_blade');
      this.progress.save();
      if (firstCave) {
        this.playCutscene(WILDERNESS_CAVE_VICTORY_SCRIPT, {
          onComplete: () => this.finishRun(true),
        });
        return;
      }
      this.finishRun(true);
      return;
    }
    if (this.chapterId === 'secret_shrine') {
      const firstSecret = !this.progress.data.secretShrineCleared;
      this.progress.grantSecretShrineRewards();
      if (firstSecret) {
        this.playCutscene(SECRET_SHRINE_VICTORY_SCRIPT, {
          onComplete: () => this.finishRun(true),
        });
        return;
      }
      this.finishRun(true);
      return;
    }
    if (this.chapterId === 'finale') {
      this.playCutscene(FINALE_VICTORY_SCRIPT, {
        onChoice: (ch) => {
          if (ch.choiceTag !== 'crown' && ch.choiceTag !== 'shatter') return;
          const ending = ch.choiceTag === 'shatter' ? 'shatter' : 'crown';
          this.progress.grantFinaleClearRewards(ending, ch.rewardItemId);
          this.audio.playCrit();
        },
        onComplete: () => this.finishRun(true),
      });
      return;
    }
    if (this.chapterId === 'act2') {
      const firstAct2 = !this.progress.data.act2Cleared;
      this.progress.grantAct2ClearRewards();
      if (firstAct2) {
        this.playCutscene(ACT2_VICTORY_SCRIPT, {
          onComplete: () => this.finishRun(true),
        });
        return;
      }
      this.finishRun(true);
      return;
    }
    if (this.chapterId === 'act1') {
      const firstAct1 = !this.progress.data.act1Cleared;
      this.progress.grantAct1ClearRewards();
      if (firstAct1) {
        this.playCutscene(ACT1_VICTORY_SCRIPT, {
          onComplete: () => this.finishRun(true),
        });
        return;
      }
      this.finishRun(true);
      return;
    }

    if (!this.progress.data.prologueCleared) {
      this.progress.data.prologueChoicePending = true;
      this.progress.save();
    }
    if (this.progress.needsPrologueChoice) this.playPrologueResolution(false);
    else {
      this.progress.data.victories++;
      this.progress.save();
      this.finishRun(true);
    }
  }

  private damagePlayer(amount: number, knockDir: THREE.Vector3): void {
    const player = this.player;
    if (!player || player.dead || this.mode !== 'playing') return;
    if (player.invulnerable) {
      if (player.dashing && this.bulletTimeTimer <= 0) {
        this.bulletTimeTimer = 0.48;
        this.nextCritEmpowered = true;
        this.combatVfx.triggerParry(player.root.position);
        if (this.heroStats.hasDodgeHeal) {
          player.hp = Math.min(player.maxHp, player.hp + 8);
          this.spawnPlayerFloat('精准闪避 · 子弹时间 +8HP!', 'crit');
        } else {
          this.spawnPlayerFloat('精准闪避 · 子弹时间!', 'crit');
        }
      }
      return;
    }
    const reduced = Math.max(1, Math.round(amount * (1 - this.heroStats.dmgReduce)));
    if (player.takeDamage(reduced, knockDir)) {
      this.hitsTaken++;
      this.comboCount = 0;
      this.cameraRig.addShake(0.65, 0.25);
      this.hitstopTimer = Math.max(this.hitstopTimer, 0.055);
      this.audio.playCrit();
      this.spawnPlayerFloat(`-${reduced}`, 'hurt');
      if (player.dead) {
        this.finishRun(false);
      }
    }
  }

  private damageBoss(baseAmount: number, guaranteedCrit: boolean, labelPrefix = '', staggerDmg = 8): boolean {
    const boss = this.boss;
    if (!boss || boss.dead || this.mode !== 'playing' || CHAPTERS[this.chapterId].isHub) return false;
    const empowered = this.nextCritEmpowered;
    if (empowered) this.nextCritEmpowered = false;
    const rolledCrit = empowered || guaranteedCrit || Math.random() * 100 < this.heroStats.critChance;
    const mult = empowered ? 1.6 : rolledCrit ? 1.35 : 1.0;
    const scaled = baseAmount * this.heroStats.atkMult * mult;
    const dealt = boss.takeDamage(scaled, this.bossCallbacks, empowered ? staggerDmg + 12 : staggerDmg);
    if (empowered && dealt > 0) labelPrefix = `反击必暴 ${labelPrefix}`;
    if (dealt <= 0) return false;
    this.comboCount++;
    this.comboDecay = 2.6;
    if (this.comboCount > this.maxCombo) this.maxCombo = this.comboCount;
    this.spawnBossFloat(
      `${labelPrefix}${dealt}${rolledCrit || boss.staggered ? '!' : ''}`,
      rolledCrit || boss.staggered ? 'crit' : 'normal',
    );
    return true;
  }

  private finishRun(victory: boolean, defeatReason?: string): void {
    if (this.mode === 'ended') return;
    this.mode = 'ended';
    if (victory) this.bgm.setTheme('victory');
    this.battleHud?.showEnd({
      victory,
      defeatReason,
      chapterName: CHAPTERS[this.chapterId].name,
      elapsedSec: this.runElapsed,
      hitsTaken: this.hitsTaken,
      maxCombo: this.maxCombo,
    });
  }

  private spawnBossFloat(text: string, kind: 'normal' | 'crit' | 'hurt' | 'info'): void {
    if (!this.boss || !this.battleHud) return;
    this.boss.root.getWorldPosition(this.worldBoss);
    this.worldBoss.y += 4.1;
    this.battleHud.spawnFloatingText(text, this.worldBoss, this.cameraRig.camera, kind);
  }

  private spawnPlayerFloat(text: string, kind: 'normal' | 'crit' | 'hurt' | 'info'): void {
    if (!this.player || !this.battleHud) return;
    this.player.root.getWorldPosition(this.worldFeet);
    this.worldFeet.y += 1.85;
    this.battleHud.spawnFloatingText(text, this.worldFeet, this.cameraRig.camera, kind);
  }

  private damageTrainingDummy(baseAmount: number, guaranteedCrit: boolean, labelPrefix = ''): boolean {
    if (!this.player || !this.battleHud) return false;
    const rolledCrit = guaranteedCrit || Math.random() * 100 < this.heroStats.critChance;
    const dealt = Math.max(1, Math.round(baseAmount * this.heroStats.atkMult * (rolledCrit ? 1.35 : 1.0)));
    const { dps } = this.hubProps.hitDummy(dealt, this.player.root.position);
    const pos = this.hubProps.dummyPos.clone().setY(2.6);
    pos.applyMatrix4(this.islandGroup.matrixWorld);
    this.battleHud.spawnFloatingText(
      `${labelPrefix}${dealt}${rolledCrit ? '!' : ''} (${dps}/s)`,
      pos,
      this.cameraRig.camera,
      rolledCrit ? 'crit' : 'normal',
    );
    return true;
  }

  private handleCombatInput(player: Player, boss: Boss): void {
    const isHub = !!CHAPTERS[this.chapterId].isHub;
    if (this.mode !== 'playing' || player.dead) return;

    if (!isHub && this.bossIntroTimer > 0) return;

    if (this.input.consumeLinkBurst() && this.linkBurstCd <= 0 && (isHub || (this.companion?.active && !boss.dead))) {
      this.linkBurstCd = isHub ? 4 : 12;
      const dropPos = isHub ? this.hubProps.dummyPos.clone() : boss.root.position.clone();
      this.combatVfx.triggerStarfallMeteor(dropPos, () => {
        if (isHub) {
          this.damageTrainingDummy(165, true, '星陨奥义 ');
          return;
        }
        if (boss.dead) return;
        const d = Math.hypot(boss.root.position.x - dropPos.x, boss.root.position.z - dropPos.z);
        if (d <= 5.2 + BOSS_RADIUS) {
          this.damageBoss(165, true, '星陨奥义 ', 42);
        }
      });
      return;
    }

    const action = this.input.consumeCombatAction();
    if (action === 0) return;

    const waveActive = !isHub && this.minions.active;
    const nearestMinion = waveActive ? this.minions.getNearestPos(player.root.position, 14) : null;
    const dummyTarget = isHub ? this.hubProps.dummyPos : undefined;
    const targetPos = waveActive ? (nearestMinion ?? undefined) : !isHub && !boss.dead ? boss.root.position : dummyTarget;
    const targetRadius = isHub ? this.hubProps.dummyRadius : waveActive ? 0.65 : BOSS_RADIUS;

    const hitMinions = (center: THREE.Vector3, radius: number, baseDmg: number, knock: number, crit = false) => {
      if (!this.minions.active) return false;
      const scaled = baseDmg * this.heroStats.atkMult * (crit ? 1.35 : 1.0);
      const hits = this.minions.damageInRadius(center, radius, scaled, knock, {
        onPlayerHit: () => {},
        onWaveCleared: () => {
          this.bossIntroTimer = 1.9;
          this.toast.say({ speaker: 'lyra', text: '前哨清空！巨型 Boss 苏醒了，注意它的起手动作！', duration: 3.8 }, true);
        },
      });
      for (const h of hits) {
        const p = h.pos.clone().setY(1.6);
        p.applyMatrix4(this.islandGroup.matrixWorld);
        this.battleHud?.spawnFloatingText(`${h.dmg}${crit ? '!' : ''}`, p, this.cameraRig.camera, crit ? 'crit' : 'normal');
      }
      return hits.length > 0;
    };

    if (action === 1) {
      const step = player.trySlash(targetPos);
      if (step === 0) return;

      const hitCenter = player.root.position.clone().addScaledVector(player.facing, 1.35);
      let hitPos: THREE.Vector3 | undefined;
      const dmg = step === 3 ? 38 : step === 2 ? 24 : 20;
      if (hitMinions(hitCenter, step === 3 ? 2.6 : 2.1, dmg, step === 3 ? 7.5 : 4.2, step === 3)) {
        hitPos = hitCenter.clone();
      }
      if (!waveActive && targetPos) {
        const dist = Math.hypot(targetPos.x - hitCenter.x, targetPos.z - hitCenter.z);
        const reach = (step === 3 ? 2.4 : 1.95) + targetRadius;
        if (dist <= reach) {
          const stag = step === 3 ? 12 : 5;
          const hit = isHub ? this.damageTrainingDummy(dmg, step === 3) : this.damageBoss(dmg, step === 3, '', stag);
          if (hit) hitPos = targetPos.clone();
        }
      }
      this.combatVfx.triggerSlash(
        player.root.position,
        player.facing,
        this.cameraRig.camera,
        step,
        hitPos,
        this.heroStats.slashPalette,
        player.hdGlb?.sockets.weaponTip ? player.hdGlb.sockets : undefined,
      );
    } else if (action === 2) {
      if (!player.tryCrit(targetPos)) return;
      player.critCooldown *= this.heroStats.cdMult;

      const hitCenter = player.root.position.clone().addScaledVector(player.facing, 2.2);
      const strikePos = targetPos && Math.hypot(targetPos.x - hitCenter.x, targetPos.z - hitCenter.z) <= 5.5 + targetRadius ? targetPos.clone() : hitCenter;

      if (this.heroStats.skill2Mod === 'chain_lightning') {
        this.combatVfx.triggerChainLightning(strikePos, (idx) => {
          const pulseDmg = idx === 2 ? 56 : 34;
          hitMinions(strikePos, 4.8, pulseDmg, 4.5, idx === 2);
          if (waveActive || !targetPos || (!isHub && boss.dead)) return;
          const d = Math.hypot(targetPos.x - strikePos.x, targetPos.z - strikePos.z);
          if (d <= 4.6 + targetRadius) {
            if (isHub) this.damageTrainingDummy(pulseDmg, idx === 2, '雷链 ');
            else this.damageBoss(pulseDmg, idx === 2, '雷链 ', idx === 2 ? 14 : 8);
          }
        });
      } else {
        const hitMob = hitMinions(hitCenter, 2.7, 46, 6.5, true);
        const connected = hitMob || (!waveActive && !!targetPos && Math.hypot(targetPos.x - hitCenter.x, targetPos.z - hitCenter.z) <= 2.7 + targetRadius);
        if (!waveActive && connected && targetPos) {
          if (isHub) this.damageTrainingDummy(46, true, '突刺 ');
          else this.damageBoss(46, true, '突刺 ', 12);
        }
        this.combatVfx.triggerLightningStrike(strikePos, player.facing, this.cameraRig.camera, connected, () => {
          hitMinions(strikePos, 4.0, 72, 9.0, true);
          if (waveActive || !targetPos || (!isHub && boss.dead)) return;
          const d = Math.hypot(targetPos.x - strikePos.x, targetPos.z - strikePos.z);
          if (d <= 3.6 + targetRadius) {
            if (isHub) this.damageTrainingDummy(72, true, '天雷 ');
            else this.damageBoss(72, true, '天雷 ', 24);
          }
        });
      }
    } else if (action === 3) {
      if (!player.trySlam(targetPos)) return;
      player.slamCooldown *= this.heroStats.cdMult;

      const startPos = player.root.position.clone().addScaledVector(player.facing, 1.8);
      if (this.heroStats.skill3Mod === 'flame_pillar') {
        this.combatVfx.triggerFlamePillar(startPos, player.facing, (pillarPos, idx) => {
          const pDmg = idx === 2 ? 78 : 54;
          hitMinions(pillarPos, 3.3, pDmg, 8.5, true);
          if (waveActive || !targetPos || (!isHub && boss.dead)) return;
          const d = Math.hypot(targetPos.x - pillarPos.x, targetPos.z - pillarPos.z);
          if (d <= 3.2 + targetRadius) {
            if (isHub) this.damageTrainingDummy(pDmg, true, '火柱 ');
            else this.damageBoss(pDmg, true, '火柱 ', idx === 2 ? 16 : 10);
          }
        });
      } else {
        const isStarfall = this.heroStats.hasStarfallSlam;
        const dur = isStarfall ? 3.2 : 2.6;
        this.combatVfx.triggerFireTornado(
          startPos,
          player.facing,
          () => {
            if (isHub) return this.hubProps.dummyPos;
            if (this.minions.active) return this.minions.getNearestPos(startPos, 18);
            return !boss.dead ? boss.root.position : null;
          },
          (tnPos) => {
            const dmg = isStarfall ? 34 : 26;
            if (this.minions.active) {
              this.minions.pullToward(tnPos, 5.2, 26, 0.25);
              hitMinions(tnPos, 3.0, dmg, 2.0, Math.random() < 0.45);
              return;
            }
            const curTarget = isHub ? this.hubProps.dummyPos : !boss.dead ? boss.root.position : null;
            if (!curTarget) return;
            const d = Math.hypot(curTarget.x - tnPos.x, curTarget.z - tnPos.z);
            if (d <= 2.6 + targetRadius) {
              if (isHub) this.damageTrainingDummy(dmg, Math.random() < 0.45, '烈焰 ');
              else this.damageBoss(dmg, Math.random() < 0.45, '烈焰 ', 7);
            }
          },
          dur,
        );
      }
    }
  }

  private update(dt: number, t: number): void {
    this.frame++;
    this.frameDelta = dt;
    const player = this.player, boss = this.boss, arena = this.arena;
    if (!player || !boss || !arena) return;
    this.explorationDetail.update(t);

    const cfg = CHAPTERS[this.chapterId];
    const isHub = !!cfg.isHub;
    const district = isCityDistrict(this.chapterId) ? getDistrict(this.chapterId) : null;

    this.input.tick(dt);
    const critName = this.heroStats.skill2Mod === 'chain_lightning' ? '连锁闪电' : '天雷突刺';
    const slamName = this.heroStats.skill3Mod === 'flame_pillar' ? '冲天火柱' : '烈焰龙卷';
    if (this.touchControls?.enabled) {
      const canMove = this.mode === 'playing' && !this.tactics?.active && !this.clockHud.isOpen &&
        !this.ticketMatchDialog?.isOpen && !this.deployModal?.isOpen && !this.districtFade.active;
      const touchMode = !canMove ? 'hidden' : this.openingWalkActive || district || this.interiors.active ? 'walk' : 'field';
      const inField = touchMode === 'field';
      this.touchControls.setMode(touchMode, inField && (isHub || !!this.companion?.active), inField && !isHub);
      this.touchControls.updateSkills(player.dashCooldown, player.critCooldown, player.slamCooldown, this.linkBurstCd, critName, slamName);
      this.input.setVirtualMove(this.touchControls.moveVec);
    }
    if (this.ticketMatchDialog?.isOpen) {
      this.bgm.update(dt);
      this.input.endFrame();
      this.publish();
      return;
    }
    if (this.openingWalkActive) {
      if (this.input.consumeMute()) this.toggleMute();
      this.simTime += dt;
      const pos = player.root.position;
      const fromX = pos.x, fromZ = pos.z;
      player.update(dt, this.simTime, this.input, {
        playRadius: arena.meta.playRadius, obstacles: [], radius: HERO_RADIUS,
      }, this.cameraRig.yaw);
      const intendedX = pos.x, intendedZ = pos.z;
      constrainBorderWalk(fromX, fromZ, pos, HERO_RADIUS);
      if (dt > 0 && Math.abs(intendedX - pos.x) > 1e-6) player.velocity.x = (pos.x - fromX) / dt;
      if (dt > 0 && Math.abs(intendedZ - pos.z) > 1e-6) player.velocity.z = (pos.z - fromZ) / dt;
      player.animate(this.simTime);
      player.root.getWorldPosition(this.worldFeet);
      this.cameraRig.update(dt, this.worldFeet, player.velocity, player.dashing);
      this.prologueInterlude.updateDressing(dt);
      this.prologueInterlude.update(this.camera, player.root.position, t);
      if (this.input.consumeInteract()) this.prologueInterlude.interact();
      this.bgm.update(dt);
      this.input.endFrame();
      this.publish();
      return;
    }
    if (this.districtFade.active) {
      this.districtFade.update(dt);
      this.input.endFrame();
      return;
    }
    const exploring = isHub && this.mode === 'playing' && !this.tactics?.active;
    if (exploring && !this.clockHud.isOpen && !this.isAnySubModalOpen) this.worldClock.update(dt);
    this.districts.setNightAccess(this.progress.data.timeOfDay === 'night');
    if (this.mode !== 'cutscene') this.updateCitySchedule();
    for (const actor of [this.seraNpc, this.informant, this.memorialGhost]) {
      if (actor?.root.visible) actor.update(dt);
    }
    this.clockHud.refresh(this.progress.data, exploring);
    this.achievementModal?.refreshBadge(exploring);
    if (this.clockHud.isOpen) {
      if (this.input.consumeWorldClock() || this.input.consumePause()) this.clockHud.close();
      if (this.input.consumeMute()) this.toggleMute();
      this.bgm.update(dt);
      this.input.endFrame();
      return;
    }
    if (this.input.consumeWorldClock() && exploring) {
      this.openWorldClock();
      this.input.endFrame();
      return;
    }
    if (this.input.consumeTogglePanel()) this.devPanel?.toggle();
    if (this.input.consumeMute()) this.toggleMute();
    if (this.input.consumeJournal()) this.toggleJournal();
    if (this.input.consumeEquipment()) this.toggleEquipment();
    if (this.input.consumeMap()) this.toggleMap();

    if (this.mode === 'cutscene') {
      this.minimap?.setVisible(false);
      if (this.prologueEstablishing.isActive) {
        this.prologueEstablishing.update(dt);
        if (this.input.consumePause()) {
          // Escape-equivalent: skip establishing via Space/Enter already handled inside; Pause skips.
        }
      } else {
        this.dialogue.update(dt);
        if (this.input.consumeStartOrRestart()) this.dialogue.advance();
        else if (this.input.consumePause()) this.dialogue.skip();
      }
      this.input.endFrame();
      if (this.cutsceneTheme !== null || this.prologueEstablishing.isActive) {
        this.cutsceneDirector.update(dt);
        if (this.chapterId === 'prologue') this.prologueInterlude.updateDressing(dt);
        if (this.cutsceneFocus !== undefined) {
          this.cameraRig.setCutsceneFocus(this.resolveCutsceneFocus(this.cutsceneFocus));
        }
      }
      this.bgm.update(dt);
      this.fx.update(dt, t, player.root.position, player.facing, false, false);
      this.hubProps.update(t);
      this.wildernessMgr.update(t, 0, player.root.position);
      this.borderBridge?.update(dt);
      this.cameraRig.update(dt, this.camFocus, new THREE.Vector3(), false);
      this.pixel.pass.setSkyState(t, this.cameraRig.yaw);
      this.publish();
      return;
    }

    if (this.input.consumePause()) {
      if (this.isAnySubModalOpen) this.closeAllSubModals();
      else if (this.equipModal?.isOpen) this.toggleEquipment();
      else if (this.mapModal?.isOpen) this.toggleMap();
      else if (this.mode === 'playing') this.setPaused(true);
      else if (this.mode === 'paused') this.setPaused(false);
    }

    if (this.deployModal?.isOpen && !this.equipModal?.isOpen && !this.mapModal?.isOpen && this.input.consumeStartOrRestart()) {
      this.deployModal.confirmIfOpen();
      this.input.endFrame();
      return;
    }

    if (this.mode === 'title') {
      if (this.input.consumeStartOrRestart()) this.startFromTitle();
      else this.cameraRig.orbitKey(0.12, dt);
    } else if (this.mode === 'ended' && !this.equipModal?.isOpen && !this.mapModal?.isOpen && this.input.consumeStartOrRestart()) {
      this.restartRun();
      this.input.endFrame();
      return;
    }

    if (this.input.consumeResetCamera()) {
      const dist = this.chapterId === 'wilderness' ? 27 : isHub ? 24 : 30;
      const pitch = isHub ? 32 : 44;
      this.cameraRig.resetView(dist, pitch);
      this.devPanel?.syncNumber('cameraDistance', dist);
      this.devPanel?.syncNumber('cameraPitch', pitch);
    }

    if (this.mode !== 'paused') {
      this.cameraRig.orbitKey(this.input.readOrbitKey(), dt);
      this.cameraRig.orbitDrag(this.input.consumeDragX());
      const wheel = this.input.consumeWheel();
      if (wheel !== 0) {
        this.cameraRig.zoomWheel(wheel);
        this.devPanel?.syncNumber('cameraDistance', this.cameraRig.distance);
      }
    }

    if (this.input.consumeInteract()) {
      if (isHub) {
        this.triggerHubInteract();
      } else if (this.mode === 'playing' && !player.dead) {
        const deflected = this.projectiles.deflectNear(player.root.position, 3.4, !boss.dead ? boss.root.position : undefined);
        if (deflected > 0) {
          this.combatVfx.triggerParry(player.root.position);
          this.spawnPlayerFloat(`PARRY! 弹反 ×${deflected}`, 'crit');
        }
      }
    }

    const tacticsActive = !!this.tactics?.active;
    if (!tacticsActive && !district) this.handleCombatInput(player, boss);

    let simDt = this.mode === 'paused' ? 0 : dt;
    if (simDt > 0 && this.hitstopTimer > 0) {
      this.hitstopTimer = Math.max(0, this.hitstopTimer - dt);
      simDt = 0;
    } else if (simDt > 0 && this.bulletTimeTimer > 0) {
      this.bulletTimeTimer = Math.max(0, this.bulletTimeTimer - dt);
      simDt *= 0.28;
    }
    this.simTime += simDt;
    if (this.mode === 'playing') {
      if (this.linkBurstCd > 0) this.linkBurstCd = Math.max(0, this.linkBurstCd - simDt);
      if (!isHub) {
        if (this.bossIntroTimer > 0) {
          this.bossIntroTimer = Math.max(0, this.bossIntroTimer - simDt);
        } else {
          this.runElapsed += simDt;
        }
      }
    }
    if (this.comboDecay > 0) {
      this.comboDecay -= simDt;
      if (this.comboDecay <= 0) this.comboCount = 0;
    }

    const bob = isHub || tacticsActive ? 0 : this.islandBobAmp;
    this.islandGroup.position.y = Math.sin(this.simTime * 0.85) * bob;
    this.islandGroup.rotation.x = Math.sin(this.simTime * 0.55) * bob * 0.055;
    this.islandGroup.rotation.z = Math.cos(this.simTime * 0.43) * bob * 0.055;
    this.questTracker.update(this.mode === 'playing' && isHub, this.chapterId, this.progress, this.progress.data);
    this.battleStage.update(this.simTime);
    this.hubProps.update(this.simTime, simDt);

    // Contextual interactions for Dawnstar Citadel, 7 Enterable Interiors & Border Wilderness
    const isWilderness = this.chapterId === 'wilderness';
    this.activeInteract = null;
    this.activeChestId = null;
    this.pendingInteriorDoor = null;
    this.activeInteriorTarget = null;
    this.activeTownsfolk = null;
    let interactText: string | null = null;
    const inHubOutdoor = this.chapterId === 'hub' && !this.interiors.active && this.mode === 'playing' && !tacticsActive;
    this.townsfolk.update(simDt, inHubOutdoor, this.progress.data.timeOfDay, player.root.position, (text) => {
      this.toast.say({ speaker: 'narrator', text, duration: 3.8 });
    });
    if (this.interiors.active && this.mode === 'playing') {
      this.interiors.update(simDt, this.simTime, player.root.position, this.progress.data.timeOfDay, (_speaker, text) => {
        this.toast.say({ speaker: 'narrator', text, duration: 3.8 });
      });
      const interiorTarget = this.interiors.findInteractNear(player.root.position, this.progress.data.openedChests);
      if (interiorTarget) {
        this.activeInteriorTarget = interiorTarget;
        interactText = interiorTarget.prompt;
      }
    }
    const bridgeSite = !this.interiors.active && this.mode === 'playing' && this.bridgeCity?.nearby(this.chapterId, player.root.position);
    if (this.interiors.active) {
      // Handled inside active interior room above
    } else if (bridgeSite) {
      this.activeInteract = bridgeSite;
      interactText = '按 [F] 或点击 · ' + getBridgeQuestPrompt(bridgeSite, this.progress.data);
    } else if (isWilderness && this.mode === 'playing' && !tacticsActive) {
      const pPos = player.root.position;
      const hitPatrol = this.wildernessMgr.update(this.simTime, simDt, pPos);
      if (hitPatrol) {
        this.startPatrolBattle(hitPatrol);
      } else if (
        !this.progress.data.wildernessRuinsSeen &&
        Math.hypot(pPos.x - WILDERNESS_SPOTS.ruinPlazaPos.x, pPos.z - WILDERNESS_SPOTS.ruinPlazaPos.z) < 5.6
      ) {
        this.progress.data.wildernessRuinsSeen = true;
        this.progress.grantItem('shattered_star_shard');
        this.progress.save();
        this.audio.playCrit();
        this.playCutscene(WILDERNESS_RUINS_RESONANCE, {
          onComplete: () => {
            this.mode = 'playing';
          },
        });
      } else if (Math.hypot(pPos.x - WILDERNESS_SPOTS.returnGatePos.x, pPos.z - WILDERNESS_SPOTS.returnGatePos.z) < 3.6) {
        this.activeInteract = 'wild_return';
        interactText = '按 [F] 或点击 · 返回「晨星王都」中央广场';
      } else if (Math.hypot(pPos.x - WILDERNESS_SPOTS.campPos.x, pPos.z - WILDERNESS_SPOTS.campPos.z) < 3.2) {
        this.activeInteract = 'wild_camp';
        interactText = '按 [F] 或点击 · 旅人篝火休整（回复全队状态）';
      } else if (Math.hypot(pPos.x - WILDERNESS_SPOTS.secretCavePos.x, pPos.z - WILDERNESS_SPOTS.secretCavePos.z) < 3.5) {
        this.activeInteract = 'wild_cave';
        interactText = '按 [F] 或点击 · 深入东北秘境「碎星古窟」（高难战棋副本）';
      } else {
        for (const c of this.wildernessMgr.chests) {
          if (!c.opened && Math.hypot(pPos.x - c.pos.x, pPos.z - c.pos.z) < 2.8) {
            this.activeInteract = 'wild_chest';
            this.activeChestId = c.id;
            interactText = `按 [F] 或点击 · 开启「${c.label}」`;
            break;
          }
        }
      }
    } else if (district && this.mode === 'playing') {
      const p = player.root.position;
      const near = (landmark?: { x: number; z: number }, radius = 2.5) =>
        landmark !== undefined && Math.hypot(p.x - landmark.x, p.z - landmark.z) < radius;
      if (near(district.returnGate, 1.7)) {
        this.travelDistrict('hub', isCityDistrict(this.chapterId) ? this.chapterId : undefined);
      } else if (near(district.returnGate, 3.1)) {
        interactText = '继续向前 · 返回中央广场';
      } else if (this.bram?.active && near(this.bram.root.position, 1.05)) {
        this.activeInteract = 'bram';
        interactText = '按 [F] 或点击 · 听布拉姆说说旧事';
      } else if (this.informant?.root.visible && near(this.informant.root.position, 2.15)) {
        this.activeInteract = 'informant';
        interactText = '按 [F] 或点击 · 与暗巷里的线人交谈';
      } else if (this.seraNpc?.root.visible && near(this.seraNpc.root.position, 1.85)) {
        this.activeInteract = 'sera';
        interactText = '按 [F] 或点击 · 与塞拉交谈';
      } else if (this.companion?.active && near(this.companion.root.position, 2.35)) {
        this.activeInteract = 'lyra';
        interactText = '按 [F] 或点击 · 陪莱拉观星';
      } else if (near(district.tavern)) {
        this.activeInteract = 'tavern';
        interactText = '按 [F] 或点击 · 在晨星酒馆休整';
      } else if (near(district.alley, 2.35) && this.progress.data.timeOfDay !== 'night') {
        interactText = '后巷 · 门在深夜开启';
      } else if (near(district.smithy)) {
        this.activeInteract = 'smithy';
        interactText = '按 [F] 或点击 · 王室铁匠铺分坊';
      } else if (near(district.starView)) {
        this.activeInteract = 'star_view';
        interactText = '按 [F] 或点击 · 观星台';
      } else if (near(district.temple)) {
        this.activeInteract = 'temple';
        interactText = '按 [F] 或点击 · 晨星圣殿前庭';
      } else if (near(district.vaultAltar, 3.2)) {
        this.activeInteract = 'vault_altar';
        interactText = '按 [F] 或点击 · 检视「旧星核密库祭坛」';
      } else if (near(district.outpostLookout, 3.2)) {
        this.activeInteract = 'outpost_lookout';
        interactText = '按 [F] 或点击 · 极北霜晶瞭望台';
      } else if (near(district.outpostFire, 2.8)) {
        this.activeInteract = 'outpost_fire';
        interactText = '按 [F] 或点击 · 北境哨所篝火（烹饪 / 休整）';
      }
    } else if (this.chapterId === 'hub' && this.mode === 'playing') {
      const pPos = player.root.position;
      const exit = (Object.keys(PLAZA_EXITS) as DistrictId[]).find((id) => {
        const v = PLAZA_EXITS[id];
        return !!v && pPos.distanceTo(v) < 3.1;
      });
      if (exit) {
        const exitVec = PLAZA_EXITS[exit]!;
        interactText = `继续向前 · ${CHAPTERS[exit].name}`;
        if (pPos.distanceTo(exitVec) < 1.45) this.travelDistrict(exit);
      } else if (Math.hypot(pPos.x - this.hubProps.portalPos.x, pPos.z - this.hubProps.portalPos.z) < 3.6) {
        this.activeInteract = 'portal';
        interactText = '按 [F] 或点击 · 王城远征星门（出征讨伐）';
      } else if (Math.hypot(pPos.x - 0, pPos.z - 21.8) < 3.8) {
        this.activeInteract = 'south_gate';
        interactText = '按 [F] 或点击 · 走出王都南门，前往「边境荒野」自由探索';
      } else if (Math.hypot(pPos.x - this.hubProps.smithyPos.x, pPos.z - this.hubProps.smithyPos.z) < 3.2) {
        this.activeInteract = 'smithy';
        interactText = '按 [F] 或点击 · 王室铁匠铺（整备装备与剑技）';
      } else if (this.seraNpc?.root.visible && pPos.distanceTo(this.seraNpc.root.position) < 2.15) {
        this.activeInteract = 'sera';
        interactText = '按 [F] 或点击 · 与塞拉交谈';
      } else if (
        this.bram?.active &&
        Math.hypot(pPos.x - this.bram.root.position.x, pPos.z - this.bram.root.position.z) < 2.8
      ) {
        this.activeInteract = 'bram';
        const state = getForgeCommissionState(this.progress.data, this.progress.data);
        interactText = state === 'available' || state === 'ready'
          ? '按 [F] 或点击 · 布拉姆「明晨再会的炉火」'
          : '按 [F] 或点击 · 与老将布拉姆交谈';
      } else if (
        this.silasAlly?.active &&
        Math.hypot(pPos.x - this.silasAlly.root.position.x, pPos.z - this.silasAlly.root.position.z) < 2.8
      ) {
        this.activeInteract = 'silas';
        interactText = '按 [F] 或点击 · 与副团长塞拉斯交谈';
      } else if (
        this.companion?.active &&
        Math.hypot(pPos.x - this.companion.root.position.x, pPos.z - this.companion.root.position.z) < 2.8
      ) {
        this.activeInteract = 'lyra';
        interactText = '按 [F] 或点击 · 与莱拉交谈';
      } else if (Math.hypot(pPos.x - this.hubProps.secretShrinePos.x, pPos.z - this.hubProps.secretShrinePos.z) < 3.4) {
        this.activeInteract = 'secret_shrine';
        interactText = this.progress.data.secretShrineUnlocked
          ? '按 [F] 或点击 · 踏入隐藏秘境「星辉双影试炼」（双 Boss 战棋副本）'
          : '按 [F] 或点击 · 调查泛着紫光的古老星渊石碑（隐藏秘境）';
      } else if (Math.hypot(pPos.x - this.hubProps.dummyPos.x, pPos.z - this.hubProps.dummyPos.z) < 5.0) {
        interactText = this.touchControls?.enabled
          ? '演武场 · 点右侧技能，在木桩上试招'
          : '骑士团演武场 · 直接出招 (左键 / 2 天雷 / 3 烈焰龙卷 / V 星陨) 打击木桩试招！';
      } else {
        const doorSpec = this.interiors.findExteriorDoorNear(pPos, 2.75);
        if (doorSpec) {
          this.pendingInteriorDoor = doorSpec.id;
          interactText = `按 [F] 或点击 · 进入「${doorSpec.name}」（${doorSpec.subtitle}）`;
        } else {
          const folk = this.townsfolk.findNear(pPos, 2.45);
          if (folk) {
            this.activeTownsfolk = folk;
            interactText = `按 [F] 或点击 · 与「${folk.name}（${folk.role}）」交谈`;
          }
        }
      }
      const nearMemorial = Math.hypot(pPos.x - this.hubProps.memorialPos.x, pPos.z - this.hubProps.memorialPos.z) < 3.2;
      if (nearMemorial && isRainMemorialAvailable(this.progress.data, this.progress.data.rainMemorialCleared)) {
        this.playCityDialogue(RAIN_MEMORIAL_INTRO, () => this.loadChapter('rain_memorial'));
      } else if (nearMemorial && !this.progress.data.memorialSeen) {
        this.progress.data.memorialSeen = true;
        this.progress.grantItem('starlight_oath_ring');
        this.progress.save();
        this.playCutscene(HUB_MEMORIAL_FLASHBACK, {
          onComplete: () => {
            this.mode = 'playing';
          },
        });
      }
    }

    const activeWorld = isWilderness ? this.wildernessArena : isHub && this.kingdom ? this.kingdom : arena;
    if (tacticsActive && this.tactics) {
      this.tactics.update(simDt, this.simTime, this.mode !== 'playing');
      if (this.chapterId === 'prologue' && this.mode === 'playing') this.prologueInterlude.updateDressing(simDt);
      this.fx.update(simDt, this.simTime, player.root.position, player.facing, false, false);
    } else if (simDt > 0) {
      const bounds: Bounds = this.interiors.active
        ? { ...this.interiors.getBounds(), radius: HERO_RADIUS }
        : district
        ? { ...this.districts.boundsFor(district.id, player.root.position), radius: HERO_RADIUS }
        : activeWorld
        ? { playRadius: activeWorld.meta.playRadius, obstacles: activeWorld.meta.obstacles, radius: HERO_RADIUS }
        : { playRadius: WILDERNESS_FALLBACK_RADIUS, obstacles: [], radius: HERO_RADIUS };
      if (this.mode === 'playing' || this.mode === 'ended') {
        const step = player.update(simDt, this.simTime, this.input, bounds, this.cameraRig.yaw);
        if (this.interiors.active) {
          this.interiors.clampToRoom(player.root.position);
        } else if (district) {
          player.root.position.y = district.floorY(player.root.position.x, player.root.position.z);
        } else if (this.chapterId === 'hub') {
          player.root.position.y = kingdomFloorY(player.root.position.x, player.root.position.z);
        } else if (isWilderness) {
          player.root.position.y = this.wildernessArena
            ? wildernessFloorY(player.root.position.x, player.root.position.z)
            : 0;
        }
        player.animate(this.simTime);
        if (!isHub) boss.animate(this.simTime);

        if (step.dashStarted) {
          this.audio.playDash();
          this.fx.emitDashBurst(player.root.position, player.facing);
        }
        if (step.dashReady) this.fx.emitReadyPulse(player.root.position);

        if (this.companion?.active && isHub) {
          if (this.companion.hdGlb) this.companion.hdGlb.update(simDt);
          else this.companion.rig?.update(this.simTime);
        }
        if (this.bram?.active && isHub) {
          if (this.bram.hdGlb) this.bram.hdGlb.update(simDt);
          else this.bram.rig?.update(this.simTime);
        }
        if (this.silasAlly?.active && isHub) {
          if (this.silasAlly.hdGlb) this.silasAlly.hdGlb.update(simDt);
          else this.silasAlly.rig?.update(this.simTime);
        }
        this.fx.update(simDt, this.simTime, player.root.position, player.facing, player.dashing, step.running, player.hdGlb?.sockets.weaponTip);
      } else {
        this.fx.update(simDt, this.simTime, player.root.position, player.facing, false, false);
      }
    }

    this.input.endFrame();

    this.islandGroup.updateMatrixWorld(true);
    player.root.getWorldPosition(this.worldFeet);
    boss.root.getWorldPosition(this.worldBoss);
    if (tacticsActive && this.tactics) {
      this.tactics.getCameraFocus(this.camFocus);
    } else if (!isHub && !boss.dead) {
      const focusWeight = this.bossIntroTimer > 0 ? 0.82 : this.mode === 'title' ? 0.45 : 0.3;
      this.camFocus.lerpVectors(this.worldFeet, this.worldBoss, focusWeight);
    } else {
      this.camFocus.copy(this.worldFeet);
    }
    this.toast.update(dt);
    this.bgm.update(dt);
    this.cameraRig.update(dt, this.camFocus, tacticsActive ? new THREE.Vector3() : player.velocity, !tacticsActive && player.dashing);
    this.weaponAura.update(simDt, this.simTime, player.hdGlb?.sockets, player.root.visible && !player.dead);
    this.combatVfx.update(simDt, this.mode === 'paused' ? 0 : dt, t, this.cameraRig.camera);
    this.pixel.pass.setSkyState(t, this.cameraRig.yaw);
    if (tacticsActive) {
      this.pixel.pass.setShadow(0.5, 0.5, 0, 0, false);
      this.pixel.pass.setBossShadow(0.5, 0.5, 0, 0, false);
    } else {
      this.updateShadow(this.worldFeet, player.dashLift);
      this.updateBossShadow(this.worldBoss, !isHub && !boss.dead);
    }

    if (this.minimap) {
      const showMinimap = (this.chapterId === 'hub' || district !== null) && this.mode === 'playing';
      this.minimap.setDistrict(isCityDistrict(this.chapterId) ? this.chapterId : null);
      this.minimap.setVisible(showMinimap);
      if (showMinimap) {
        this.minimap.update(
          t,
          dt,
          player.root.position,
          player.facing,
          !!this.companion?.active,
          this.companion?.root.position,
        );
      }
    }

    const activeInterior = this.interiors.currentSpec;
    this.battleHud?.update(dt, {
      isHub,
      chapterTitle: activeInterior
        ? `DAWNSTAR INTERIOR · ${activeInterior.name} · ${activeInterior.subtitle}`
        : `${cfg.code} · ${cfg.name}`,
      bossName: cfg.bossName ?? 'OBSIDIAN WARDEN · 遗迹守卫',
      bossHp: boss.hp,
      bossMaxHp: boss.maxHp,
      bossStagger: boss.stagger,
      bossMaxStagger: boss.maxStagger,
      bossPhase: boss.phase,
      bossStaggered: boss.staggered,
      bossIntroBanner: this.bossIntroTimer > 0 ? (cfg.bossName ?? 'OBSIDIAN WARDEN · 遗迹守卫') : null,
      playerHp: player.hp,
      playerMaxHp: player.maxHp,
      critCd: player.critCooldown,
      critMaxCd: player.critMaxCooldown * this.heroStats.cdMult,
      slamCd: player.slamCooldown,
      slamMaxCd: player.slamMaxCooldown * this.heroStats.cdMult,
      dashCd: player.dashCooldown,
      dashMaxCd: player.tuning.dashCooldown,
      linkAvailable: isHub || !!this.companion?.active,
      linkCd: this.linkBurstCd,
      linkMaxCd: isHub ? 4 : 12,
      skill2Label: critName,
      skill3Label: slamName,
      interactPrompt: this.touchControls?.enabled
        ? interactText?.replace(/^按 \[F\] 或点击 · /, '') ?? null
        : interactText,
    });

    this.publish();
  }



  private updateShadow(feet: THREE.Vector3, dashLift: number): void {
    const camera = this.cameraRig.camera;
    const scale = 1 - dashLift * 0.32;
    const rxWorld = SHADOW_RX * scale;
    const rzWorld = SHADOW_RZ * scale;

    const v = this.projected;
    v.set(feet.x, feet.y, feet.z).project(camera);
    const cx = v.x * 0.5 + 0.5, cy = v.y * 0.5 + 0.5;
    v.set(feet.x + rxWorld, feet.y, feet.z).project(camera);
    const rx = Math.abs((v.x * 0.5 + 0.5) - cx);
    v.set(feet.x, feet.y, feet.z + rzWorld).project(camera);
    const ry = Math.abs((v.y * 0.5 + 0.5) - cy);
    this.pixel.pass.setShadow(cx, cy, Math.max(rx, ry * 0.65), Math.max(ry, rx * 0.55), this.shadowEnabled);
  }

  private updateBossShadow(feet: THREE.Vector3, visible: boolean): void {
    const camera = this.cameraRig.camera;
    const rxWorld = 1.65;
    const rzWorld = 1.2;
    const v = this.projected;
    v.set(feet.x, feet.y, feet.z).project(camera);
    const cx = v.x * 0.5 + 0.5, cy = v.y * 0.5 + 0.5;
    v.set(feet.x + rxWorld, feet.y, feet.z).project(camera);
    const rx = Math.abs((v.x * 0.5 + 0.5) - cx);
    v.set(feet.x, feet.y, feet.z + rzWorld).project(camera);
    const ry = Math.abs((v.y * 0.5 + 0.5) - cy);
    this.pixel.pass.setBossShadow(cx, cy, Math.max(rx, ry * 0.65), Math.max(ry, rx * 0.55), this.shadowEnabled && visible);
  }

  private render(): void {
    const camera = this.cameraRig.camera;
    shadeUniforms.camera.value.copy(camera.position);
    const isHub = !!CHAPTERS[this.chapterId].isHub;
    const area = this.wildernessMgr.group.visible && this.chapterId === 'wilderness'
      ? 'wilderness'
      : (this.hubProps.group.visible && isHub) || isCityDistrict(this.chapterId) ? 'hub' : null;
    this.atmosphere.setArea(area);
    this.atmosphere.setClock(this.progress.data);
    this.pixel.setExplorationPost(area !== null);
    this.pixel.setCombatBloom(this.combatVfx.meshEffectsActive);
    const cineActive = this.prologueEstablishing.isActive
      || (this.mode === 'cutscene' && this.chapterId === 'prologue');
    // Establishing always wants DOF; dialogue keeps the existing fov<=34 rule and boosts it in prologue.
    const wantDof = cineActive || this.cutsceneDepthOfField;
    const focusDistance = wantDof
      ? Math.max(camera.near, -this.resolveCutsceneFocus(this.cutsceneFocus).applyMatrix4(camera.matrixWorldInverse).z)
      : 0;
    this.pixel.impact.setFocus(focusDistance, camera, this.pixel.target.depthTexture, this.pixel.artWidth, this.pixel.artHeight);
    this.pixel.impact.setCinematicGrade(cineActive ? (this.prologueEstablishing.isActive ? 0.85 : 0.62) : 0, this.simTime);
    // Morning mist fog only while the border bridge is the stage.
    if (cineActive && this.borderBridge?.group.visible) {
      if (!this.scene.fog) this.scene.fog = new THREE.FogExp2(0xb7c4d6, 0.018);
      (this.scene.fog as THREE.FogExp2).color.setHex(0xb7c4d6);
      (this.scene.fog as THREE.FogExp2).density = this.prologueEstablishing.isActive ? 0.022 : 0.016;
    } else if (this.scene.fog && !area) {
      this.scene.fog = null;
    }
    if (this.player && area) this.player.root.getWorldPosition(this.worldFeet);
    this.atmosphere.update(camera, this.worldFeet, this.simTime, this.shadowEnabled, this.frameDelta);
    this.pixel.setExplorationBloomStrength(this.atmosphere.bloomStrength);
    this.hubProps.setLighting(this.atmosphere.nightLight);
    this.districts.update(this.simTime, this.atmosphere.nightLight);
    const district = isCityDistrict(this.chapterId) ? getDistrict(this.chapterId) : null;
    const weatherFloor = district?.floorY ?? (area === 'wilderness' && this.wildernessArena ? wildernessFloorY
      : area === 'hub' && this.kingdom ? kingdomFloorY : undefined);
    this.weather.update(this.frameDelta, this.worldFeet, this.progress.data.weather, area !== null, weatherFloor);
    this.audio.setWeatherAmbience(area ? this.progress.data.weather : null);
    if (this.tactics?.active) {
      this.tactics.refreshVisuals();
    } else {
      this.player?.refresh();
      if (!isHub) this.boss?.refresh();
      this.companion?.refresh();
      this.bram?.refresh();
      this.silasAlly?.refresh();
    }
    if (this.chapterId === 'wilderness' && this.wildernessArena) this.wildernessArena.grass?.updateVersion();
    else if (this.chapterId === 'hub' && this.kingdom) this.kingdom.grass?.updateVersion();
    else this.arena?.grass?.updateVersion();

    this.prologueInterlude.setBattleVisible(this.chapterId === 'prologue' && !!this.tactics?.active && this.mode !== 'cutscene');
    this.borderBridge?.update(this.frameDelta);
    frameIllustratedActors(
      camera,
      area ? this.atmosphere.nightLight : 0.12,
      !!area && this.progress.data.weather === 'rain',
      this.resolveSpriteLighting(area, cineActive),
    );
    if (this.borderBridge?.group.visible) {
      this.pixel.pass.setShadow(0, 0, 0, 0, false);
      this.pixel.pass.setBossShadow(0, 0, 0, 0, false);
    }
    this.pixel.begin();
    this.pixel.renderer.render(this.scene, camera);
    this.pixel.end();
  }

  private resolveSpriteLighting(area: 'hub' | 'wilderness' | null, cineActive: boolean): SpriteLightingEnv {
    const lin = (hex: number): THREE.Color => new THREE.Color(hex).convertSRGBToLinear();
    if (this.interiors.active) {
      // Cutaway citadel room: warm torch/hearth top light, cool slate stone bounce, deep contact grounding
      return {
        topLight: new THREE.Color(1.04, 0.91, 0.75),
        groundBounce: new THREE.Color(0.36, 0.39, 0.48),
        fogColor: lin(0x272d3d),
        fogDensity: 0.008,
        exposure: 0.85,
        groundTintStrength: 0.38,
        shadowAlpha: 1.15,
      };
    }
    if (area) {
      return this.atmosphere.getSpriteEnvironment();
    }
    if (this.chapterId === 'prologue' && this.borderBridge?.group.visible) {
      return {
        topLight: new THREE.Color(1.02, 0.94, 0.84),
        groundBounce: new THREE.Color(0.42, 0.47, 0.45),
        fogColor: lin(0xb7c4d6),
        fogDensity: cineActive ? (this.prologueEstablishing.isActive ? 0.018 : 0.013) : 0.007,
        exposure: 0.88,
        groundTintStrength: 0.34,
        shadowAlpha: 1.05,
      };
    }
    if (this.chapterId === 'act1' || this.chapterId === 'wilderness_cave') {
      return {
        topLight: new THREE.Color(1.08, 0.86, 0.70),
        groundBounce: new THREE.Color(0.56, 0.32, 0.26),
        fogColor: lin(0x4a2420),
        fogDensity: 0.008,
        exposure: 0.88,
        groundTintStrength: 0.36,
        shadowAlpha: 1.1,
      };
    }
    if (this.chapterId === 'act2' || this.chapterId === 'rain_memorial') {
      return {
        topLight: new THREE.Color(0.88, 0.97, 1.08),
        groundBounce: new THREE.Color(0.42, 0.52, 0.66),
        fogColor: lin(0x364d6b),
        fogDensity: 0.009,
        exposure: 0.88,
        groundTintStrength: 0.34,
        shadowAlpha: 1.05,
      };
    }
    if (this.chapterId === 'secret_shrine') {
      return {
        topLight: new THREE.Color(0.94, 0.92, 1.02),
        groundBounce: new THREE.Color(0.40, 0.42, 0.50),
        fogColor: lin(0x2e3446),
        fogDensity: 0.009,
        exposure: 0.87,
        groundTintStrength: 0.36,
        shadowAlpha: 1.1,
      };
    }
    // Finale / Astral Spire
    return {
      topLight: new THREE.Color(1.02, 0.94, 1.06),
      groundBounce: new THREE.Color(0.44, 0.38, 0.58),
      fogColor: lin(0x261d3f),
      fogDensity: 0.008,
      exposure: 0.89,
      groundTintStrength: 0.32,
      shadowAlpha: 1.08,
    };
  }

  private publish(): void {
    const stats = this.loop.stats();
    const info = this.pixel.renderer.info;
    const player = this.player;
    const boss = this.boss;
    window.__SPLATBLADE__ = {
      frame: this.frame,
      mode: this.mode,
      fps: Math.round(stats.fps * 10) / 10,
      frameMs: round(stats.frameMs),
      workMs: round(stats.workMs),
      player: player
        ? {
            x: player.root.position.x,
            y: player.root.position.y,
            z: player.root.position.z,
            speed: Math.hypot(player.velocity.x, player.velocity.z),
            facing: player.root.rotation.y,
            dashing: player.dashing,
            dashT: player.dashT,
            dashCooldown: player.dashCooldown,
            hp: player.hp,
          }
        : null,
      camera: {
        x: this.cameraRig.camera.position.x,
        y: this.cameraRig.camera.position.y,
        z: this.cameraRig.camera.position.z,
        pitchDeg: this.cameraRig.pitchDeg,
      },
      render: {
        artWidth: this.pixel.artWidth,
        artHeight: this.pixel.artHeight,
        pixelSize: this.pixel.devicePixel,
        sampleScale: this.pixel.supersample,
        splats:
          ((CHAPTERS[this.chapterId].isHub && this.kingdom ? this.kingdom.meta.count : this.arena?.meta.count) ?? 0) +
          ((CHAPTERS[this.chapterId].isHub && this.kingdom ? this.kingdom.meta.free : this.arena?.meta.free) ?? 0) +
          (player?.model.count ?? 0) +
          (!CHAPTERS[this.chapterId].isHub ? (boss?.model.count ?? 0) : 0) +
          (this.companion?.active ? this.companion.model.count : 0),
        calls: info.render.calls,
        triangles: info.render.triangles,
      },
      canvas: {
        width: this.canvas.width,
        height: this.canvas.height,
        clientWidth: this.canvas.clientWidth,
        clientHeight: this.canvas.clientHeight,
        dpr: this.pixel.dpr,
      },
      heroSource: player?.source ?? 'procedural',
      heroSurfels: player?.model.count ?? 0,
      heroSurfelsInFile: player?.model.fileCount ?? 0,
      rigClips: player?.rig?.clips ?? [],
      rigCurrent: player?.rig?.current ?? null,
      heroPose: player?.anim?.current ?? null,
      actionKind: player?.actionKind ?? 'none',
      bossSource: boss?.source ?? 'procedural',
      bossSurfels: boss?.model.count ?? 0,
      bossSurfelsInFile: boss?.model.fileCount ?? 0,
      bossState: boss?.state ?? 'chase',
      bossHp: boss?.hp ?? 0,
      bossRigClips: boss?.rig?.clips ?? [],
      bossRigCurrent: boss?.rig?.current ?? null,
      bossPose: boss?.anim?.current ?? null,
    };
  }
}

function round(stat: { avg: number; max: number }): { avg: number; max: number } {
  return { avg: Math.round(stat.avg * 100) / 100, max: Math.round(stat.max * 100) / 100 };
}
