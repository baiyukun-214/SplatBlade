// Look-development switches in the page address, for tuning the pixel look:
//   ?px=4        art pixel size in CSS pixels (default 1 = HD-2.5D)
//   ?ss=1        one sample per pixel instead of 2×2 supersampling
//   ?outline=0   no darker silhouette pixels
//   ?quant=1     enable palette snapping (off by default for HD-2.5D)
//   ?crisp=0     classic soft, blended Gaussians
//   ?shadow=0    no hero contact or exploration directional shadows
//   ?bloom=0     no exploration bloom
//   ?detail=1    every surfel of the hero and Boss models instead of a share

const params = new URLSearchParams(location.search);
const num = (key: string, fallback: number): number => {
  const v = params.has(key) ? Number(params.get(key)) : NaN;
  return Number.isFinite(v) && v > 0 ? v : fallback;
};
const flag = (key: string, fallback: boolean): boolean => (params.has(key) ? params.get(key) !== '0' : fallback);

export const settings = {
  cssPixel: num('px', 1),
  supersample: num('ss', 2) === 1 ? 1 : 2,
  outline: flag('outline', true),
  quantise: flag('quant', false),
  crisp: flag('crisp', true),
  shadow: flag('shadow', true),
  bloom: flag('bloom', true),
  /** Share of each converted model's surfels the game draws; default 1.0 for HD-2.5D silhouettes. */
  modelDetail: Math.min(1, num('detail', 1.0)),
};
