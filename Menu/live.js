'use strict';
let details = {}, section = '', page = 0, ambient = false;
const player = $('#player'), panel = $('#detail');
const liveButtons = document.querySelectorAll('#player button, #detail button');
for (const button of liveButtons) button.onclick = () => choose(button.dataset.key);

function liveTargets(menu) {
  if (ambient) return [];
  const hits = section ? [] : menu;
  for (const button of liveButtons) {
    const {x,y,width:w,height:h} = button.getBoundingClientRect();
    if (w && h) hits.push({key:button.dataset.key,x,y,w,h});
  }
  return hits;
}

function setAmbient(on) {
  if (ambient === on) return;
  ambient = on;
  if (on) closeDetail();
  document.body.classList.toggle('ambient',on);
  if (groups) layout();
}

function liveChoice(key) {
  if (ambient) { setAmbient(false); return true; }
  if (['previous','toggle','next'].includes(key)) {
    if (!player.hidden) post({media:key});
    return true;
  }
  if (!section) return false;
  if (key === 'back') closeDetail();
  if (key === 'earlier') showDetail(section,page-1);
  if (key === 'later') showDetail(section,page+1);
  return true;
}

function liveNavigation(key) {
  if (ambient) setAmbient(false);
  if (!section) return false;
  if (key === 'enter' || key === 'escape') closeDetail();
  else if (key === 'left' && !page) closeDetail();
  else showDetail(section,page+(['right','down'].includes(key) ? 1 : -1));
  return true;
}

function closeDetail() {
  section = '';
  panel.hidden = true;
  document.body.classList.remove('reading');
  if (groups) layout();
}

function showDetail(key, index=0) {
  const item = details[key];
  if (!item) return;
  section = key;
  document.body.classList.add('reading');
  panel.hidden = false;
  $('#detail h1').textContent = item.name;
  const pages = Math.ceil(item.lines.length/4);
  page = Math.min(pages-1,Math.max(0,index));
  const lines = $('#lines');
  lines.replaceChildren();
  for (const [label,value] of item.lines.slice(page*4,page*4+4)) {
    const dt = document.createElement('div'), dd = document.createElement('div');
    dt.textContent = label;
    dd.textContent = value;
    lines.append(dt,dd);
  }
  $('footer span').textContent = pages > 1 ? (page+1)+' / '+pages : '';
  $('[data-key=earlier]').hidden = !page;
  $('[data-key=later]').hidden = page+1 >= pages;
  layout();
}

function atmosphere(data) {
  document.body.dataset.phase = data.phase || '';
  $('#sky').classList.toggle('aurora',!!data.aurora);
  const layer = $('#particles');
  const kind = {snow:'snow',rain:'rain',storm:'rain'}[data.precipitation] || '';
  if (layer.className === kind) return;
  layer.replaceChildren();
  layer.className = kind;
  if (!kind) return;
  for (let i=0; i<54; i++) {
    const drop = document.createElement('i');
    drop.style.left = ((i*47.3)%105)+'%';
    drop.style.opacity = .14 + (i%6)*.056;
    drop.style.animationDuration = (kind === 'snow' ? 9+i%9 : 1.5+(i%8)*.12)+'s';
    drop.style.animationDelay = -(i*3.738)+'s';
    layer.append(drop);
  }
}

function updateLive(data) {
  atmosphere(data);
  const bar = $('#status');
  bar.replaceChildren();
  function part(value, shape) {
    if (!value) return;
    const el = document.createElement('span');
    if (shape) el.innerHTML = '<svg viewBox="0 0 24 24" aria-hidden="true">'+shape+'</svg>';
    el.append(value);
    bar.append(el);
  }
  const cloud = '<path d="M6 17a4 4 0 0 1 0-8 6 6 0 0 1 11.7 1A3.5 3.5 0 0 1 18 17Z"/>';
  const symbols = {
    clear:data.night ? '<path d="M18 17A9 9 0 0 1 8 3a9 9 0 1 0 10 14Z"/>' :
      '<circle cx="12" cy="12" r="5"/><path d="M12 2v2m0 16v2M2 12h2m16 0h2M5 5l1 1m12 12 1 1M5 19l1-1M18 6l1-1"/>',
    snow:'<path d="M12 2v20M4 7l16 10M4 17 20 7M9 4l3 3 3-3M9 20l3-3 3 3M4 10l4-1-1-4M20 14l-4 1 1 4M4 14l4 1-1 4M20 10l-4-1 1-4"/>',
    rain:cloud+'<path d="M8 19l-1 2m5-2-1 2m5-2-1 2"/>',
    storm:cloud+'<path d="m13 11-3 4h4l-3 7"/>'
  };
  part(data.weather,symbols[data.symbol] || cloud);
  if (data.battery != null) part(data.battery+'%','<rect x="1" y="6" width="19" height="12" rx="2"/><path d="M23 10v4"/><rect stroke="none" fill="currentColor" x="3" y="8" width="'+data.battery*.15+'" height="8"/>');
  part(data.date);
  part(data.clock);
  details = data.rows || {};
  const today = groups?.find(g => g.name === 'Today');
  if (!today) return;
  for (const item of today.items) {
    const info = details[item.id.slice(6)];
    if (info) { item.name = info.name; item.detail = info.detail; }
  }
  if (section) showDetail(section,page);
  else if (groups[selected] === today) { loadEntries(); layout(); }
}

function nowPlaying(track) {
  const wasHidden = player.hidden;
  player.hidden = !track.title;
  if (!player.hidden) {
    $('#song strong').textContent = track.title;
    $('#song span').textContent = track.artist;
    const img = $('#cover img');
    img.hidden = !track.art;
    if (track.art && img.getAttribute('src') !== track.art) img.src = track.art;
    const toggle = $('[data-key=toggle]');
    toggle.setAttribute('aria-label',track.playing ? 'Pause' : 'Play');
    toggle.querySelector('path').setAttribute('d',track.playing ? 'M5 4h5v16H5zM14 4h5v16h-5z' : 'M6 4v16l14-8z');
    const progress = $('#progress i');
    progress.getAnimations().forEach(a => a.cancel());
    const fraction = Math.max(0,Math.min(1,track.position/track.duration || 0));
    progress.style.transform = 'scaleX('+fraction+')';
    if (track.playing && track.duration > 0 && fraction < 1 && motion()) {
      progress.animate([{transform:progress.style.transform},{transform:'scaleX(1)'}],
        {duration:1000*track.duration*(1-fraction),fill:'forwards'});
    }
  }
  if (groups && wasHidden !== player.hidden) layout();
}
