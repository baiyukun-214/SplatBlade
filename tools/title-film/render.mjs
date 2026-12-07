// Offline capture: KNIGHT_GLB=/local/path/Knight.glb node tools/title-film/render.mjs
// Add --proof <folder> for storyboards or --model-proof <folder> for neutral lighting studies.
// Source: Bento Pack, https://darkplates.itch.io/dark-fantasy-knight-free (GLB edition).
// CHROME_BIN may point to another local Chromium installation. Requires ffmpeg.
import { createServer } from 'node:http';
import { readFile, writeFile, mkdtemp, mkdir, rm, rename, access } from 'node:fs/promises';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { resolve, join, extname } from 'node:path';
import { tmpdir } from 'node:os';
import { fileURLToPath } from 'node:url';

if (!process.env.KNIGHT_GLB) throw Error('Set KNIGHT_GLB to the locally licensed Knight.glb from Bento Pack.');
await access(process.env.KNIGHT_GLB);
const root = fileURLToPath(new URL('../../', import.meta.url));
const modelStudy = process.argv[2] === '--model-proof';
const proof = modelStudy || process.argv[2] === '--proof';
const out = proof ? resolve(process.argv[3]) : join(root, 'public/art/cinematics');
const fps = 24, seconds = 16;
const frames = modelStudy ? [0,1,2] : proof ? [0, 2.8, 5.6, 6.4, 8.4, 10.5, 12.3, 14.4, 15.95] : Array.from({length: fps * seconds}, (_, i) => i / fps);
const profile = await mkdtemp(join(tmpdir(), 'splatblade-film-'));
await mkdir(out, {recursive:true});
const film = join(out, '.dawnstar.rendering.mp4');
const poster = join(out, '.dawnstar-poster.rendering.jpg');
const chromeBin = process.env.CHROME_BIN || (process.platform === 'darwin' ? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome' : 'chromium');
let encoder, chrome, received = 0;
let lastProgress = Date.now();
const done = Promise.withResolvers();
const html = `<!doctype html><meta charset=utf-8><script type=importmap>{"imports":{"three":"/three/build/three.module.js","three/addons/":"/three/examples/jsm/"}}</script><script type=module>
try {
 const {makeFilm,makeStudy}=await import('/film/scene.mjs');
 const modelStudy=${modelStudy};
 const film=await (modelStudy ? makeStudy : makeFilm)(${proof ? 768 : 1600},${proof ? 432 : 900});
 for(const [i,time] of ${JSON.stringify(frames)}.entries()){
   film.frame(time);
   const jpg=await new Promise(r=>film.canvas.toBlob(r,'image/jpeg',.965));
   const response=await fetch('/frame/'+i,{method:'POST',body:jpg});
   if(!response.ok)throw Error(await response.text());
 }
 await fetch('/finished',{method:'POST'});
} catch(e){await fetch('/failure',{method:'POST',body:String(e.stack || e)})}
</script>`;
const server = createServer(async (req,res) => {
  try {
    if (req.method === 'POST') {
      if (req.headers.origin !== origin) throw Error('Unexpected origin');
      const chunks = [];
      for await (const bytes of req) chunks.push(bytes);
      const data = Buffer.concat(chunks);
      if (req.url === '/failure') throw Error(data.toString());
      if (req.url === '/finished') {
        if (received !== frames.length) throw Error('Incomplete frame sequence');
        res.end('ok'); done.resolve(); return;
      }
      if (req.url !== '/frame/' + received || data[0] !== 255 || data[1] !== 216) throw Error('Invalid or out-of-order frame');
      if (proof) await writeFile(join(out, String(received).padStart(2,'0')+'.jpg'), data);
      else {
        if (received === 0) await writeFile(poster,data);
        if (!encoder.stdin.write(data)) await once(encoder.stdin,'drain');
      }
      received++;
      lastProgress = Date.now();
      if (received % 48 === 0) console.log('Rendered', received, '/', frames.length);
      res.end('ok');
      return;
    }
    if(req.url==='/') {res.setHeader('Content-Type','text/html');res.end(html);return;}
    if(req.url === '/input/knight.glb' && process.env.KNIGHT_GLB) {
      const raw = await readFile(process.env.KNIGHT_GLB);
      res.setHeader('Content-Type','model/gltf-binary');res.end(raw);return;
    }
    const routes = {'/film/':'tools/title-film','/three/':'node_modules/three','/models/':'public/models'};
    const prefix = Object.keys(routes).find(p=>req.url.startsWith(p));
    const path = prefix && decodeURIComponent(new URL(req.url,'http://localhost').pathname).slice(prefix.length);
    if(!path || path.includes('..') || !['.mjs','.js','.glb'].includes(extname(path))){res.writeHead(404).end();return;}
    const data = await readFile(join(root,routes[prefix],path));
    res.setHeader('Content-Type',path.endsWith('.glb')?'model/gltf-binary':'text/javascript'); res.end(data);
  } catch(e) { res.writeHead(500).end(String(e)); done.reject(e); }
});
await new Promise(r=>server.listen(0,'127.0.0.1',r));
const origin = 'http://127.0.0.1:'+server.address().port;
const watchdog = setInterval(()=>{if (Date.now()-lastProgress>120_000) done.reject(Error('No frame received for two minutes'));},10000);
try {
  if (!proof) {
    encoder=spawn('ffmpeg',['-hide_banner','-loglevel','error','-y','-f','image2pipe','-framerate',String(fps),'-c:v','mjpeg','-i','pipe:0','-c:v','libx264','-preset','medium','-crf','20','-pix_fmt','yuv420p','-movflags','+faststart',film],{stdio:['pipe','ignore','inherit']});
    encoder.on('error',done.reject); encoder.stdin.on('error',done.reject);
    encoder.once('exit',code=>{if(code!==0) done.reject(Error('ffmpeg exit '+code));});
  }
  chrome=spawn(chromeBin,['--headless','--no-first-run','--no-default-browser-check','--disable-background-networking','--disable-extensions','--disable-dev-shm-usage','--user-data-dir='+profile,origin],{stdio:'ignore'});
  chrome.on('error',done.reject);
  chrome.once('exit',code=>{if(received!==frames.length) done.reject(Error('Renderer exited '+code));});
  await done.promise;
  if (encoder) {
    const closed=once(encoder,'close'); encoder.stdin.end();
    const [code]=await closed;
    if(code!==0) throw Error('Encoder failed');
    await access(film); await rename(film,join(out,'dawnstar.mp4')); await rename(poster,join(out,'dawnstar-poster.jpg'));
  }
  console.log('Finished',out);
} finally {
  clearInterval(watchdog); encoder?.kill(); if(chrome?.pid && chrome.exitCode===null) {const quit=once(chrome,'close');chrome.kill();await quit;}
  server.closeAllConnections();server.close();
  await rm(profile,{recursive:true,force:true,maxRetries:4,retryDelay:200});
  if(!proof) {await rm(film,{force:true});await rm(poster,{force:true});}
}
