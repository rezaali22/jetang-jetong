#!/usr/bin/env node
// Renders screens of the clickable prototype (the "Prototipe Jetang Jetong"
// artifact, saved as a folder with its assets/) to PNG frames in a headless
// Chromium, so the game can play them as video. Every CSS animation is paused
// and stepped by hand, so the frames are exact and do not depend on speed.
//
//   node tools/asset-pipeline/capture_get_ready.mjs <prototype/index.html> <out dir> <what> [fps] [seconds]
//
//   <what>  ready1 | ready2 | ready3   the Get Ready screens (frames, 30 fps, 3.6 s)
//           maze                       the title intro's maze backdrop (one still)
//
// Then turn frames into video with frames_to_ogv.gd (see its header).
// Chromium: $CHROME, else Playwright's chrome-headless-shell in ~/.cache/ms-playwright.
// Needs Node 22+ (built-in WebSocket). The page loads its fonts from Google Fonts.
//
// $BALOO_800=<file.ttf> swaps in a static Baloo 2 ExtraBold. Chromium draws
// thin lines inside stroked letters of the variable font (its contours
// overlap); a static instance without overlaps has none. Make one with:
//   uvx --from 'fonttools[pathops]' fonttools varLib.instancer \
//     assets/fonts/Baloo2-Variable.ttf wght=800 --remove-overlaps -o Baloo2-800.ttf
import { spawn } from "node:child_process";
import { mkdirSync, writeFileSync, readdirSync, existsSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir, homedir } from "node:os";
import { join, resolve } from "node:path";
import { pathToFileURL } from "node:url";

const [html, outDir, what, fpsArg, secondsArg] = process.argv.slice(2);
if (!html || !outDir || !what) {
  console.error("usage: capture_get_ready.mjs <prototype/index.html> <out dir> <ready1|ready2|ready3|maze> [fps] [seconds]");
  process.exit(2);
}
const FPS = Number(fpsArg || 30);
const SECONDS = Number(secondsArg || 3.6);
const W = 1280, H = 720, PORT = 9300 + Math.floor(Math.random() * 500);

function findChrome() {
  if (process.env.CHROME) return process.env.CHROME;
  const base = join(homedir(), ".cache", "ms-playwright");
  for (const d of existsSync(base) ? readdirSync(base).sort().reverse() : []) {
    const p = join(base, d, "chrome-headless-shell-linux64", "chrome-headless-shell");
    if (d.startsWith("chromium_headless_shell") && existsSync(p)) return p;
  }
  throw new Error("No Chromium found: set CHROME=/path/to/chrome");
}

const profile = mkdtempSync(join(tmpdir(), "jj-capture-"));
const chrome = spawn(findChrome(), [
  "--headless", `--remote-debugging-port=${PORT}`, `--user-data-dir=${profile}`,
  "--allow-file-access-from-files", "--hide-scrollbars", "--force-device-scale-factor=1",
  `--window-size=${W},${H}`, "about:blank",
], { stdio: "ignore" });

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function pageSocket() {
  for (let i = 0; i < 100; i++) {
    try {
      const list = await (await fetch(`http://127.0.0.1:${PORT}/json/list`)).json();
      const page = list.find((t) => t.type === "page");
      if (page) return page.webSocketDebuggerUrl;
    } catch { /* not up yet */ }
    await sleep(100);
  }
  throw new Error("Chromium did not start");
}

let ws, nextId = 1;
const pending = new Map();
const waiters = [];
function send(method, params = {}) {
  const id = nextId++;
  ws.send(JSON.stringify({ id, method, params }));
  return new Promise((res, rej) => pending.set(id, { res, rej }));
}
function once(method) {
  return new Promise((res) => waiters.push({ method, res }));
}
async function evaluate(expression) {
  const r = await send("Runtime.evaluate", { expression, awaitPromise: true, returnByValue: true });
  if (r.exceptionDetails) throw new Error(JSON.stringify(r.exceptionDetails));
  return r.result.value;
}

// Shows one screen alone at 1280x720 in the top-left corner, with the
// prototype's control bar, toasts and studio card out of the way.
const BALOO_800 = process.env.BALOO_800 ? pathToFileURL(resolve(process.env.BALOO_800)).href : "";
const SETUP = (sel, extra) => `(async () => {
  if (${JSON.stringify(BALOO_800)}) {
    const st = document.createElement("style");
    st.textContent = "@font-face{font-family:'Baloo 2';font-weight:800;src:url(${BALOO_800})}";
    document.head.appendChild(st);
    await document.fonts.load("800 60px 'Baloo 2'");
  }
  await document.fonts.ready;
  for (const id of ["bar", "toast", "studio", "joinModal"]) { const e = document.getElementById(id); if (e) e.remove(); }
  document.body.style.cssText = "margin:0;background:#000;overflow:hidden";
  const frame = document.getElementById("frame"), box = document.getElementById("box"), wrap = document.getElementById("wrap");
  wrap.style.cssText = "position:fixed;inset:0;display:block;padding:0";
  box.style.cssText = "position:absolute;left:0;top:0;width:${W}px;height:${H}px";
  frame.style.transform = "none"; frame.style.borderRadius = "0"; frame.style.boxShadow = "none";
  document.querySelectorAll(".scr").forEach((s) => s.hidden = true);
  const sec = document.querySelector(${JSON.stringify(sel)});
  sec.hidden = false;
  ${extra || ""}
  await new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r)));
  window.__anims = document.getAnimations();
  window.__anims.forEach((a) => a.pause());
  return window.__anims.length;
})()`;

async function shot(file) {
  const r = await send("Page.captureScreenshot", { format: "png", clip: { x: 0, y: 0, width: W, height: H, scale: 1 } });
  writeFileSync(file, Buffer.from(r.data, "base64"));
}

try {
  ws = new WebSocket(await pageSocket());
  await new Promise((r) => ws.addEventListener("open", r, { once: true }));
  ws.addEventListener("message", (ev) => {
    const m = JSON.parse(ev.data);
    if (m.id && pending.has(m.id)) {
      const p = pending.get(m.id); pending.delete(m.id);
      m.error ? p.rej(new Error(m.error.message)) : p.res(m.result);
    } else if (m.method) {
      for (let i = waiters.length - 1; i >= 0; i--) if (waiters[i].method === m.method) { waiters[i].res(m.params); waiters.splice(i, 1); }
    }
  });
  await send("Page.enable");
  await send("Emulation.setDeviceMetricsOverride", { width: W, height: H, deviceScaleFactor: 1, mobile: false });
  const loaded = once("Page.loadEventFired");
  await send("Page.navigate", { url: pathToFileURL(resolve(html)).href });
  await loaded;
  await sleep(500);
  mkdirSync(outDir, { recursive: true });

  if (what === "maze") {
    // The maze alone: no words, stars, flash, scanlines or "next" line.
    await evaluate(SETUP('.scr[data-s="Intro"]', `
      sec.querySelectorAll(".ij-v").forEach((v) => v.hidden = v.dataset.iv !== "lab");
      sec.querySelectorAll(".ij-star,.ij-words,.ij-flash,.ij-crt,.ij-next").forEach((e) => e.remove());`));
    await shot(join(outDir, "maze.png"));
    console.log("wrote", join(outDir, "maze.png"));
  } else {
    const m = /^ready([123])$/.exec(what);
    if (!m) throw new Error("unknown screen: " + what);
    const n = await evaluate(SETUP(`.scr[data-s="GetReady${m[1]}"][data-l="ID"]`));
    const frames = Math.round(FPS * SECONDS);
    console.log(`${what}: ${n} animations, ${frames} frames at ${FPS} fps`);
    for (let i = 0; i < frames; i++) {
      const t = (i * 1000) / FPS;
      await evaluate(`window.__anims.forEach((a) => a.currentTime = ${t}); 0`);
      await shot(join(outDir, `frame_${String(i).padStart(4, "0")}.png`));
    }
    console.log("wrote", frames, "frames to", outDir);
  }
} finally {
  try { ws && ws.close(); } catch { /* closing anyway */ }
  chrome.kill();
  await sleep(200);
  rmSync(profile, { recursive: true, force: true });
}
