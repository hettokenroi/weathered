const W = 393, H = 852;

const FILL = ['FRAME_FILL', 'SHAPE_FILL'];
const INK = ['TEXT_FILL', 'SHAPE_FILL', 'STROKE_COLOR'];
const TOK = {
  'text/primary': ['FFFFFF', 1, INK],
  'text/secondary': ['FFFFFF', 0.8, INK],
  'text/tertiary': ['FFFFFF', 0.64, INK],
  'card/fill': ['0A1524', 0.3, FILL],
  'card/divider': ['FFFFFF', 0.16, FILL],
  'card/track': ['0A1524', 0.42, FILL],
  'surface/app': ['0D111A', 1, FILL],
  'surface/group': ['1B2130', 1, FILL],
  'surface/raised': ['2B3246', 1, FILL],
  'accent/action': ['2F6BDE', 1, ['FRAME_FILL', 'SHAPE_FILL', 'TEXT_FILL', 'STROKE_COLOR']],
  'accent/link': ['8AB6FF', 1, INK],
  'accent/sun': ['FFC83D', 1, INK],
  'accent/rain': ['8AD4FF', 1, INK],
  'accent/moon': ['D5DAF3', 1, INK],
  'map/sea': ['12283B', 1, FILL],
};

const TS = {
  'Large temperature': ['Extra Light', 98, 104, -4],
  'Card temperature': ['Light', 48, 54, -2],
  'City name': ['Regular', 34, 42, -0.6],
  'Title': ['Bold', 30, 38, -0.6],
  'Figure': ['Regular', 32, 40, -0.6],
  'Subtitle': ['Semi Bold', 20, 27, -0.3],
  'Row': ['Medium', 18, 25, -0.2],
  'Body': ['Regular', 16, 24, 0],
  'Button': ['Semi Bold', 16, 24, 0],
  'Secondary': ['Regular', 14, 20, 0],
  'Secondary bold': ['Semi Bold', 14, 20, 0],
  'Caption': ['Medium', 12, 16, 0],
};

const F = (p, ...c) => ({ k: 'f', p: p, c: c.reduce((a, x) => a.concat(x), []).filter(Boolean) });
const T = (style, text, p) => ({ k: 't', style: style, text: String(text), p: p || {} });
const I = (name, size, p) => ({ k: 'i', icon: name, size: size, p: p || {} });
const R = (p) => ({ k: 'r', p: p });
const E = (p) => ({ k: 'e', p: p });
const S = (svg, p) => ({ k: 's', svg: svg, p: p || {} });
const U = (comp, ov, p) => ({ k: 'u', comp: comp, ov: ov || {}, p: p || {} });

const CLOUD = 'M17.5 19H9a7 7 0 1 1 6.71-9h1.79a4.5 4.5 0 1 1 0 9';
const MOON = 'M20.985 12.486a9 9 0 1 1-9.473-9.472c.405-.022.617.46.402.803a6 6 0 0 0 8.268 8.268c.344-.215.825-.004.803.401';
const front = '<path transform="translate(0 4) scale(.88)" d="' + CLOUD + '" fill="#FFFFFF"/>';
const high = '<path transform="translate(1.2 -3) scale(.9)" d="' + CLOUD + '" fill="#FFFFFF"/>';
const WX = {
  'Sun': '<circle cx="12" cy="12" r="5" fill="#FFC83D"/><path d="M12 2v1.6M12 20.4V22M4.93 4.93l1.1 1.1M17.97 17.97l1.1 1.1M2 12h1.6M20.4 12H22M6.03 17.97l-1.1 1.1M19.07 4.93l-1.1 1.1" stroke="#FFC83D" stroke-width="2" stroke-linecap="round"/>',
  'Moon': '<path d="' + MOON + '" fill="#D5DAF3"/>',
  'Clouds': '<path transform="translate(7.4 .8) scale(.68)" d="' + CLOUD + '" fill="#A9B7C9"/>' + front,
  'Clouds and sun': '<circle cx="16" cy="8.5" r="4.6" fill="#FFC83D"/><path d="M16 .9v1.2M8.9 3.2l.9.9M22 8.5h1.3M21 3.2l-.9.9" stroke="#FFC83D" stroke-width="1.7" stroke-linecap="round"/>' + front,
  'Clouds and moon': '<path transform="translate(9 0) scale(.62)" d="' + MOON + '" fill="#D5DAF3"/>' + front,
  'Rain': high + '<path d="M7.6 17.4 6.4 21M12.6 17.4 11.4 21M17.6 17.4 16.4 21" stroke="#8AD4FF" stroke-width="1.9" stroke-linecap="round"/>',
  'Thunderstorm': high + '<path d="M13 15.5 9.8 20h2.6l-1 3.4 3.8-4.8h-2.7l1.1-3.1z" fill="#FFC83D"/>',
};
const UI = {
  search: 'm21 21-4.34-4.34|M19 11a8 8 0 1 1-16 0 8 8 0 0 1 16 0z',
  sunrise: 'M12 3v6|M16 17a4 4 0 0 0-8 0|m19.07 9.93-1.41 1.41|M2 17h2|M20 17h2|M22 21H2|m4.93 9.93 1.41 1.41|m9 6 3-3 3 3',
  list: 'M3 5h.01|M3 12h.01|M3 19h.01|M8 5h13|M8 12h13|M8 19h13',
  map: 'M14.106 5.553a2 2 0 0 0 1.788 0l3.659-1.83A1 1 0 0 1 21 4.619v12.764a1 1 0 0 1-.553.894l-4.553 2.277a2 2 0 0 1-1.788 0l-4.212-2.106a2 2 0 0 0-1.788 0l-3.659 1.83A1 1 0 0 1 3 19.381V6.618a1 1 0 0 1 .553-.894l4.553-2.277a2 2 0 0 1 1.788 0z|M15 5.764v15|M9 3.236v15',
  thermometer: 'M14 4v10.54a4 4 0 1 1-4 0V4a2 2 0 0 1 4 0',
  eye: 'M2.062 12.348a1 1 0 0 1 0-.696 10.75 10.75 0 0 1 19.876 0 1 1 0 0 1 0 .696 10.75 10.75 0 0 1-19.876 0|M15 12a3 3 0 1 1-6 0 3 3 0 0 1 6 0z',
  calendar: 'M8 2v3|M16 2v3|M5 3h14a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2z|M3 9h18|M8 13h.01|M12 13h.01|M16 13h.01|M8 17h.01|M12 17h.01|M16 17h.01',
  droplets: 'M7 16.3c2.2 0 4-1.83 4-4.05 0-1.16-.57-2.26-1.71-3.19S7.29 6.75 7 5.3c-.29 1.45-1.14 2.84-2.29 3.76S3 11.1 3 12.25c0 2.22 1.8 4.05 4 4.05|M12.56 6.6A11 11 0 0 0 14 3.02c.5 2.5 2 4.9 4 6.5s3 3.5 3 5.5a6.98 6.98 0 0 1-11.91 4.97',
  wind: 'M12.8 19.6A2 2 0 1 0 14 16H2|M17.5 8a2.5 2.5 0 1 1 2 4H2|M9.8 4.4A2 2 0 1 1 11 8H2',
  more: 'M12 12h.01|M19 12h.01|M5 12h.01',
  gauge: 'm12 14 4-4|M3.34 19a10 10 0 1 1 17.32 0',
  close: 'M18 6 6 18|m6 6 12 12',
  plus: 'M5 12h14|M12 5v14',
  navigation: 'M10.03 15.76a3 3 0 0 0-1.8-1.8l-5.71-2.08a1 1 0 0 1 .1-1.8l17-7a1 1 0 0 1 1.3 1.3l-7 17a1 1 0 0 1-1.86-.04z',
  clock: 'M22 12a10 10 0 1 1-20 0 10 10 0 0 1 20 0z|M12 6v6l4 2',
  check: 'M20 6 9 17l-5-5',
  leaf: 'M11 20a10 10 0 0 0 10-10 25.9 25.9 0 0 0-1.04-7.281 1 1 0 0 0-1.755-.325C15.833 5.5 13 5.5 9.8 6.1A7 7 0 0 0 11 20|M2 21a5 5 0 0 1 2.911-4.544C7.613 15.212 8.351 15.24 11 13',
  locate: 'M2 12h3|M19 12h3|M12 2v3|M12 19v3|M19 12a7 7 0 1 1-14 0 7 7 0 0 1 14 0z|M15 12a3 3 0 1 1-6 0 3 3 0 0 1 6 0z',
  umbrella: 'M12 13v7a2 2 0 0 0 4 0|M12 2v2|M20.992 13a1 1 0 0 0 .97-1.274 10.284 10.284 0 0 0-19.923 0A1 1 0 0 0 3 13z',
  chevron: 'm9 18 6-6-6-6',
  user: 'M19 21v-2a4 4 0 0 0-4-4H9a4 4 0 0 0-4 4v2|M16 7a4 4 0 1 1-8 0 4 4 0 0 1 8 0z',
  moon: MOON,
  mail: 'm22 7-8.991 5.727a2 2 0 0 1-2.009 0L2 7|M4 4h16a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2z',
  sun: 'M16 12a4 4 0 1 1-8 0 4 4 0 0 1 8 0z|M12 2v2|M12 20v2|m4.93 4.93 1.41 1.41|m17.66 17.66 1.41 1.41|M2 12h2|M20 12h2|m6.34 17.66-1.41 1.41|m19.07 4.93-1.41 1.41',
  cloudoff: 'm2 2 20 20|M5.782 5.782A7 7 0 0 0 9 19h8.5a4.5 4.5 0 0 0 1.307-.193|M21.532 16.5A4.5 4.5 0 0 0 17.5 10h-1.79A7.008 7.008 0 0 0 10 5.07',
};
const WX_SIZE = 28, UI_SIZE = 24;
const isWx = (n) => Object.prototype.hasOwnProperty.call(WX, n);
const iconSvg = (n, color, size) => isWx(n)
  ? '<svg width="' + (size || WX_SIZE) + '" height="' + (size || WX_SIZE) + '" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">' + WX[n] + '</svg>'
  : '<svg width="' + (size || UI_SIZE) + '" height="' + (size || UI_SIZE) + '" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg"><g stroke="' + (color || '#FFFFFF') + '" stroke-width="' + (n === 'more' || n === 'list' ? 2.4 : 2) + '" stroke-linecap="round" stroke-linejoin="round">' +
    UI[n].split('|').map((d) => '<path d="' + d + '"/>').join('') + '</g></svg>';

const SKY = {
  rain: { g: [['26344D', 1, 0], ['3C4D6C', 1, 0.5], ['56678A', 1, 1]] },
  sun: { g: [['1B5DAE', 1, 0], ['3581CE', 1, 0.55], ['5B9FDD', 1, 1]] },
  night: { g: [['0B1230', 1, 0], ['1B2450', 1, 0.55], ['3A406F', 1, 1]] },
  cloudNight: { g: [['1A2338', 1, 0], ['2E3B57', 1, 1]] },
  dawn: { g: [['24407A', 1, 0], ['4E629B', 1, 0.6], ['94707F', 1, 1]] },
  sheet: { g: [['1B2130', 1, 0], ['1B2130', 1, 1]] },
};
let seed = 7;
const rnd = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647; };
const rainFx = (h, n) => {
  let d = '';
  for (let i = 0; i < n; i++) { const x = Math.round(rnd() * (W + 40)), y = Math.round(rnd() * (h - 24)), l = 10 + Math.round(rnd() * 10); d += 'M' + x + ' ' + y + 'l' + -Math.round(l * 0.25) + ' ' + l; }
  return S('<svg width="' + W + '" height="' + h + '" viewBox="0 0 ' + W + ' ' + h + '" fill="none" xmlns="http://www.w3.org/2000/svg"><path d="' + d + '" stroke="#DCEBFF" stroke-opacity=".26" stroke-width="1.2" stroke-linecap="round"/></svg>', { abs: [0, 0], w: W, h: h, name: 'Rainfall' });
};
const starFx = (h, n) => {
  let c = '';
  for (let i = 0; i < n; i++) c += '<circle cx="' + Math.round(rnd() * W) + '" cy="' + Math.round(rnd() * h) + '" r="' + (0.6 + rnd() * 0.9).toFixed(1) + '" fill="#FFFFFF" fill-opacity="' + (0.35 + rnd() * 0.5).toFixed(2) + '"/>';
  return S('<svg width="' + W + '" height="' + h + '" viewBox="0 0 ' + W + ' ' + h + '" fill="none" xmlns="http://www.w3.org/2000/svg">' + c + '</svg>', { abs: [0, 0], w: W, h: h, name: 'Stars' });
};
const cloudFx = (hex, a) => [
  E({ name: 'Background cloud', abs: [-120, 40], w: 330, h: 130, fill: [hex, a], blur: 50 }),
  E({ name: 'Background cloud', abs: [170, 120], w: 340, h: 150, fill: [hex, a * 0.8], blur: 60 }),
];
const fx = {
  rain: () => cloudFx('9DB0CF', 0.28).concat(rainFx(560, 70)),
  sun: () => [E({ name: 'Sun glow', abs: [262, 40], w: 220, h: 220, fill: ['FFE9A8', 0.5], blur: 70 }), E({ name: 'Sun disc', abs: [330, 96], w: 104, h: 104, fill: ['FFF3CC', 0.95], blur: 16 })],
  night: () => [starFx(420, 60)].concat(cloudFx('7C89C4', 0.16)),
  cloudNight: () => cloudFx('8B9BBD', 0.24),
  dawn: () => [E({ name: 'Sunrise glow', abs: [30, 620], w: 340, h: 240, fill: ['FFC98A', 0.34], blur: 80 })],
  sheet: () => [],
};

const RAMP = [[8, [88, 180, 240]], [20, [134, 217, 140]], [28, [255, 200, 61]], [36, [255, 122, 58]]];
const tempHex = (t) => {
  let i = 0; while (i < RAMP.length - 2 && t > RAMP[i + 1][0]) i++;
  const a = RAMP[i], b = RAMP[i + 1], q = Math.max(0, Math.min(1, (t - a[0]) / (b[0] - a[0])));
  return a[1].map((v, j) => Math.round(v + (b[1][j] - v) * q).toString(16).padStart(2, '0')).join('').toUpperCase();
};

const NB = '\u00A0';
const COMP = {};
COMP['Status bar'] = F({ dir: 'h', w: W, h: 50, pad: [14, 24, 0, 28], just: 'between', align: 'center' },
  T('Secondary bold', '17:45', { name: 'Hour' }),
  S('<svg width="66" height="14" viewBox="0 0 66 14" fill="none" xmlns="http://www.w3.org/2000/svg"><path d="M1 10h2v3H1zM5 7h2v6H5zM9 4h2v9H9zM13 1h2v12h-2z" fill="#fff"/><path d="M22 5.5a9 9 0 0 1 12 0M24.6 8.6a5 5 0 0 1 6.8 0" stroke="#fff" stroke-width="1.8" stroke-linecap="round"/><circle cx="28" cy="11.6" r="1.4" fill="#fff"/><rect x="41.6" y="1.6" width="20" height="10.8" rx="3" stroke="#fff" stroke-opacity=".6" stroke-width="1.2"/><rect x="43.6" y="3.6" width="13" height="6.8" rx="1.4" fill="#fff"/><path d="M63.4 5v4" stroke="#fff" stroke-opacity=".6" stroke-width="1.6" stroke-linecap="round"/></svg>', { w: 66, h: 14, name: 'Signal, wifi, battery' }));

COMP['Bottom bar'] = F({ dir: 'h', w: W, h: 80, pad: [0, 12, 20, 12], just: 'between', align: 'center', fill: ['1A2337', 0.55], bgBlur: 24 },
  R({ name: 'Border', abs: [0, 0], w: W, h: 1, fill: 'card/divider' }),
  F({ name: 'Map button', dir: 'h', w: 48, h: 48, align: 'center', just: 'center', to: 'Map' }, I('map', 24)),
  F({ name: 'Page', dir: 'h', gap: 8, align: 'center' }, I('navigation', 12), E({ w: 7, h: 7, fill: 'text/tertiary' }), E({ w: 7, h: 7, fill: 'text/tertiary' }), E({ w: 7, h: 7, fill: 'text/tertiary' })),
  F({ name: 'List button', dir: 'h', w: 48, h: 48, align: 'center', just: 'center', to: 'City list' }, I('list', 24)));

COMP['Hour'] = F({ dir: 'v', w: 58, gap: 4, align: 'center' },
  T('Secondary bold', '18:00', { name: 'Hour' }),
  F({ name: 'Symbol', dir: 'v', align: 'center', h: 46 }, I('Rain', 28, { name: 'Icon' }), T('Caption', '20%', { name: 'Chance of rain', color: 'accent/rain' })),
  T('Row', '30°', { name: 'Temperature' }));

COMP['City card'] = F({ dir: 'h', w: 361, h: 116, pad: [14, 18, 14, 18], just: 'between', radius: 22, fill: SKY.rain, clip: true },
  F({ name: 'Left', dir: 'v', h: 'fill', just: 'between' },
    F({ name: 'Name', dir: 'v' }, T('Subtitle', 'Hanoi', { name: 'City' }), T('Caption', '17:45', { name: 'Local time', color: 'text/secondary' })),
    T('Secondary', 'Cloudy', { name: 'Condition', color: 'text/primary' })),
  F({ name: 'Right', dir: 'v', h: 'fill', just: 'between', align: 'end' },
    T('Card temperature', '18°', { name: 'Temperature' }),
    T('Secondary', 'H:19°  L:15°', { name: 'High and low', color: 'text/primary' })));

COMP['Settings row'] = F({ dir: 'h', w: 361, h: 54, pad: [0, 12, 0, 16], gap: 10, align: 'center' },
  T('Body', 'Temperature', { name: 'Label', w: 'fill' }),
  T('Body', '°C', { name: 'Value', color: 'text/tertiary' }),
  I('chevron', 18, { name: 'Arrow', color: 'text/tertiary' }));
const toggle = (on) => F({ dir: 'free', w: 50, h: 30, radius: 15, fill: on ? 'accent/action' : 'surface/raised' }, E({ name: 'Knob', abs: [on ? 22 : 2, 2], w: 26, h: 26, fill: 'text/primary' }));
COMP['Switch on'] = toggle(true);
COMP['Switch off'] = toggle(false);
COMP['Primary button'] = F({ dir: 'h', w: 329, h: 52, radius: 16, align: 'center', just: 'center', gap: 10, fill: 'text/primary' }, T('Button', 'Continue', { name: 'Text', color: ['14213D', 1] }));
COMP['Secondary button'] = F({ dir: 'h', w: 329, h: 52, radius: 16, align: 'center', just: 'center', gap: 10, fill: ['0A1524', 0.42] }, T('Button', 'Later', { name: 'Text' }));

const status = (time) => U('Status bar', time ? { 'Hour': time } : {});
const toolbar = (p) => U('Bottom bar', {}, p || { abs: [0, H - 80] });
const label = (icon, text) => F({ name: 'Card label', dir: 'h', gap: 6, align: 'center' }, I(icon, 15, { color: 'text/secondary' }), T('Caption', text, { color: 'text/secondary' }));
const line = () => R({ name: 'Divider', w: 'fill', h: 1, fill: 'card/divider' });
const card = (name, p, ...c) => F(Object.assign({ name: name, dir: 'v', w: 'fill', pad: 16, gap: 12, radius: 20, fill: 'card/fill', bgBlur: 24 }, p), ...c);
const tile = (name, icon, title, value, mid, note, p) => card(name, Object.assign({ h: 172, just: 'between', gap: 0, pad: [14, 14, 14, 16] }, p),
  F({ name: 'Top', dir: 'v', w: 'fill', gap: 6 }, label(icon, title), value && T('Figure', value), mid),
  note && T('Secondary', note, { w: 'fill' }));
const pair = (a, b) => F({ name: 'Tile pair', dir: 'h', w: 'fill', gap: 10 }, a, b);
const screen = (name, sky, p, ...c) => {
  const o = Object.assign({ name: name, dir: 'v', w: W, h: H, fill: SKY[sky] || sky, clip: true, radius: 36 }, p);
  return F(o, ...(fx[sky] ? fx[sky]() : []).concat(...c));
};
const body = (p, ...c) => F(Object.assign({ name: 'Body', dir: 'v', w: 'fill', gap: 10, pad: [0, 16, 0, 16] }, p), ...c);
const header = (o) => F({ name: 'Header', dir: 'v', w: 'fill', align: 'center', pad: [22, 0, 30, 0] },
  o.loc && F({ name: 'Location', dir: 'h', gap: 5, align: 'center' }, I('navigation', 11), T('Caption', 'My Location')),
  T('City name', o.place),
  T('Large temperature', ' ' + o.temp + '°'),
  T('Subtitle', o.cond),
  T('Subtitle', 'H:' + o.hi + '°  L:' + o.lo + '°'));
const hourly = (text, rows) => card('Hourly', { pad: [14, 0, 14, 16], to: 'Temperature details' },
  F({ name: 'Summary', dir: 'v', w: 'fill', gap: 12, pad: [0, 16, 0, 0] }, T('Secondary', text, { w: 'fill' }), line()),
  F({ name: 'Hours', dir: 'h', w: 'fill', gap: 0, clip: true }, rows.map((r) => U('Hour', { 'Hour': r[0], 'Icon': r[1], 'Chance of rain': r[2] ? r[2] + '%' : NB, 'Temperature': r[3] }))));

const DAYS = [['Today', 'Rain', 82, 27, 33], ['Sat', 'Rain', 55, 26, 34], ['Sun', 'Clouds and sun', 0, 24, 34], ['Mon', 'Clouds', 0, 22, 33], ['Tue', 'Clouds', 0, 25, 34], ['Wed', 'Clouds and sun', 0, 26, 34], ['Thu', 'Clouds', 0, 25, 33], ['Fri', 'Rain', 60, 26, 35]];
const SUNNY = [['Today', 'Sun', 0, 24, 32], ['Sat', 'Sun', 0, 24, 32], ['Sun', 'Clouds and sun', 0, 23, 31], ['Mon', 'Clouds and sun', 0, 22, 31]];
const TRACK = 98;
const dayRow = (d, now, lo, hi) => {
  const x = (t) => Math.round((t - lo) / (hi - lo) * TRACK);
  return F({ name: d[0], dir: 'h', w: 'fill', h: 50, gap: 9, align: 'center' },
    T('Row', d[0], { w: 82 }),
    F({ name: 'Symbol', dir: 'v', w: 36, align: 'center' }, I(d[1], 26), d[2] ? T('Caption', d[2] + '%', { color: 'accent/rain' }) : null),
    T('Row', d[3] + '°', { w: 36, align: 'right', color: 'text/secondary' }),
    F({ name: 'Temperature bar', dir: 'free', w: TRACK, h: 5, radius: 3, fill: 'card/track' },
      R({ name: 'Range', abs: [x(d[3]), 0], w: Math.max(6, x(d[4]) - x(d[3])), h: 5, radius: 3, fill: { g: [[tempHex(d[3]), 1, 0], [tempHex(d[4]), 1, 1]], dir: 'h' } }),
      now != null && E({ name: 'Now', abs: [x(now) - 4, -1.5], w: 8, h: 8, fill: 'text/primary', stroke: ['2A3853', 1], sw: 1.5 })),
    T('Row', d[4] + '°', { w: 36, align: 'right' }));
};
const daily = (n, days, now) => {
  const rows = [], all = days || DAYS, lo = Math.min.apply(null, all.map((d) => d[3])), hi = Math.max.apply(null, all.map((d) => d[4]));
  all.slice(0, n || 8).forEach((d, i) => { rows.push(line()); rows.push(dayRow(d, i === 0 ? now || 30 : null, lo, hi)); });
  return card('8-day forecast', { gap: 0, pad: [14, 16, 4, 16], to: 'Temperature details' }, F({ name: 'Card header', dir: 'h', pad: [0, 0, 12, 0] }, label('calendar', '8-day forecast')), rows);
};
const scaleBar = (w, stops, at) => F({ name: 'Scale', dir: 'free', w: w, h: 6, radius: 3, fill: { g: stops, dir: 'h' } },
  E({ name: 'Current level', abs: [Math.round(Math.max(0, Math.min(1, at)) * (w - 10)), -2], w: 10, h: 10, fill: 'text/primary', stroke: ['2A3853', 1], sw: 2 }));
const AQI = [['5BD27B', 1, 0], ['F4D74A', 1, 0.3], ['FF9A3D', 1, 0.55], ['EF4E5B', 1, 0.8], ['9C4BD1', 1, 1]];
const air = () => card('Air quality', { gap: 8 }, label('leaf', 'Air quality'), T('Subtitle', 'Moderate'),
  T('Secondary', 'PM2.5 is 9.4 µg/m³. Outdoor activities are fine.', { w: 'fill' }), F({ name: 'Spacer', dir: 'v', h: 4, w: 10 }), scaleBar(329, AQI, 0.3));

const land = (vb, w, h) => S('<svg width="' + w + '" height="' + h + '" viewBox="' + vb + '" fill="none" xmlns="http://www.w3.org/2000/svg"><path d="' + MAP.KHM + MAP.LAO + '" fill="#263D49"/><path d="' + MAP.VNM + '" fill="#35545F" stroke="#7E9AA3" stroke-opacity=".6" stroke-width="1"/></svg>', { abs: [0, 0], w: w, h: h, name: 'Land' });
const blob = (x, y, w, h, hex, a, b) => E({ name: 'Rain area', abs: [x, y], w: w, h: h, fill: [hex, a], blur: b });
const rainArea = (dx, dy) => [blob(110 + dx, 350 + dy, 170, 120, '49B6E8', 0.55, 24), blob(150 + dx, 378 + dy, 90, 68, '3F7BFF', 0.7, 16), blob(178 + dx, 396 + dy, 34, 28, 'F2C94C', 0.8, 9)];
const mapCard = () => card('Precipitation map', { to: 'Map' }, label('umbrella', 'Precipitation'),
  F({ name: 'Small map', dir: 'free', w: 329, h: 190, radius: 12, clip: true, fill: 'map/sea' }, land('26 328 329 190', 329, 190), rainArea(-26, -328),
    F({ name: 'Ho Chi Minh City', dir: 'h', abs: [108, 80], pad: [5, 10, 5, 10], gap: 6, align: 'center', radius: 14, fill: 'text/primary' }, T('Secondary bold', '30°', { color: ['14213D', 1] }), T('Caption', 'Ho Chi Minh City', { color: ['14213D', 1] }))));

const svg = (w, h, inner) => '<svg width="' + w + '" height="' + h + '" viewBox="0 0 ' + w + ' ' + h + '" fill="none" xmlns="http://www.w3.org/2000/svg">' + inner + '</svg>';
const sunArc = () => {
  const w = 142, h = 52, noon = 11.87, now = 17.75, y = (t) => 27 - 22 * Math.cos((t - noon) / 12 * Math.PI), x = (t) => t / 24 * w;
  let d = ''; for (let t = 0; t <= 24; t += 1) d += (t ? 'L' : 'M') + x(t).toFixed(1) + ' ' + y(t).toFixed(1);
  return S(svg(w, h, '<path d="' + d + '" stroke="#fff" stroke-opacity=".45" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/><path d="M0 25.5h' + w + '" stroke="#fff" stroke-opacity=".6"/><circle cx="' + x(now).toFixed(1) + '" cy="' + y(now).toFixed(1) + '" r="5" fill="#FFC83D" stroke="#2A3853" stroke-width="1.5"/>'), { w: w, h: h, name: 'Sun path' });
};
const pressure = () => {
  let t = '';
  for (let i = 0; i <= 30; i++) { const a = (-225 + i * 9) * Math.PI / 180, on = Math.abs(i - 15) < 1; t += '<path d="M' + (59 + 43 * Math.cos(a)).toFixed(1) + ' ' + (52 + 43 * Math.sin(a)).toFixed(1) + 'L' + (59 + (on ? 34 : 50) * Math.cos(a)).toFixed(1) + ' ' + (52 + (on ? 34 : 50) * Math.sin(a)).toFixed(1) + '" stroke="#fff" stroke-opacity="' + (on ? 1 : 0.42) + '" stroke-width="' + (on ? 3.4 : 1.8) + '" stroke-linecap="round"/>'; }
  return F({ name: 'Pressure dial', dir: 'free', w: 142, h: 108 }, S(svg(118, 104, t), { abs: [12, 6], w: 118, h: 104, name: 'Ticks' }),
    F({ name: 'Number', dir: 'v', abs: [21, 38], w: 100, align: 'center' }, T('Subtitle', '1,010'), T('Caption', 'hPa', { color: 'text/secondary' })));
};
const compass = () => {
  let t = '';
  for (let i = 0; i < 48; i++) { if (i % 12 === 0) continue; const a = i * 7.5 * Math.PI / 180; t += '<path d="M' + (60 + 52 * Math.cos(a)).toFixed(1) + ' ' + (60 + 52 * Math.sin(a)).toFixed(1) + 'L' + (60 + 58 * Math.cos(a)).toFixed(1) + ' ' + (60 + 58 * Math.sin(a)).toFixed(1) + '" stroke="#fff" stroke-opacity=".42" stroke-width="1.4" stroke-linecap="round"/>'; }
  const a = (230 - 90) * Math.PI / 180, c = Math.cos(a), s = Math.sin(a), P = (r, o) => (60 + r * c - o * s).toFixed(1) + ' ' + (60 + r * s + o * c).toFixed(1);
  t += '<path d="M' + P(-46, 0) + 'L' + P(-25, 0) + 'M' + P(25, 0) + 'L' + P(40, 0) + '" stroke="#fff" stroke-width="3" stroke-linecap="round"/><path d="M' + P(50, 0) + 'L' + P(36, 6.5) + 'L' + P(36, -6.5) + 'Z" fill="#fff"/><circle cx="' + P(-46, 0).split(' ')[0] + '" cy="' + P(-46, 0).split(' ')[1] + '" r="4" fill="#fff"/>';
  const L = (x, y, s2) => F({ name: s2, dir: 'h', abs: [x, y], w: 16, h: 16, align: 'center', just: 'center' }, T('Caption', s2, { color: 'text/secondary' }));
  return F({ name: 'Compass', dir: 'free', w: 120, h: 120 }, S(svg(120, 120, t), { abs: [0, 0], w: 120, h: 120, name: 'Ticks' }), L(52, -1, 'N'), L(105, 52, 'E'), L(52, 105, 'S'), L(-1, 52, 'W'),
    F({ name: 'Speed', dir: 'v', abs: [35, 40], w: 50, align: 'center' }, T('Subtitle', '11'), T('Caption', 'km/h')));
};
const infoRow = (a, b) => F({ name: a, dir: 'h', w: 'fill', just: 'between', align: 'center', pad: [9, 0, 9, 0] }, T('Secondary', a), T('Secondary', b, { color: 'text/secondary' }));
const windCard = () => card('Wind', { pad: [14, 18, 16, 16] }, label('wind', 'Wind'), F({ name: 'Content row', dir: 'h', w: 'fill', gap: 20, align: 'center' },
  F({ name: 'Figure', dir: 'v', w: 'fill' }, infoRow('Speed', '11 km/h'), line(), infoRow('Direction', 'Northeast'), line(), infoRow('Force', 'Force 2')), compass()));
const moonTile = () => tile('Moon', 'moon', 'Moon', null, F({ name: 'Moon', dir: 'v', w: 'fill', align: 'center', pad: [4, 0, 0, 0] },
  S(svg(72, 72, '<circle cx="36" cy="36" r="34" fill="#E4E7F4"/><circle cx="26" cy="27" r="7" fill="#C5CBE0"/><circle cx="42" cy="45" r="9" fill="#CBD1E5"/><circle cx="45" cy="22" r="4" fill="#CBD1E5"/><circle cx="24" cy="49" r="4.5" fill="#C5CBE0"/><path d="M36 2a34 34 0 0 1 0 68 30 34 0 0 0 0-68z" fill="#1A2236" fill-opacity=".8"/>'), { w: 72, h: 72, name: 'Moon phase' })), 'Waning gibbous');

const tiles = () => [
  pair(tile('Feels like', 'thermometer', 'Feels like', '35°', null, 'Humidity makes it feel warmer than it is.'),
    tile('UV index', 'sun', 'UV index', '0', F({ name: 'Level', dir: 'v', gap: 10 }, T('Secondary bold', 'Low'), scaleBar(142, AQI, 0)), 'Peaks at 9 today', { to: 'UV details' })),
  windCard(),
  pair(tile('Sun disc', 'sunrise', 'Sunrise', '06:08', sunArc(), 'Sunset at 17:37'),
    tile('Precipitation', 'droplets', 'Precipitation', '1.1 mm', T('Secondary bold', 'today'), 'Tomorrow: 0.2 mm')),
  pair(tile('Visibility', 'eye', 'Visibility', '10 km', null, 'Perfectly clear view.'),
    tile('Humidity', 'droplets', 'Humidity', '71%', null, 'Dew point: 24°')),
  pair(moonTile(), tile('Pressure', 'gauge', 'Pressure', null, pressure(), null)),
];
const HOURS = [['Now', 'Rain', 0, '30°'], ['18:00', 'Rain', 21, '30°'], ['19:00', 'Rain', 48, '30°'], ['20:00', 'Rain', 82, '30°'], ['21:00', 'Clouds', 62, '29°'], ['22:00', 'Clouds', 45, '29°'], ['23:00', 'Clouds', 47, '28°']];
const HCM = { loc: true, place: 'Ho Chi Minh City', temp: 30, cond: 'Light rain', hi: 33, lo: 27 };
const RAINTEXT = 'Light rain until 20:00, then cloudy.';

const STRIP = [['Fri', 25], ['Sat', 26], ['Sun', 27], ['Mon', 28], ['Tue', 29], ['Wed', 30], ['Thu', 31], ['Fri', 1]];
const strip = () => F({ name: 'Day picker', dir: 'h', w: 'fill', just: 'between' }, STRIP.map((d, i) => F({ name: d[0] + ' ' + d[1], dir: 'v', align: 'center', gap: 6 }, T('Caption', d[0], { color: 'text/secondary' }),
  F({ name: 'Day', dir: 'h', w: 38, h: 38, radius: 19, align: 'center', just: 'center', fill: i === 1 ? 'text/primary' : 'surface/raised' }, T('Button', d[1], { color: i === 1 ? ['14213D', 1] : 'text/primary' })))));
const chart = (vals, min, max, ticks, stops, id, icons) => {
  const w = 318, h = 190, X = (i) => i / 23 * w, Y = (v) => 8 + (max - v) / (max - min) * (h - 16);
  const at = (a, i) => a[Math.max(0, Math.min(a.length - 1, i))];
  const v = vals.map((q, i) => (at(vals, i - 1) + 2 * q + at(vals, i + 1)) / 4);
  let d = 'M0 ' + Y(v[0]).toFixed(1);
  for (let i = 1; i < v.length; i++) {
    const c1 = v[i - 1] + (v[i] - at(v, i - 2)) / 6, c2 = v[i] - (at(v, i + 1) - v[i - 1]) / 6, s3 = w / 23 / 3;
    d += 'C' + (X(i - 1) + s3).toFixed(1) + ' ' + Y(c1).toFixed(1) + ' ' + (X(i) - s3).toFixed(1) + ' ' + Y(c2).toFixed(1) + ' ' + X(i).toFixed(1) + ' ' + Y(v[i]).toFixed(1);
  }
  const st = (o) => stops.map((s) => '<stop offset="' + s[1] + '" stop-color="#' + s[0] + '" stop-opacity="' + o + '"/>').join('');
  let g = ''; ticks.forEach((t) => { g += '<path d="M0 ' + Y(t[0]).toFixed(1) + 'H' + w + '" stroke="#fff" stroke-opacity=".14"/>'; });
  for (let q = 0; q <= 4; q++) g += '<path d="M' + (q * w / 4).toFixed(1) + ' 0V' + h + '" stroke="#fff" stroke-opacity=".14"/>';
  const hi = v.indexOf(Math.max.apply(null, v));
  const pic = svg(w, h, '<defs><linearGradient id="' + id + 'a" x1="0" y1="0" x2="0" y2="' + h + '" gradientUnits="userSpaceOnUse">' + st(0.42) + '</linearGradient><linearGradient id="' + id + 'b" x1="0" y1="0" x2="0" y2="' + h + '" gradientUnits="userSpaceOnUse">' + st(1) + '</linearGradient></defs>' + g +
    '<path d="' + d + 'V' + h + 'H0Z" fill="url(#' + id + 'a)"/><path d="' + d + '" stroke="url(#' + id + 'b)" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/><circle cx="' + X(hi).toFixed(1) + '" cy="' + Y(v[hi]).toFixed(1) + '" r="6" fill="#fff" stroke="#1B2130" stroke-width="3"/>');
  return F({ name: 'Chart', dir: 'free', w: 361, h: icons ? 252 : 222 },
    icons && F({ name: 'Symbol', dir: 'h', abs: [0, 0], w: w, just: 'between' }, icons.map((n) => I(n, 22))),
    S(pic, { abs: [0, icons ? 32 : 2], w: w, h: h, name: 'Curve' }),
    ticks.map((t) => T('Caption', t[1], { abs: [w + 8, Math.round(Y(t[0])) + (icons ? 24 : -6)], color: 'text/tertiary' })),
    ['00:00', '06:00', '12:00', '18:00'].map((t, i) => T('Caption', t, { abs: [Math.round(i * w / 4) + (i ? 4 : 0), icons ? 230 : 200], color: 'text/tertiary' })));
};
const sheetTop = (icon, title) => F({ name: 'Header', dir: 'h', w: 'fill', h: 52, just: 'between', align: 'center', pad: [0, 12, 0, 16] }, F({ name: 'Balance', dir: 'v', w: 36, h: 36 }),
  F({ name: 'Title', dir: 'h', gap: 8, align: 'center' }, I(icon, 20), T('Button', title)),
  F({ name: 'Close', dir: 'h', w: 40, h: 40, radius: 20, align: 'center', just: 'center', fill: 'surface/raised', to: 'Weather today' }, I('close', 18)));
const textCard = (title, text) => F({ name: title, dir: 'v', w: 'fill', gap: 8 }, T('Subtitle', title), F({ name: 'Text box', dir: 'v', w: 'fill', pad: 16, radius: 16, fill: 'surface/raised' }, T('Body', text, { w: 'fill' })));
const segment = (names, on, p) => F(Object.assign({ name: 'Segments', dir: 'h', w: 'fill', h: 44, pad: 4, gap: 4, radius: 14, fill: 'surface/raised' }, p), names.map((n, i) => F({ name: n, dir: 'h', w: 'fill', h: 'fill', align: 'center', just: 'center', radius: 10, fill: i === on ? ['FFFFFF', 0.2] : null }, T(i === on ? 'Secondary bold' : 'Secondary', n))));
const T26 = [28, 28, 28, 27, 26, 26, 26, 26, 28, 30, 31, 32, 33, 34, 34, 33, 31, 31, 30, 29, 28, 27, 27, 26];
const UV26 = [0, 0, 0, 0, 0, 0, 0, 0.3, 1.4, 3.5, 6.5, 8.8, 9.7, 8.4, 5.4, 2.4, 0.6, 0.1, 0, 0, 0, 0, 0, 0];

const search = (text, active) => F({ name: 'Search box', dir: 'h', w: 'fill', h: 44, pad: [0, 14, 0, 12], gap: 8, align: 'center', radius: 14, fill: 'surface/group', to: active ? null : 'Search for a city' }, I('search', 18, { color: 'text/tertiary' }), F({ name: 'Search text', dir: 'h', gap: 2, align: 'center' }, T('Body', text, { color: active ? 'text/primary' : 'text/tertiary' }), active && R({ name: 'Cursor', w: 2, h: 20, fill: 'accent/link' })));
const city = (o, sky, to) => U('City card', { 'City': o[0], 'Local time': o[1], 'Condition': o[2], 'Temperature': o[3] + '°', 'High and low': 'H:' + o[4] + '°  L:' + o[5] + '°', $fill: SKY[sky] }, { name: o[0], to: to });
const group = (title, rows) => F({ name: title, dir: 'v', w: 'fill', gap: 8 }, T('Secondary bold', title, { color: 'text/tertiary' }),
  F({ name: 'Group', dir: 'v', w: 'fill', radius: 16, fill: 'surface/group', clip: true }, rows.reduce((a, r, i) => a.concat(i ? [F({ name: 'Inset divider', dir: 'h', w: 'fill', pad: [0, 0, 0, 16] }, line())] : [], [r]), [])));
const setting = (a, b, plain) => U('Settings row', Object.assign({ 'Label': a, 'Value': b }, plain ? { $hide: 'Arrow' } : {}), { name: a });
const switchRow = (a, note, on) => F({ name: a, dir: 'h', w: 'fill', pad: [11, 14, 11, 16], gap: 12, align: 'center' }, F({ name: 'Text', dir: 'v', w: 'fill' }, T('Body', a), T('Caption', note, { color: 'text/tertiary', w: 'fill' })), U(on ? 'Switch on' : 'Switch off'));
const result = (a, b) => F({ name: a, dir: 'v', w: 'fill', pad: [12, 0, 12, 0], to: 'City preview' }, T('Row', a), T('Secondary', b, { color: 'text/tertiary' }));
const pin = (x, y, t, n, on) => F({ name: n, dir: 'v', abs: [x - 55, y - 16], w: 110, align: 'center', gap: 3 },
  F({ name: 'Label', dir: 'h', h: 30, pad: [0, 10, 0, 10], align: 'center', radius: 15, fill: on ? 'text/primary' : ['2A3F57', 0.96] }, T('Secondary bold', t + '°', { color: on ? ['14213D', 1] : 'text/primary' })), T('Caption', n));
const intro = (icon, title, text) => F({ name: 'Introduction', dir: 'v', w: 'fill', align: 'center', gap: 14 }, I(icon, 104), F({ name: 'Spacer', dir: 'v', w: 10, h: 6 }), T('Title', title, { w: 'fill', align: 'center' }), T('Body', text, { w: 'fill', align: 'center', color: 'text/primary' }));
const bigButton = (kind, text, to) => U(kind === 1 ? 'Primary button' : 'Secondary button', { 'Text': text }, { name: text, to: to });

const SCREENS = () => [
  screen('Weather today', 'rain', { h: 'hug' }, status(), header(HCM),
    body({ pad: [0, 16, 28, 16] }, hourly(RAINTEXT, HOURS), daily(), air(), mapCard(), tiles(),
      F({ name: 'Source', dir: 'v', w: 'fill', align: 'center', gap: 2, pad: [16, 0, 0, 0] }, T('Secondary bold', 'Weather for Ho Chi Minh City'), T('Caption', 'Data from OpenWeather, updated at 17:45', { color: 'text/secondary' }))),
    toolbar({})),
  screen('Sunny', 'sun', {}, status('10:20'), header({ place: 'Phan Thiet', temp: 31, cond: 'Sunny', hi: 32, lo: 24 }),
    body({}, hourly('Sunny all afternoon. Light sea breeze.', [['Now', 'Sun', 0, '31°'], ['11:00', 'Sun', 0, '31°'], ['12:00', 'Sun', 0, '32°'], ['13:00', 'Clouds and sun', 0, '32°'], ['14:00', 'Clouds and sun', 0, '31°'], ['15:00', 'Clouds and sun', 0, '30°'], ['16:00', 'Sun', 0, '30°']]), daily(4, SUNNY, 31)), toolbar()),
  screen('Scrolled down', 'rain', {}, status(), F({ name: 'Collapsed header', dir: 'v', w: 'fill', align: 'center', pad: [16, 0, 18, 0] }, T('City name', 'Ho Chi Minh City'), T('Row', '30°  |  Light rain')), body({}, daily(), air(), mapCard()), toolbar()),
  screen('Temperature details', 'surface/group', {}, status(), sheetTop('thermometer', 'Temperature'), body({ gap: 18, pad: [8, 16, 0, 16] }, strip(),
    F({ name: 'Summary', dir: 'v', w: 'fill' }, T('Secondary', 'Saturday, December 26', { color: 'text/secondary' }), T('Figure', '34°'), T('Secondary', 'Low 26°', { color: 'text/secondary' })),
    chart(T26, 24, 36, [[24, '24°'], [28, '28°'], [32, '32°'], [36, '36°']], [['FF8240', 0], ['FFC83D', 0.6], ['86D98C', 1]], 't', ['Rain', 'Clouds', 'Clouds', 'Clouds and sun', 'Clouds and sun', 'Clouds', 'Clouds']),
    segment(['Actual', 'Feels like'], 0), textCard('During the day', 'Warmest from 13:00 to 14:00, around 34°. Cloudy, with possible light rain at midnight.'))),
  screen('UV details', 'surface/group', {}, status(), sheetTop('sun', 'UV index'), body({ gap: 18, pad: [8, 16, 0, 16] }, strip(),
    F({ name: 'Summary', dir: 'v', w: 'fill' }, T('Secondary', 'Saturday, December 26', { color: 'text/secondary' }), T('Figure', '10  Very high'), T('Secondary', 'Peaks at 12:00', { color: 'text/secondary' })),
    chart(UV26, 0, 12, [[0, '0'], [3, '3'], [6, '6'], [9, '9'], [12, '12']], [['9C4BD1', 0], ['EF4E5B', 0.3], ['FF9A3D', 0.5], ['F4D74A', 0.72], ['5BD27B', 1]], 'u'),
    textCard('What to do', 'Cover up and wear sunscreen from 09:00 to 15:00. An index of 3 or more can already harm your skin.'),
    textCard('What is the UV index', 'The number shows how strong ultraviolet rays are. The higher it is, the faster skin burns.'))),
  screen('Map', 'map/sea', {}, land('0 0 393 852', W, H), rainArea(0, 0), blob(40, 470, 120, 90, '49B6E8', 0.35, 22),
    pin(190, 422, 30, 'Ho Chi Minh City', true), pin(69, 522, 28, 'Can Tho'), pin(262, 494, 28, 'Vung Tau'), pin(346, 398, 27, 'Phan Thiet'), pin(111, 345, 31, 'Tay Ninh'),
    status(), F({ name: 'Map controls', dir: 'h', w: 'fill', just: 'between', pad: [10, 16, 0, 16] },
      F({ name: 'Done', dir: 'h', h: 44, pad: [0, 18, 0, 18], align: 'center', radius: 22, fill: ['1B2A3D', 0.92], to: 'Weather today' }, T('Button', 'Done')),
      F({ name: 'Map button', dir: 'v', radius: 22, fill: ['1B2A3D', 0.92] }, F({ name: 'Back to my location', dir: 'h', w: 44, h: 48, align: 'center', just: 'center' }, I('locate', 21)), R({ name: 'Inset divider', w: 44, h: 1, fill: 'card/divider' }), F({ name: 'List', dir: 'h', w: 44, h: 48, align: 'center', just: 'center', to: 'City list' }, I('list', 21)))),
    F({ name: 'Legend', dir: 'v', abs: [16, 124], pad: 12, gap: 6, radius: 14, fill: ['1B2A3D', 0.92] }, T('Caption', 'Precipitation'), F({ name: 'Legend scale', dir: 'h', gap: 8 },
      R({ name: 'Colors', w: 6, h: 72, radius: 3, fill: { g: [['F2994A', 1, 0], ['F2C94C', 1, 0.3], ['3F7BFF', 1, 0.6], ['49B6E8', 1, 1]] } }), F({ name: 'Level', dir: 'v', h: 72, just: 'between' }, T('Caption', 'Very heavy'), T('Caption', 'Heavy'), T('Caption', 'Moderate'), T('Caption', 'Light')))),
    F({ name: 'Map layer picker', dir: 'v', abs: [0, H - 132], w: W, h: 132, pad: [16, 16, 0, 16], gap: 10, fill: ['141C2B', 0.96] }, T('Secondary bold', 'Map layers'), segment(['Rain', 'Temperature', 'Wind', 'Clouds'], 0))),
  screen('Offline', 'cloudNight', {}, status(), F({ name: 'Offline notice', dir: 'v', w: 'fill', pad: [8, 16, 0, 16] }, F({ name: 'Notifications', dir: 'h', w: 'fill', h: 52, pad: [0, 16, 0, 14], gap: 10, align: 'center', radius: 16, fill: 'surface/raised' }, I('cloudoff', 20), T('Secondary', 'No connection. Data from 17:45.', { w: 'fill' }), T('Secondary bold', 'Try again', { color: 'accent/link' }))),
    header(HCM), body({}, hourly(RAINTEXT, HOURS), daily(3)), toolbar()),
  screen('Loading error', 'cloudNight', {}, status(), F({ name: 'Body', dir: 'v', w: 'fill', h: 'fill', pad: [0, 32, 40, 32], gap: 28, align: 'center', just: 'center' },
    F({ name: 'Message', dir: 'v', w: 'fill', align: 'center', gap: 12 }, I('cloudoff', 64), T('Title', 'Could not load the weather', { w: 'fill', align: 'center' }), T('Body', 'Check your connection and try again. Your city list is safe.', { w: 'fill', align: 'center' })),
    F({ name: 'Button', dir: 'v', gap: 12 }, bigButton(1, 'Try again', 'Weather today'), bigButton(2, 'Open city list', 'City list')))),
  screen('Location permission', 'dawn', {}, status('06:30'), F({ name: 'Body', dir: 'v', w: 'fill', h: 'fill', pad: [110, 32, 48, 32], just: 'between', align: 'center' },
    intro('Clouds and sun', 'See the weather where you are', 'The app only needs your approximate location for the forecast. You can turn it off in Settings at any time.'),
    F({ name: 'Button', dir: 'v', gap: 12 }, bigButton(1, 'Use my location', 'Weather today'), bigButton(2, 'Choose a city', 'Search for a city')))),
  screen('City list', 'surface/app', {}, status(), F({ name: 'Header', dir: 'v', w: 'fill', pad: [4, 16, 14, 16], gap: 8 }, F({ name: 'Button', dir: 'h', w: 'fill', just: 'between', align: 'center' }, T('Title', 'Weather'), F({ name: 'Open settings', dir: 'h', w: 44, h: 44, radius: 22, align: 'center', just: 'center', fill: 'surface/group', to: 'Settings' }, I('more', 22))), search('Search for a city')),
    body({ gap: 12 }, city(['Ho Chi Minh City', 'My Location', 'Light rain', 30, 33, 27], 'rain', 'Weather today'), city(['Hanoi', '17:45', 'Cloudy', 18, 19, 15], 'cloudNight', 'Weather today'), city(['Da Nang', '17:45', 'Light rain', 23, 25, 23], 'rain', 'Weather today'), city(['Tokyo', '19:45', 'Cloudy', 7, 8, 5], 'night', 'Weather today'))),
  screen('Search for a city', 'surface/app', {}, status(), F({ name: 'Header', dir: 'h', w: 'fill', pad: [8, 16, 8, 16], gap: 14, align: 'center' }, search('Da', true), F({ name: 'Cancel', dir: 'h', h: 44, align: 'center', to: 'City list' }, T('Body', 'Cancel', { color: 'accent/link' }))),
    body({ gap: 0, pad: [4, 20, 0, 20] }, result('Da Lat', 'Lam Dong, Vietnam'), line(), result('Da Nang', 'Vietnam'), line(), result('Da Bac', 'Phu Tho, Vietnam'), F({ name: 'Recent searches', dir: 'v', w: 'fill', pad: [26, 0, 0, 0] }, T('Secondary bold', 'Recent searches', { color: 'text/tertiary' }), result('Tokyo', 'Japan'), line(), result('Hanoi', 'Vietnam'))),
    F({ name: 'Keyboard area', dir: 'v', abs: [0, H - 290], w: W, h: 290, align: 'center', just: 'center', fill: 'surface/group' }, T('Secondary', 'Device keyboard', { color: 'text/tertiary' }))),
  screen('City preview', 'night', {}, status(), F({ name: 'Top bar', dir: 'h', w: 'fill', just: 'between', pad: [8, 20, 0, 20] }, F({ name: 'Cancel', dir: 'h', h: 44, align: 'center', to: 'Search for a city' }, T('Body', 'Cancel')), F({ name: 'Add', dir: 'h', h: 44, align: 'center', to: 'City list' }, T('Button', 'Add'))),
    header({ place: 'Da Lat', temp: 16, cond: 'Cloudy', hi: 23, lo: 14 }), body({}, hourly('Cloudy all night, with a low of 14° at 01:00.', [['Now', 'Clouds and moon', 0, '16°'], ['18:00', 'Clouds and moon', 0, '16°'], ['19:00', 'Clouds and moon', 0, '16°'], ['20:00', 'Clouds and moon', 0, '16°'], ['21:00', 'Clouds and moon', 0, '16°'], ['22:00', 'Clouds and moon', 0, '16°'], ['23:00', 'Clouds and moon', 0, '15°']]),
      pair(tile('Feels like', 'thermometer', 'Feels like', '16°', null, 'Same as the actual temperature.'), tile('Visibility', 'eye', 'Visibility', '10 km', null, 'Perfectly clear view.')))),
  screen('Settings', 'surface/app', {}, status(), F({ name: 'Header', dir: 'h', w: 'fill', pad: [4, 16, 14, 16], just: 'between', align: 'center' }, T('Title', 'Settings'), F({ name: 'Done', dir: 'h', h: 44, align: 'center', to: 'City list' }, T('Button', 'Done', { color: 'accent/link' }))),
    body({ gap: 20 },
      F({ name: 'Account', dir: 'h', w: 'fill', pad: 16, gap: 14, align: 'center', radius: 16, fill: 'surface/group', to: 'Sign in' }, F({ name: 'Avatar', dir: 'h', w: 44, h: 44, radius: 22, align: 'center', just: 'center', fill: 'accent/action' }, I('user', 22)), F({ name: 'Text', dir: 'v', w: 'fill' }, T('Button', 'Sign in'), T('Caption', 'Keep cities and settings on every device', { color: 'text/tertiary', w: 'fill' })), I('chevron', 18, { color: 'text/tertiary' })),
      group('Units', [setting('Temperature', '°C'), setting('Wind', 'km/h'), setting('Pressure', 'hPa'), setting('Precipitation', 'mm')]),
      group('Notifications', [switchRow('Rain alerts', 'For your current location', true), switchRow('Morning forecast', 'At 06:30', false)]),
      group('About', [setting('Data source', 'OpenWeather'), setting('Version', '2.0', true)]))),
  screen('Sign in', 'night', {}, status(), F({ name: 'Body', dir: 'v', w: 'fill', h: 'fill', pad: [96, 32, 48, 32], just: 'between', align: 'center' },
    intro('Clouds and moon', 'Keep your cities on every device', 'Sign in to have your cities and settings ready when you change phones.'),
    F({ name: 'Button', dir: 'v', gap: 12 }, bigButton(1, 'Continue with Google', 'City list'), bigButton(2, 'Continue with email', 'City list'),
      F({ name: 'Use without an account', dir: 'h', w: 329, h: 48, align: 'center', just: 'center', to: 'Settings' }, T('Body', 'Use without an account'))))),
];
const START = 'Location permission';
const place = (i) => i === 0 ? [0, 0] : i <= 7 ? [533 + (i - 1) * 473, 0] : [533 + (i - 8) * 473, 1010];
