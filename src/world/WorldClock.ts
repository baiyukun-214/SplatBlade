export const TIMES_OF_DAY = ['dawn', 'noon', 'dusk', 'night'] as const;
export type TimeOfDay = typeof TIMES_OF_DAY[number];
export type Weather = 'clear' | 'rain' | 'starlight_mist';

export interface WorldClockState {
  day: number;
  timeOfDay: TimeOfDay;
  weather: Weather;
}

export type WaitChoice = 'dusk' | 'night' | 'tomorrow';

const SECONDS_PER_PHASE = 360;
export const TIME_LABELS: Record<TimeOfDay, string> = { dawn: '清晨', noon: '正午', dusk: '黄昏', night: '深夜' };
export const WEATHER_LABELS: Record<Weather, string> = { clear: '晴朗', rain: '细雨', starlight_mist: '星雾' };
export const INITIAL_CLOCK: Readonly<WorldClockState> = { day: 1, timeOfDay: 'dawn', weather: 'clear' };

export function readWorldClock(saved: Partial<WorldClockState>): WorldClockState {
  return {
    day: typeof saved.day === 'number' && Number.isSafeInteger(saved.day) && saved.day > 0 ? saved.day : INITIAL_CLOCK.day,
    timeOfDay: saved.timeOfDay && TIMES_OF_DAY.includes(saved.timeOfDay) ? saved.timeOfDay : INITIAL_CLOCK.timeOfDay,
    weather: saved.weather && Object.hasOwn(WEATHER_LABELS, saved.weather) ? saved.weather : INITIAL_CLOCK.weather,
  };
}

export class WorldClock {
  private elapsed = 0;

  constructor(
    private readonly getState: () => WorldClockState,
    private readonly setState: (next: WorldClockState) => void,
    private readonly random = Math.random,
  ) {}

  update(dt: number): void {
    this.elapsed += dt;
    while (this.elapsed >= SECONDS_PER_PHASE) {
      this.elapsed -= SECONDS_PER_PHASE;
      const phase = TIMES_OF_DAY.indexOf(this.getState().timeOfDay);
      this.advance(phase === TIMES_OF_DAY.length - 1 ? 'tomorrow' : TIMES_OF_DAY[phase + 1]);
    }
  }

  wait(choice: WaitChoice): void {
    if (choice !== 'tomorrow' && TIMES_OF_DAY.indexOf(choice) <= TIMES_OF_DAY.indexOf(this.getState().timeOfDay)) return;
    this.elapsed = 0;
    this.advance(choice);
  }

  private advance(target: TimeOfDay | 'tomorrow'): void {
    const current = this.getState();
    if (target === 'tomorrow') {
      const roll = this.random();
      const weather = roll < 0.46 ? 'clear' : roll < 0.9 ? 'rain' : 'starlight_mist';
      this.setState({ day: current.day + 1, timeOfDay: 'dawn', weather });
    } else {
      const weather = target === 'night' && current.weather === 'clear' && this.random() < 0.45
        ? 'starlight_mist'
        : current.weather;
      this.setState({ ...current, timeOfDay: target, weather });
    }
  }
}
