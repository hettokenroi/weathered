// Vẽ bản thiết kế trong design.js thành layer, component, biến màu và kiểu chữ trong Figma.
const PAGE_LIB = 'Thành phần';
const made = { nodes: [], styles: [], vars: null, page: null };
const V = {}, STY = {}, ICONS = {}, COMPS = {}, LINKS = [], NODES = {};
const rgb = (h) => ({ r: parseInt(h.slice(0, 2), 16) / 255, g: parseInt(h.slice(2, 4), 16) / 255, b: parseInt(h.slice(4, 6), 16) / 255 });

function paint(c) {
  if (!c) return [];
  if (typeof c === 'string') return [figma.variables.setBoundVariableForPaint({ type: 'SOLID', color: rgb(TOK[c][0]), opacity: TOK[c][1] }, 'color', V[c])];
  if (Array.isArray(c)) return [{ type: 'SOLID', color: rgb(c[0]), opacity: c[1] }];
  return [{
    type: 'GRADIENT_LINEAR',
    gradientTransform: c.dir === 'h' ? [[1, 0, 0], [0, 1, 0]] : [[0, 1, 0], [-1, 0, 1]],
    gradientStops: c.g.map((s) => ({ position: s[2], color: Object.assign(rgb(s[0]), { a: s[1] }) })),
  }];
}
function blur(node, type, radius) {
  try { node.effects = [{ type: type, radius: radius, visible: true, blurType: 'NORMAL' }]; }
  catch (e) { node.effects = [{ type: type, radius: radius, visible: true }]; }
}
const ALIGN = { start: 'MIN', center: 'CENTER', end: 'MAX', between: 'SPACE_BETWEEN' };

// Đặt kích thước theo khung cha. Gọi sau khi node đã nằm trong khung cha.
function size(node, p, parent) {
  const auto = parent && 'layoutMode' in parent && parent.layoutMode !== 'NONE';
  if (p.abs) {
    if (auto) node.layoutPositioning = 'ABSOLUTE';
    node.x = p.abs[0]; node.y = p.abs[1];
  }
  if (auto && !p.abs) {
    if (p.w === 'fill') node.layoutSizingHorizontal = 'FILL';
    if (p.h === 'fill') node.layoutSizingVertical = 'FILL';
  }
}
function recolor(inst, color) {
  inst.findAll((n) => 'strokes' in n && n.strokes.length > 0).forEach((n) => { n.strokes = paint(color); });
}

const innerLinks = (list) => list.reduce((a, x) => a.concat(x.p.to ? [[x.p.name, x.p.to]] : [], innerLinks(x.c || [])), []);
const topFrame = (n) => { while (n.parent && n.parent.type !== 'PAGE') n = n.parent; return n; };
let inLibrary = true;

async function build(n, parent) {
  const p = n.p;
  let node;
  if (n.k === 'f') node = await buildFrame(n, parent, figma.createFrame());
  else if (n.k === 't') {
    node = figma.createText();
    parent.appendChild(node);
    await node.setTextStyleIdAsync(STY[n.style].id);
    node.characters = n.text;
    node.fills = paint(p.color || 'text/primary');
    node.name = p.name || n.text.trim().slice(0, 40) || 'Trống';
    if (p.align) node.textAlignHorizontal = p.align.toUpperCase();
    if (typeof p.w === 'number') { node.textAutoResize = 'HEIGHT'; node.resize(p.w, node.height); }
    else if (p.w === 'fill') node.textAutoResize = 'HEIGHT';
    size(node, p, parent);
  } else if (n.k === 'i') {
    node = ICONS[n.icon].createInstance();
    parent.appendChild(node);
    const base = isWx(n.icon) ? WX_SIZE : UI_SIZE;
    if (n.size !== base) node.rescale(n.size / base);
    node.name = p.name || 'Icon ' + n.icon;
    if (p.color) recolor(node, p.color);
    size(node, p, parent);
  } else if (n.k === 'r' || n.k === 'e') {
    node = n.k === 'r' ? figma.createRectangle() : figma.createEllipse();
    parent.appendChild(node);
    node.resize(typeof p.w === 'number' ? p.w : 10, typeof p.h === 'number' ? p.h : 10);
    node.name = p.name || 'Chấm';
    node.fills = paint(p.fill);
    if (p.radius) node.cornerRadius = p.radius;
    if (p.stroke) { node.strokes = paint(p.stroke); node.strokeWeight = p.sw || 1; node.strokeAlign = 'OUTSIDE'; }
    if (p.blur) blur(node, 'LAYER_BLUR', p.blur);
    size(node, p, parent);
  } else if (n.k === 's') {
    node = figma.createNodeFromSvg(n.svg);
    node.fills = [];
    node.name = p.name || 'Hình';
    parent.appendChild(node);
    size(node, p, parent);
  } else if (n.k === 'u') {
    node = COMPS[n.comp].createInstance();
    parent.appendChild(node);
    node.name = p.name || n.comp;
    Object.keys(n.ov).forEach((key) => {
      if (key === '$fill') { node.fills = paint(n.ov[key]); return; }
      if (key === '$hide') { node.findOne((x) => x.name === n.ov[key]).visible = false; return; }
      const child = node.findOne((x) => x.name === key && (x.type === 'TEXT' || x.type === 'INSTANCE'));
      if (!child) throw new Error('Không thấy "' + key + '" trong ' + n.comp);
      if (child.type === 'TEXT') child.characters = n.ov[key];
      else child.swapComponent(ICONS[n.ov[key]]);
    });
    size(node, p, parent);
  }
  // Liên kết nằm trong component thì gắn vào từng bản đặt trên màn hình, vì Figma chỉ nối được trong cùng một trang
  if (n.k === 'u') innerLinks(COMP[n.comp].c).forEach((l) => { const c = node.findOne((x) => x.name === l[0]); if (c) LINKS.push([c, l[1]]); });
  if (p.to && !inLibrary) LINKS.push([node, p.to]);
  return node;
}

async function buildFrame(n, parent, f) {
  const p = n.p, num = (v) => typeof v === 'number';
  if (parent) parent.appendChild(f);
  f.name = p.name || 'Khung';
  f.fills = paint(p.fill);
  f.clipsContent = !!p.clip;
  if (p.radius) f.cornerRadius = p.radius;
  if (p.bgBlur) blur(f, 'BACKGROUND_BLUR', p.bgBlur);
  if (p.dir === 'free') f.resize(p.w, p.h);
  else {
    f.layoutMode = p.dir === 'h' ? 'HORIZONTAL' : 'VERTICAL';
    f.itemSpacing = p.gap || 0;
    const q = num(p.pad) ? [p.pad, p.pad, p.pad, p.pad] : p.pad || [0, 0, 0, 0];
    f.paddingTop = q[0]; f.paddingRight = q[1]; f.paddingBottom = q[2]; f.paddingLeft = q[3];
    f.counterAxisAlignItems = ALIGN[p.align || 'start'];
    f.primaryAxisAlignItems = ALIGN[p.just || 'start'];
    f.resize(num(p.w) ? p.w : Math.max(1, f.width), num(p.h) ? p.h : Math.max(1, f.height));
    f.layoutSizingHorizontal = num(p.w) || p.w === 'fill' ? 'FIXED' : 'HUG';
    f.layoutSizingVertical = num(p.h) || p.h === 'fill' ? 'FIXED' : 'HUG';
  }
  size(f, p, parent);
  for (const c of n.c) await build(c, f);
  if (p.abs) { f.x = p.abs[0]; f.y = p.abs[1]; }
  return f;
}

async function board(name, x, y, w) {
  const f = figma.createFrame();
  f.name = name; f.layoutMode = 'HORIZONTAL'; f.layoutWrap = 'WRAP';
  f.itemSpacing = 24; f.counterAxisSpacing = 24;
  f.paddingTop = f.paddingBottom = f.paddingLeft = f.paddingRight = 32;
  f.cornerRadius = 24; f.fills = paint(SKY.rain);
  f.resize(w, 100); f.layoutSizingHorizontal = 'FIXED'; f.layoutSizingVertical = 'HUG';
  f.x = x; f.y = y;
  return f;
}

async function run() {
  const page = figma.currentPage;
  if (figma.root.children.some((q) => q.name === PAGE_LIB) || page.children.length > 0) {
    return 'Trang này đã có nội dung. Hãy mở một file trống rồi chạy lại.';
  }
  await Promise.all(Object.keys(TS).map((k) => figma.loadFontAsync({ family: 'Inter', style: TS[k][0] })));

  const col = figma.variables.createVariableCollection('Màu');
  made.vars = col;
  Object.keys(TOK).forEach((k) => {
    const v = figma.variables.createVariable(k, col, 'COLOR');
    v.setValueForMode(col.modes[0].modeId, Object.assign(rgb(TOK[k][0]), { a: TOK[k][1] }));
    v.scopes = TOK[k][2];
    V[k] = v;
  });
  Object.keys(TS).forEach((k) => {
    const s = figma.createTextStyle();
    s.name = k; s.fontName = { family: 'Inter', style: TS[k][0] }; s.fontSize = TS[k][1];
    s.lineHeight = { unit: 'PIXELS', value: TS[k][2] }; s.letterSpacing = { unit: 'PIXELS', value: TS[k][3] };
    STY[k] = s; made.styles.push(s);
  });

  const oldName = page.name;
  made.page = figma.createPage();
  made.page.name = PAGE_LIB;
  await figma.setCurrentPageAsync(made.page);
  const b1 = await board('Icon thời tiết', 0, 0, 900), b2 = await board('Icon giao diện', 0, 140, 900), b3 = await board('Khối giao diện', 0, 380, 900);
  Object.keys(WX).concat(Object.keys(UI)).forEach((k) => {
    const c = figma.createComponentFromNode(figma.createNodeFromSvg(iconSvg(k)));
    c.fills = []; c.name = (isWx(k) ? 'Thời tiết/' : 'Icon/') + k;
    if (!isWx(k)) recolor(c, 'text/primary');
    (isWx(k) ? b1 : b2).appendChild(c);
    ICONS[k] = c;
  });
  for (const k of Object.keys(COMP)) {
    const c = figma.createComponent();
    b3.appendChild(c);
    await buildFrame({ p: Object.assign({}, COMP[k].p, { name: k }), c: COMP[k].c }, null, c);
    COMPS[k] = c;
  }

  await figma.setCurrentPageAsync(page);
  page.name = 'Màn hình';
  inLibrary = false;
  made.oldName = [page, oldName];
  page.backgrounds = [{ type: 'SOLID', color: rgb('E9ECF2') }];
  const list = SCREENS();
  for (let i = 0; i < list.length; i++) {
    const s = await build(list[i], page), at = place(i);
    made.nodes.push(s);
    s.x = at[0]; s.y = at[1];
    NODES[s.name] = s;
  }
  // Nối các màn hình để bấm thử được ở chế độ Present
  let linked = 0; const missed = [];
  for (const l of LINKS) {
    const dest = NODES[l[1]];
    if (!dest) throw new Error('Không thấy màn hình ' + l[1]);
    if (topFrame(l[0]) === dest) continue;
    try { await l[0].setReactionsAsync([{ trigger: { type: 'ON_CLICK' }, actions: [{ type: 'NODE', destinationId: dest.id, navigation: 'NAVIGATE', transition: { type: 'DISSOLVE', easing: { type: 'EASE_OUT' }, duration: 0.25 }, preserveScrollPosition: false }] }]); linked++; }
    catch (e) { missed.push(l[0].name + ' → ' + l[1]); }
  }
  page.flowStartingPoints = [{ nodeId: NODES[START].id, name: 'Dùng thử app' }];
  figma.viewport.scrollAndZoomIntoView(made.nodes);
  return 'Xong: ' + list.length + ' màn hình, ' + (Object.keys(ICONS).length + Object.keys(COMPS).length) + ' thành phần, ' + linked + ' chỗ bấm được.' + (missed.length ? ' Chưa nối được: ' + missed.join(', ') : '');
}

run().then((m) => figma.closePlugin(m)).catch(async (e) => {
  // Lỗi giữa chừng thì gỡ sạch những gì plugin vừa tạo
  try {
    made.nodes.forEach((n) => { if (!n.removed) n.remove(); });
    if (made.oldName) { await figma.setCurrentPageAsync(made.oldName[0]); made.oldName[0].children.slice().forEach((n) => n.remove()); made.oldName[0].name = made.oldName[1]; }
    else if (made.page) { const other = figma.root.children.find((q) => q !== made.page); if (other) await figma.setCurrentPageAsync(other); }
    if (made.page) made.page.remove();
    made.styles.forEach((s) => s.remove());
    if (made.vars) made.vars.remove();
  } catch (x) { console.error(x); }
  console.error(e);
  figma.closePlugin('Lỗi: ' + (e && e.message ? e.message : e));
});
