// Where the two effects go on the two source screenshots. All coordinates are pixels of the 904 × 420 crop of
// each screenshot, measured on the crops themselves (see docs/verification/red-iron-plumes.md).

// ---- 01 the great forge's chimney, in the town
export const TOWN = {
  source: 'docs/visuals/mobile-bridge-arrival.jpg', // 1896 × 2060, second row, left
  crop: { left: 25, top: 573, width: 904, height: 420 },
};
// The mouth of the stack, bottom-centre anchor of the smoke frames, in the town crop. The scene is unlit here,
// so it is measured from small differences: the top hoop of the stack (about 1.4 units across, 28 px) is the
// brighter band of rows 0–11, x 181–208, and the shaft below (rows 18–34) is the darker run x 180–206. The
// axis is x ≈ 193 on both, so verticals do not lean. Rows 0–15 are the lit crown; the stack's own top is at or
// above the picture's top edge, and the smoke starts on the crown and leaves the picture going up.
export const MOUTH = { x: 193, y: 12 };
// The chimney corner of the crop, for the video's enlarged inset.
export const CHIMNEY = { left: 130, top: 0, width: 120, height: 60 };
// The one string-light bulb in front of the smoke, at (199, 12): a dim warm pixel, rgb (79, 73, 57), that
// stays on top of the smoke. Nothing in the furnace crop is in front of the steam.
export const LIGHTS = { minRed: 70, minLuma: 60, warm: 14, bulb: { x: 199, y: 12 } };

// ---- 02 a grate of the furnace core
export const FOUNDRY = {
  source: 'docs/visuals/mobile-foundry-lake.jpg', // 1896 × 1569, first row, right
  crop: { left: 967, top: 82, width: 904, height: 420 },
};
// The empty grate near (518, 212) of the task. Its face spans x 497–538, y 193–223; the six bright slits run
// from y ≈ 199 to y ≈ 220 at x ≈ 505.5, 511.5, 517.5, 523.5, 529.5, 535.5, each leaning 4 px to the right
// going down. The anchor is the centre of the face, where the engine puts the spray (cell centre, 0.09 up).
export const GRATE = {
  anchor: { x: 519, y: 208 },
  slitX: [-13.5, -7.5, -1.5, 4.5, 10.5, 16.5], // slit centres relative to the anchor
  slitTop: -9, // y of a slit's far end, relative to the anchor
  slitLength: 21, // rows from the far end to the near end
  slitLean: 4, // px to the right over that length
  jets: [0, 2, 4], // the slits the three streams rise from
};
// The grate and its neighbours, for the video's enlarged inset: clear of the「回流阀」panel at the lower left.
export const CELL = { left: 455, top: 150, width: 130, height: 112 };
// The arena's lattice on the screenshot, as well as it can be measured: one cell is 1.48 units, and the steps
// below are the averages over the grates that show clearly (about 48.5 px along x, 32 px along z, the whole
// arena being in perspective). The simple board of the eight-grate check is drawn from these; it is a
// schematic of the eight cells' arrangement and spacing, not a copy of the arena.
export const LATTICE = {
  origin: GRATE.anchor, // grid cell (6, 2)
  xStep: [48.5, -1.5],
  zStep: [5, 32],
  cols: 10,
  rows: 6,
  lava: [[4, 0], [5, 0], [5, 1], [6, 2], [6, 3], [5, 4], [4, 5], [5, 5]], // Arena.LAVA_CELLS
};
