// How the two layers sit on the screenshot the preview is composited onto: docs/visuals/mobile-bridge-arrival.jpg,
// third row on the left, the dialogue with Baldo beside the great forge. Coordinates are pixels of the cropped
// frame; the anchor and the shape of the opening were read off that screenshot (docs/verification/red-iron-hearth.md).
export const SOURCE = 'docs/visuals/mobile-bridge-arrival.jpg';
export const CROP = { left: 25, top: 1064, width: 904, height: 420 };

// The bottom-centre anchor both layers share: the middle of the hearth opening's bottom edge.
export const ANCHOR = { x: 228, y: 268 };

// The hearth and the room the embers rise through, for the close shots of the video.
export const CLOSE = { left: 128, top: 92, width: 200, height: 200 };

// The hearth opening: where to look for its glowing panel, and the panel's own colour. Pixels in the box that
// have the panel's hue are the opening seen between the bars; the panel in shadow (under the cross bar) is
// found by flooding from there into pixels that are warm in the same way. Everything else there is iron, ore
// or brick in front of the opening and stays as it is.
export const OPENING = { left: 184, top: 189, width: 88, height: 79 };
export const PANEL = {
  hue: [
    [0.6, 0.82],
    [0.15, 0.34],
  ], // G/R and B/R of the glowing panel; (255,182,60) is 0.71 / 0.24
  luminance: 95, // at least half panel: (255,182,60) is 190
  shadowHue: [
    [0.62, 0.95],
    [0.1, 0.52],
  ], // the same panel shaded by the cross bar; the lit faces of the iron stay below this, and ore lit by it keeps more blue
  shadow: 45,
};
