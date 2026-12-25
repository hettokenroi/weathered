// Ghép src/ thành code.js cho Figma và preview.html để xem nhanh. Chạy: node src/build.mjs
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url)), out = path.dirname(here);
const read = (f) => fs.readFileSync(path.join(here, f), 'utf8');
const design = read('map.js') + read('design.js');
fs.writeFileSync(path.join(out, 'code.js'), design + '\n' + read('figma.js'));

const D = vm.runInNewContext(design + '\n;({TOK,TS,COMP,SCREENS,iconSvg,isWx,place,W,H})');
const WEIGHT = { 'Extra Light': 200, Light: 300, Regular: 400, Medium: 500, 'Semi Bold': 600, Bold: 700 };
const ca = (h, a) => `rgba(${parseInt(h.slice(0, 2), 16)},${parseInt(h.slice(2, 4), 16)},${parseInt(h.slice(4, 6), 16)},${a})`;
const css = (c) => !c ? 'none' : typeof c === 'string' ? ca(D.TOK[c][0], D.TOK[c][1]) : Array.isArray(c) ? ca(c[0], c[1])
  : `linear-gradient(${c.dir === 'h' ? '90deg' : '180deg'},${c.g.map((s) => ca(s[0], s[1]) + ' ' + s[2] * 100 + '%').join(',')})`;
const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;');
const AL = { start: 'flex-start', center: 'center', end: 'flex-end', between: 'space-between' };
const names = new Set(D.SCREENS().map((s) => s.p.name));

function el(n, dir) {
  const p = n.p, s = [];
  s.push(p.abs ? `position:absolute;left:${p.abs[0]}px;top:${p.abs[1]}px` : 'position:relative', 'flex:none');
  if (typeof p.w === 'number') s.push(`width:${p.w}px`);
  if (typeof p.h === 'number') s.push(`height:${p.h}px`);
  if (p.w === 'fill') s.push(dir === 'h' ? 'flex:1 1 0;min-width:0' : 'align-self:stretch');
  if (p.h === 'fill') s.push(dir === 'v' ? 'flex:1 1 0;min-height:0' : 'align-self:stretch');
  if (p.to && !names.has(p.to)) throw new Error('Sai liên kết: ' + p.to);
  if (n.k === 't') {
    const t = D.TS[n.style];
    s.push(`font:${WEIGHT[t[0]]} ${t[1]}px/${t[2]}px Inter`, `letter-spacing:${t[3]}px`, `color:${css(p.color || 'text/primary')}`, `white-space:${p.w ? 'pre-wrap' : 'pre'}`);
    if (p.align) s.push('text-align:' + p.align);
    return `<div data-t style="${s.join(';')}">${esc(n.text)}</div>`;
  }
  if (n.k === 'i') return `<div style="${s.join(';')};width:${n.size}px;height:${n.size}px">${D.iconSvg(n.icon, p.color ? css(p.color) : null, n.size)}</div>`;
  if (n.k === 's') return `<div style="${s.join(';')}">${n.svg}</div>`;
  if (n.k === 'r' || n.k === 'e') {
    s.push('background:' + css(p.fill), `border-radius:${n.k === 'e' ? '50%' : (p.radius || 0) + 'px'}`);
    if (p.blur) s.push(`filter:blur(${p.blur / 2}px)`);
    if (p.stroke) s.push(`box-shadow:0 0 0 ${p.sw}px ${css(p.stroke)}`);
    return `<div style="${s.join(';')}"></div>`;
  }
  if (n.k === 'u') {
    const c = JSON.parse(JSON.stringify(D.COMP[n.comp]));
    const used = new Set();
    (function walk(x) { const v = n.ov[x.p.name]; if (v !== undefined && (x.k === 't' || x.k === 'i') && !used.has(x.p.name)) { used.add(x.p.name); if (x.k === 't') x.text = v; else x.icon = v; } (x.c || []).forEach(walk); })(c);
    if (n.ov.$fill) { c.p.fill = n.ov.$fill; used.add('$fill'); }
    if (n.ov.$hide) { c.c = c.c.filter((x) => x.p.name !== n.ov.$hide); used.add('$hide'); }
    if (used.size !== Object.keys(n.ov).length) throw new Error('Thiếu phần tử trong ' + n.comp);
    Object.assign(c.p, n.p);
    return el(c, dir);
  }
  s.push('box-sizing:border-box');
  if (p.fill) s.push('background:' + css(p.fill));
  if (p.radius) s.push(`border-radius:${p.radius}px`);
  if (p.clip) s.push('overflow:hidden');
  if (p.bgBlur) s.push(`backdrop-filter:blur(${p.bgBlur / 2}px)`);
  if (p.dir !== 'free') {
    const q = typeof p.pad === 'number' ? [p.pad, p.pad, p.pad, p.pad] : p.pad || [0, 0, 0, 0];
    s.push('display:flex', `flex-direction:${p.dir === 'h' ? 'row' : 'column'}`, `gap:${p.gap || 0}px`, `padding:${q.map((v) => v + 'px').join(' ')}`, `align-items:${AL[p.align || 'start']}`, `justify-content:${AL[p.just || 'start']}`);
  }
  return `<div data-n="${esc(p.name || '')}" style="${s.join(';')}">${n.c.map((c) => el(c, p.dir)).join('')}</div>`;
}
const html = D.SCREENS().map((s, i) => { const [x, y] = D.place(i); return `<div class="s" id="s${i}" style="position:absolute;left:${x + 40}px;top:${y + 90}px"><b>${esc(s.p.name)}</b>${el(s, 'v')}</div>`; }).join('\n');
fs.writeFileSync(path.join(out, 'preview.html'), `<!doctype html><html lang="vi"><meta charset="utf-8"><title>Weather App, bản xem trước</title><link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Inter:wght@200;300;400;500;600;700&display=block"><style>body{margin:0;background:#E9ECF2;width:3900px;height:2200px;position:relative}.s>b{position:absolute;top:-44px;left:4px;font:600 20px/27px Inter;color:#1B2130;white-space:nowrap}svg{display:block}</style>${html}</html>`);
console.log('code.js', fs.statSync(path.join(out, 'code.js')).size, 'bytes;', names.size, 'screens');
