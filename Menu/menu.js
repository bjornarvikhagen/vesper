'use strict';
const $ = s => document.querySelector(s);
const post = data => window.webkit?.messageHandlers?.vesper?.postMessage(data);
let groups, selected, row, previous, alertTimer, zoom;
let columns = [], entries = [];
const mod = (n, length) => (n % length + length) % length;
const wrap = n => mod(n, groups.length);
const motion = () => !document.body.classList.contains('still') &&
    !matchMedia('(prefers-reduced-motion: reduce)').matches;

function makeButton(parent, type, {name, glyph, detail, id}, index) {
  const el = document.createElement('button');
  el.className = type;
  el.dataset.key = type + index;
  el.innerHTML = icon(glyph==='native' ? 'folder' : glyph) + '<span class="name"></span>';
  if (glyph==='native') {
    const img = new Image();
    img.onload = () => el.firstElementChild.replaceChildren(img);
    img.src = 'vesper://icon/' + encodeURIComponent(id);
  }
  const label = el.lastElementChild;
  if (type === 'entry') {
    const title = document.createElement('span');
    title.className='title';
    title.textContent=name;
    label.append(title);
  } else label.textContent=name;
  if (detail) {
    const small = document.createElement('small');
    small.textContent = detail;
    label.append(small);
  }
  el.onclick = () => choose(el.dataset.key);
  el.onmouseenter = () => hover(el.dataset.key);
  el.onmouseleave = () => hover('');
  parent.append(el);
  return el;
}
function appearance(style, custom) {
  const portrait = $('#portrait');
  portrait.style.setProperty('--dim',style.dim);
  if (custom) portrait.style.setProperty('--photo','url("vesper://wallpaper/image.jpg")');
  else portrait.style.removeProperty('--photo');
  portrait.style.setProperty('--crop',style.fit ? 'center / contain' : custom ? 'center / cover' : '61% 36% / cover');
  portrait.classList.toggle('custom',custom);
  $('#light').hidden = !style.waves;
  document.body.classList.toggle('static-waves',!style.motion);
  if (zoom !== style.zoom) {
    zoom = style.zoom;
    if (groups) layout(true);
  }
}
function start(data, still, home, style, custom) {
  appearance(style,custom);
  document.body.classList.toggle('still',still);
  groups = data;
  selected = Math.max(0,groups.findIndex(g => g.name === home));
  previous = groups.map(() => 0);
  columns = groups.map((g,i) => makeButton($('#rail'),'category',g,i));
  loadEntries();
  layout(true);
}
function loadEntries() {
  row = previous[selected];
  $('#list').replaceChildren();
  entries = groups[selected].items.map((app,i) => makeButton($('#list'),'entry',app,i));
}
function layout(reset=false) {
  // Use one scale across all visible groups so changing categories never resizes the menu.
  const auto = zoom == null;
  const base = Math.min(innerHeight/1029,innerWidth/1740);
  const pivot = [innerWidth*.203,innerHeight*(auto ? .195 : .225)];
  const depth = auto ? 218 : 237;
  const pitch = auto ? 166 : 192;
  const available = innerHeight*($("#player").hidden ? .92 : .81) - pivot[1];
  const longest = Math.max(...groups.map(group => group.items.length));
  const fit = available / (base * (depth + (longest-1)*pitch + 66));
  const scale = base * Math.max(.4, Math.min(1.25,zoom ?? Math.min(1,fit)));

  // One category to the left, all others to the right. Smaller menus can have
  // just one or two categories, without duplicating the selection on the rail.
  const left = columns.length >= 3 ? 1 : 0;
  const right = Math.max(1,columns.length-1-left);
  const spacing = Math.min(316,innerWidth*.138/base,
      (pivot[0]-innerWidth*.012)/scale-92,
      ((innerWidth*.975-pivot[0])/scale-92)/right);
  const categoryWidth = Math.min(202,spacing-4);
  const capacity = Math.max(1,1+Math.floor((available/scale-depth-65)/pitch));
  const offset = Math.min(Math.max(0,row-1),Math.max(0,entries.length-capacity));
  const main = $('main');
  main.style.left = pivot[0]+'px';
  main.style.top = pivot[1]+'px';
  main.style.transform = 'scale('+scale+')';
  main.style.setProperty('--line',Math.min(innerWidth*.57/scale,innerWidth*.507/base)+'px');
  main.style.setProperty('--slot',categoryWidth+'px');
  if (reset) main.style.visibility = 'hidden';
  const targets = [];
  function position(el,x,y,visible,current) {
    const jump = Math.abs((el.lastX ?? x)-x) > 1.5*spacing;
    el.lastX = x;
    if (reset || jump) el.style.transition='none';
    el.style.transform = 'translate3d('+x+'px,'+y+'px,0)';
    el.classList.toggle('off', !visible);
    el.classList.toggle('current',current);
    el.tabIndex = visible ? 0 : -1;
    el.setAttribute('aria-hidden',String(!visible));
    el.setAttribute('aria-current',String(current));
    if (visible) {
      const isCat = el.classList.contains('category');
      const w = isCat ? categoryWidth : Math.max(510,181 + el.lastElementChild.offsetWidth + 33);
      const h = isCat ? (current ? 204 : 160) : 130;
      targets.push({key:el.dataset.key,x:pivot[0]+(x-(isCat?w/2:65))*scale,
        y:pivot[1]+(y-(isCat?82:h/2))*scale,w:w*scale,h:h*scale});
    }
    if (reset || jump) {
      void el.offsetWidth;
      el.style.transition='';
    }
  }
  columns.forEach((el,i) => {
    const d = wrap(i-selected+left)-left;
    position(el,d*spacing,0,true,!d);
  });
  entries.forEach((el,i) => {
    const slot = i-offset;
    position(el,0,depth + slot*pitch,slot>=0 && slot<capacity,i===row);
  });
  main.style.visibility = '';
  post({targets:liveTargets(targets)});
}
function category(i) {
  if (selected===i) return;
  const delta = wrap(i-selected)===groups.length-1 ? -1 : 1;
  selected=i;
  loadEntries();
  layout();
  if (motion()) $('#list').animate([
    {opacity:0, transform:'translateX('+55*delta+'px)'}, {opacity:1, transform:'translateX(0)'}
  ],{duration:240,easing:'ease-out'});
}
function move(n) {
  const next = Math.min(entries.length-1,Math.max(0,row+n));
  if (next===row) return;
  row=previous[selected]=next;
  layout();
}
function hover(key) {
  for (const el of document.querySelectorAll("button[data-key]")) el.classList.toggle('over',el.dataset.key===key);
}
function choose(key) {
  if (liveChoice(key)) return;
  const index = columns.findIndex(el => el.dataset.key===key);
  if (index>=0) return category(index);
  const item = entries.findIndex(el => el.dataset.key===key);
  if (item<0) return;
  move(item-row);
  const button = entries[row];
  button.classList.add('pressed');
  setTimeout(()=>button.classList.remove('pressed'),250);
  const id = groups[selected].items[row].id;
  if (id.startsWith('today.')) return showDetail(id.slice(6));
  post({launch:groups[selected].items[row].id,category:groups[selected].name});
}
function navigate(key) {
  if (liveNavigation(key)) return;
  switch(key) {
    case 'left': category(wrap(selected-1)); break;
    case 'right': category(wrap(selected+1)); break;
    case 'up': move(-1); break;
    case 'down': move(1); break;
    case 'enter': choose(entries[row].dataset.key); break;
    case 'escape': post({dismiss:true}); break;
  }
}
function notice(message) {
  clearTimeout(alertTimer);
  $('output').textContent=message;
  $('output').classList.add('visible');
  alertTimer=setTimeout(()=>$('output').classList.remove('visible'),3500);
}
function pause(hidden) { document.body.classList.toggle('paused',hidden); }
window.onresize = () => { if (groups) layout(true); };
window.oncontextmenu = e => e.preventDefault();
