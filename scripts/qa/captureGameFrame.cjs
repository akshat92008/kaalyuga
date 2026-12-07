const fs = require('node:fs/promises');
const path = require('node:path');

const sessions = new WeakMap();

/** Capture the composed viewport, including the game's layered WebGL and 2D canvases. */
async function captureGameFrame(page, destination) {
  let pending = sessions.get(page);
  if (!pending) {
    pending = page.context().newCDPSession(page);
    sessions.set(page, pending);
  }
  const session = await pending;
  // A held attack frame can outlive DOM animations or web fonts on a busy software GPU.
  const jpeg = path.extname(destination) === '.jpg';
  const { data } = await session.send('Page.captureScreenshot', {
    format: jpeg ? 'jpeg' : 'png',
    quality: jpeg ? 84 : undefined,
    fromSurface: true,
    captureBeyondViewport: false,
  });
  await fs.mkdir(path.dirname(destination), { recursive: true });
  await fs.writeFile(destination, Buffer.from(data, 'base64'));
}

module.exports = { captureGameFrame };
