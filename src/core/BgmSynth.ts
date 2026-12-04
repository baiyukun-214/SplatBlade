// Zero-dependency procedural Web Audio BGM Synthesizer for SplatBlade:
// - 'kingdom': Dawnstar Citadel gentle royal harp arpeggio & warm string pad
// - 'battle' : Heroic minor war-drum pulse & tense ostinato (speeds up in Phase II!)
// - 'victory': Uplifting royal fanfare cadence
// Automatically unlocks on first user gesture and respects global mute toggle.

export type BgmTheme = 'none' | 'kingdom' | 'battle' | 'victory';

const KINGDOM_NOTES = [293.66, 349.23, 440.0, 523.25, 587.33, 523.25, 440.0, 349.23]; // D minor / F major gentle harp
const BATTLE_BASS = [110.0, 110.0, 130.81, 146.83, 110.0, 110.0, 164.81, 146.83];     // A minor heroic ostinato
const BATTLE_LEAD = [440.0, 0, 523.25, 493.88, 440.0, 0, 659.25, 587.33];
const VICTORY_CHORD = [293.66, 369.99, 440.0, 587.33];                                // D major triumphant

export class BgmSynth {
  private ctx: AudioContext | null = null;
  private masterGain: GainNode | null = null;
  private theme: BgmTheme = 'none';
  private phase2 = false;
  private muted = false;
  private stepIndex = 0;
  private stepTimer = 0;
  private victoryPlayed = false;

  get currentTheme(): BgmTheme {
    return this.theme;
  }

  setTheme(theme: BgmTheme): void {
    if (this.theme === theme) return;
    this.theme = theme;
    this.stepIndex = 0;
    this.stepTimer = 0;
    this.victoryPlayed = false;
    if (theme === 'none') {
      this.fadeMaster(0, 0.25);
    } else if (!this.muted) {
      this.fadeMaster(0.16, 0.4);
    }
  }

  setPhase2(on: boolean): void {
    this.phase2 = on;
  }

  setMuted(muted: boolean): void {
    this.muted = muted;
    this.fadeMaster(muted || this.theme === 'none' ? 0 : 0.16, 0.15);
  }

  /** Must be called from a user gesture or safely ticked every frame. */
  unlock(): void {
    if (this.ctx) {
      if (this.ctx.state === 'suspended') {
        void this.ctx.resume();
      }
      return;
    }
    const AudioCtx = window.AudioContext || (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
    if (!AudioCtx) return;
    this.ctx = new AudioCtx();
    this.masterGain = this.ctx.createGain();
    this.masterGain.gain.value = this.muted || this.theme === 'none' ? 0 : 0.16;
    this.masterGain.connect(this.ctx.destination);
  }

  update(dt: number): void {
    if (this.muted || this.theme === 'none' || !this.ctx || this.ctx.state !== 'running') return;

    if (this.theme === 'victory') {
      if (!this.victoryPlayed) {
        this.victoryPlayed = true;
        this.playVictoryFanfare();
      }
      return;
    }

    const stepDur =
      this.theme === 'kingdom'
        ? 0.42
        : this.phase2
          ? 0.18
          : 0.23;

    this.stepTimer -= dt;
    if (this.stepTimer > 0) return;
    this.stepTimer += stepDur;

    if (this.theme === 'kingdom') {
      const freq = KINGDOM_NOTES[this.stepIndex % KINGDOM_NOTES.length];
      this.playTone(freq, 'triangle', 0.36, 0.55);
      if (this.stepIndex % 8 === 0) {
        this.playTone(freq * 0.5, 'sine', 0.22, 2.6); // warm pad root
      }
    } else if (this.theme === 'battle') {
      const idx = this.stepIndex % BATTLE_BASS.length;
      const bass = BATTLE_BASS[idx];
      this.playTone(bass, 'sawtooth', 0.24, 0.16, 420);
      if (idx % 2 === 0) {
        this.playDrum(idx === 0 ? 72 : 58, 0.28);
      }
      const lead = BATTLE_LEAD[idx];
      if (lead > 0 && (this.phase2 || this.stepIndex % 16 >= 8)) {
        this.playTone(this.phase2 ? lead * 1.122 : lead, 'square', 0.11, 0.22, 1200);
      }
    }

    this.stepIndex++;
  }

  dispose(): void {
    if (this.ctx) {
      void this.ctx.close();
      this.ctx = null;
      this.masterGain = null;
    }
  }

  private fadeMaster(target: number, seconds: number): void {
    if (!this.ctx || !this.masterGain) return;
    const now = this.ctx.currentTime;
    this.masterGain.gain.cancelScheduledValues(now);
    this.masterGain.gain.setTargetAtTime(target, now, Math.max(0.02, seconds * 0.35));
  }

  private playTone(freq: number, type: OscillatorType, vol: number, dur: number, lowpassHz = 1800): void {
    if (!this.ctx || !this.masterGain) return;
    const now = this.ctx.currentTime;
    const osc = this.ctx.createOscillator();
    const filter = this.ctx.createBiquadFilter();
    const gain = this.ctx.createGain();

    osc.type = type;
    osc.frequency.setValueAtTime(freq, now);
    filter.type = 'lowpass';
    filter.frequency.setValueAtTime(lowpassHz, now);

    gain.gain.setValueAtTime(0.0001, now);
    gain.gain.linearRampToValueAtTime(vol, now + 0.02);
    gain.gain.exponentialRampToValueAtTime(0.0001, now + dur);

    osc.connect(filter);
    filter.connect(gain);
    gain.connect(this.masterGain);
    osc.start(now);
    osc.stop(now + dur + 0.04);
  }

  private playDrum(startHz: number, vol: number): void {
    if (!this.ctx || !this.masterGain) return;
    const now = this.ctx.currentTime;
    const osc = this.ctx.createOscillator();
    const gain = this.ctx.createGain();
    osc.type = 'sine';
    osc.frequency.setValueAtTime(startHz, now);
    osc.frequency.exponentialRampToValueAtTime(28, now + 0.14);
    gain.gain.setValueAtTime(vol, now);
    gain.gain.exponentialRampToValueAtTime(0.0001, now + 0.18);
    osc.connect(gain);
    gain.connect(this.masterGain);
    osc.start(now);
    osc.stop(now + 0.2);
  }

  private playVictoryFanfare(): void {
    VICTORY_CHORD.forEach((freq, i) => {
      window.setTimeout(() => {
        if (!this.muted) this.playTone(freq, 'triangle', 0.32, 1.4, 2400);
      }, i * 110);
    });
  }
}
