// Renderiza cada marcador de um Lottie em PNGs quadro a quadro, com o
// lottie-web (renderizador SVG, que suporta desfoque e sombra) no Chrome
// instalado. Uso: node render.mjs <lottie.json> <pasta de saída> [largura]
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import puppeteer from 'puppeteer-core';

const require = createRequire(import.meta.url);
const [, , input, outDir, widthArg] = process.argv;
if (!input || !outDir) {
    console.error('uso: node render.mjs <lottie.json> <saida> [largura]');
    process.exit(1);
}

const anim = JSON.parse(fs.readFileSync(input, 'utf8'));
const width = Number(widthArg || 256);
const height = Math.round(width * anim.h / anim.w);
const markers = (anim.markers || []).map(m => ({ name: m.cm, from: Math.round(m.tm), to: Math.round(m.tm + m.dr) }));
if (!markers.length)
    markers.push({ name: 'all', from: anim.ip, to: anim.op });

const browser = await puppeteer.launch({
    executablePath: process.env.CHROME || 'C:/Program Files/Google/Chrome/Application/chrome.exe',
    headless: true,
    args: ['--disable-gpu-vsync'],
});
const page = await browser.newPage();
await page.setViewport({ width, height, deviceScaleFactor: 1 });
await page.setContent(`<html><body style="margin:0;background:transparent">
<div id="box" style="width:${width}px;height:${height}px"></div></body></html>`);
await page.addScriptTag({ path: require.resolve('lottie-web/build/player/lottie.min.js') });
await page.evaluate(data => {
    window.player = lottie.loadAnimation({
        container: document.getElementById('box'),
        renderer: 'svg',
        loop: false,
        autoplay: false,
        animationData: data,
        rendererSettings: { preserveAspectRatio: 'xMidYMid meet' },
    });
}, anim);

fs.mkdirSync(outDir, { recursive: true });
fs.writeFileSync(path.join(outDir, 'segments.json'),
                 JSON.stringify({ fps: anim.fr, width, height, segments: markers }, null, 2));

for (const seg of markers) {
    const dir = path.join(outDir, seg.name);
    fs.mkdirSync(dir, { recursive: true });
    for (let f = seg.from; f < seg.to; ++f) {
        await page.evaluate(frame => window.player.goToAndStop(frame, true), f);
        await page.screenshot({
            path: path.join(dir, String(f - seg.from).padStart(4, '0') + '.png'),
            omitBackground: true,
            clip: { x: 0, y: 0, width, height },
        });
    }
    console.log(`${seg.name}: ${seg.to - seg.from} quadros`);
}

await browser.close();
