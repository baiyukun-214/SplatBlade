// Zero-dependency procedural Web Audio SFX synthesizer for crisp combat feel:
// dash whoosh, sword slash, critical impact metallic ring, telegraph charge, and ground slam boom.

import type { Weather } from '../world/WorldClock';

const WEATHER_AUDIO: Record<Weather, { frequency: number; q: number; volume: number }> = {
  clear: { frequency: 315, q: 0.58, volume: 0.035 },
  rain: { frequency: 1850, q: 0.64, volume: 0.14 },
  starlight_mist: { frequency: 635, q: 1.1, volume: 0.052 },
};

interface AmbienceTrack {
  weather: Weather;
  source: AudioBufferSourceNode;
  gain: GainNode;
  level: number;
}

export class AudioSynth {
  private ctx: AudioContext | null = null;
  private noiseBuffer: AudioBuffer | null = null;
  private ambienceBuffer: AudioBuffer | null = null;
  private ambience: AmbienceTrack | null = null;
  enabled = true;

  private ensureContext(): AudioContext | null {
    if (!this.enabled) return null;
    if (!this.ctx) {
      const AudioCtx = window.AudioContext || (window as unknown as { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
      if (!AudioCtx) return null;
      this.ctx = new AudioCtx();
    }
    if (this.ctx.state === 'suspended') {
      void this.ctx.resume();
    }
    if (!this.noiseBuffer && this.ctx) {
      const len = Math.floor(this.ctx.sampleRate * 0.5);
      const buf = this.ctx.createBuffer(1, len, this.ctx.sampleRate);
      const data = buf.getChannelData(0);
      for (let i = 0; i < len; i++) data[i] = Math.random() * 2 - 1;
      this.noiseBuffer = buf;
    }
    return this.ctx;
  }

  /** Allows the outdoor sound bed to start from the same gesture as the score. */
  unlock(): void {
    this.ensureContext();
  }

  setWeatherAmbience(weather: Weather | null, gain = 1): void {
    const ctx = this.ctx;
    if (!ctx || ctx.state === 'closed') return;
    if (!this.enabled) weather = null;
    const previous = this.ambience;
    const level = weather ? WEATHER_AUDIO[weather].volume * Math.min(1, Math.max(0, gain)) : 0;
    const now = ctx.currentTime;

    if (previous?.weather === weather) {
      if (Math.abs(level - previous.level) > 0.001) {
        previous.level = level;
        previous.gain.gain.setTargetAtTime(level, now, 0.28);
      }
      return;
    }
    if (previous) {
      previous.gain.gain.setTargetAtTime(0, now, 0.22);
      previous.source.stop(now + 1.2);
      this.ambience = null;
    }
    if (!weather || ctx.state !== 'running') return;

    if (!this.ambienceBuffer) {
      const buffer = ctx.createBuffer(1, Math.round(ctx.sampleRate * 4), ctx.sampleRate);
      const samples = buffer.getChannelData(0);
      let wind = 0;
      for (let i = 0; i < samples.length; i++) {
        const white = Math.random() * 2 - 1;
        wind = wind * 0.98 + white * 0.02;
        samples[i] = (white * 0.56 + wind * 2.0) * (0.86 + Math.sin(2 * Math.PI * i / samples.length) * 0.14);
      }
      const crossfadeSamples = 128;
      for (let i = 0; i < crossfadeSamples; i++) {
        const end = samples.length - crossfadeSamples + i;
        const blend = i / crossfadeSamples;
        samples[end] = samples[end] * (1 - blend) + samples[i] * blend;
      }
      this.ambienceBuffer = buffer;
    }

    const source = ctx.createBufferSource();
    source.buffer = this.ambienceBuffer;
    source.loop = true;
    const filter = ctx.createBiquadFilter();
    filter.type = 'bandpass';
    filter.frequency.value = WEATHER_AUDIO[weather].frequency;
    filter.Q.value = WEATHER_AUDIO[weather].q;
    const volume = ctx.createGain();
    volume.gain.setValueAtTime(0, now);
    volume.gain.setTargetAtTime(level, now, 0.34);
    source.connect(filter).connect(volume).connect(ctx.destination);
    source.onended = () => {
      source.disconnect();
      filter.disconnect();
      volume.disconnect();
    };
    source.start(now);
    this.ambience = { weather, source, gain: volume, level };
  }

  playDash(): void {
    const ctx = this.ensureContext();
    if (!ctx || !this.noiseBuffer) return;
    const now = ctx.currentTime;
    const src = ctx.createBufferSource();
    src.buffer = this.noiseBuffer;
    const filter = ctx.createBiquadFilter();
    filter.type = 'bandpass';
    filter.frequency.setValueAtTime(900, now);
    filter.frequency.exponentialRampToValueAtTime(280, now + 0.14);
    filter.Q.value = 1.6;
    const gain = ctx.createGain();
    gain.gain.setValueAtTime(0.001, now);
    gain.gain.linearRampToValueAtTime(0.14, now + 0.02);
    gain.gain.exponentialRampToValueAtTime(0.001, now + 0.16);
    src.connect(filter).connect(gain).connect(ctx.destination);
    src.start(now);
    src.stop(now + 0.17);
  }

  playSlash(): void {
    const ctx = this.ensureContext();
    if (!ctx || !this.noiseBuffer) return;
    const now = ctx.currentTime;
    // Crisp blade whip noise
    const src = ctx.createBufferSource();
    src.buffer = this.noiseBuffer;
    const bp = ctx.createBiquadFilter();
    bp.type = 'bandpass';
    bp.frequency.setValueAtTime(2400, now);
    bp.frequency.exponentialRampToValueAtTime(520, now + 0.18);
    bp.Q.value = 1.4;
    const g = ctx.createGain();
    g.gain.setValueAtTime(0.001, now);
    g.gain.linearRampToValueAtTime(0.22, now + 0.015);
    g.gain.exponentialRampToValueAtTime(0.001, now + 0.2);
    src.connect(bp).connect(g).connect(ctx.destination);
    src.start(now);
    src.stop(now + 0.21);

    // Metallic edge ping
    const osc = ctx.createOscillator();
    osc.type = 'triangle';
    osc.frequency.setValueAtTime(680, now);
    osc.frequency.exponentialRampToValueAtTime(210, now + 0.11);
    const og = ctx.createGain();
    og.gain.setValueAtTime(0.12, now);
    og.gain.exponentialRampToValueAtTime(0.001, now + 0.12);
    osc.connect(og).connect(ctx.destination);
    osc.start(now);
    osc.stop(now + 0.13);
  }

  playCrit(): void {
    const ctx = this.ensureContext();
    if (!ctx || !this.noiseBuffer) return;
    const now = ctx.currentTime;
    // Punchy low impact thud
    const sub = ctx.createOscillator();
    sub.type = 'sine';
    sub.frequency.setValueAtTime(160, now);
    sub.frequency.exponentialRampToValueAtTime(42, now + 0.22);
    const sg = ctx.createGain();
    sg.gain.setValueAtTime(0.32, now);
    sg.gain.exponentialRampToValueAtTime(0.001, now + 0.24);
    sub.connect(sg).connect(ctx.destination);
    sub.start(now);
    sub.stop(now + 0.25);

    // High crystalline crit chime
    for (const freq of [1320, 1980]) {
      const osc = ctx.createOscillator();
      osc.type = 'square';
      osc.frequency.setValueAtTime(freq, now);
      osc.frequency.exponentialRampToValueAtTime(freq * 0.88, now + 0.26);
      const g = ctx.createGain();
      g.gain.setValueAtTime(0.07, now);
      g.gain.exponentialRampToValueAtTime(0.001, now + 0.28);
      osc.connect(g).connect(ctx.destination);
      osc.start(now);
      osc.stop(now + 0.29);
    }
  }

  playCharge(): void {
    const ctx = this.ensureContext();
    if (!ctx) return;
    const now = ctx.currentTime;
    const osc = ctx.createOscillator();
    osc.type = 'sawtooth';
    osc.frequency.setValueAtTime(140, now);
    osc.frequency.exponentialRampToValueAtTime(420, now + 0.42);
    const lp = ctx.createBiquadFilter();
    lp.type = 'lowpass';
    lp.frequency.setValueAtTime(600, now);
    lp.frequency.exponentialRampToValueAtTime(1800, now + 0.42);
    const g = ctx.createGain();
    g.gain.setValueAtTime(0.001, now);
    g.gain.linearRampToValueAtTime(0.09, now + 0.36);
    g.gain.exponentialRampToValueAtTime(0.001, now + 0.44);
    osc.connect(lp).connect(g).connect(ctx.destination);
    osc.start(now);
    osc.stop(now + 0.45);
  }

  playSlam(): void {
    const ctx = this.ensureContext();
    if (!ctx || !this.noiseBuffer) return;
    const now = ctx.currentTime;
    // Heavy sub-bass seismic slam
    const sub = ctx.createOscillator();
    sub.type = 'sine';
    sub.frequency.setValueAtTime(120, now);
    sub.frequency.exponentialRampToValueAtTime(28, now + 0.45);
    const sg = ctx.createGain();
    sg.gain.setValueAtTime(0.4, now);
    sg.gain.exponentialRampToValueAtTime(0.001, now + 0.48);
    sub.connect(sg).connect(ctx.destination);
    sub.start(now);
    sub.stop(now + 0.5);

    // Rock debris rumble
    const src = ctx.createBufferSource();
    src.buffer = this.noiseBuffer;
    const lp = ctx.createBiquadFilter();
    lp.type = 'lowpass';
    lp.frequency.setValueAtTime(750, now);
    lp.frequency.exponentialRampToValueAtTime(140, now + 0.42);
    const ng = ctx.createGain();
    ng.gain.setValueAtTime(0.28, now);
    ng.gain.exponentialRampToValueAtTime(0.001, now + 0.45);
    src.connect(lp).connect(ng).connect(ctx.destination);
    src.start(now);
    src.stop(now + 0.46);
  }

  playBell(): void {
    const ctx = this.ensureContext();
    if (!ctx) return;
    const now = ctx.currentTime;
    for (const [frequency, volume, duration] of [[164, 0.10, 2.25], [278, 0.07, 1.8], [418, 0.04, 1.1], [683, 0.025, 0.68]]) {
      const partial = ctx.createOscillator();
      partial.frequency.value = frequency;
      const envelope = ctx.createGain();
      envelope.gain.setValueAtTime(0.0001, now);
      envelope.gain.linearRampToValueAtTime(volume, now + 0.012);
      envelope.gain.exponentialRampToValueAtTime(0.0001, now + duration);
      partial.connect(envelope).connect(ctx.destination);
      partial.start(now);
      partial.stop(now + duration);
    }
  }

  playTitleResonance(): void {
    const ctx = this.ensureContext();
    if (!ctx) return;
    const now = ctx.currentTime;
    for (const [delay, frequency, volume] of [[0, 440, 0.075], [0.09, 660, 0.055], [0.18, 880, 0.044], [0.38, 587.33, 0.045]]) {
      const start = now + delay;
      const oscillator = ctx.createOscillator();
      oscillator.type = 'sine';
      oscillator.frequency.value = frequency;
      const gain = ctx.createGain();
      gain.gain.setValueAtTime(0.0001, start);
      gain.gain.linearRampToValueAtTime(volume, start + 0.012);
      gain.gain.exponentialRampToValueAtTime(0.0001, start + 0.75);
      oscillator.connect(gain).connect(ctx.destination);
      oscillator.start(start);
      oscillator.stop(start + 0.76);
    }
  }

  dispose(): void {
    this.ambience?.source.stop();
    this.ambience = null;
    this.ambienceBuffer = null;
    this.noiseBuffer = null;
    if (this.ctx) {
      void this.ctx.close();
      this.ctx = null;
    }
  }
}
