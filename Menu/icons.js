// All glyphs share a 130 x 116 box, with a pearly edge and a lavender reflection.
const glyphs = {
  sun: '<circle cx="65" cy="58" r="27"/><path stroke-linecap="round" d="M65 9v11m0 76v11M16 58h11m76 0h11M30 23l8 8m54 54 8 8M30 93l8-8m54-54 8-8"/>',
  cloud: '<path d="M36 88a21 21 0 1 1 1-42 31 31 0 0 1 61 6 18 18 0 0 1-1 36Z"/>',
  calendar: '<rect x="24" y="25" width="82" height="71" rx="7"/><path stroke-linecap="round" d="M24 45h82M44 17v16m42-16v16M41 62h6m15 0h6m15 0h6M41 78h6m15 0h6"/>',
  clock: '<circle cx="65" cy="58" r="40"/><path stroke-linecap="round" d="M65 32v27l18 10"/>',
  sunset: '<path stroke-linecap="round" d="M14 72h102M36 72a29 29 0 1 1 58 0M65 18v10M27 34l7 7m62 0 7-7M31 85h68M48 97h34"/>',
  video: '<path d="M7 19v78M31 19v78M99 19v78M123 19v78M7 30h24m0 3h68m0-3h24M7 49h24m68 0h24M7 68h24m68 0h24M7 87h24m0-4h68m0 4h24"/>',
  photo: '<path fill-rule="evenodd" d="M20 34Q10 34 10 45V88Q10 99 21 99H109Q120 99 120 88V45Q120 34 110 34H95Q88 34 86 25Q84 15 75 15H55Q46 15 44 25Q42 34 35 34ZM93 67a28 27 0 1 1-56 0 28 27 0 1 1 56 0M76 67a11 11 0 1 1-22 0 11 11 0 1 1 22 0"/>',
  music: '<path d="M44 17Q44 13 49 15Q76 25 100 14Q104 13 104 18V87C104 103 75 105 78 92Q80 81 99 80V26Q75 35 49 26V87C49 103 20 105 23 92Q25 81 44 80Z"/>',
  game: '<path d="M15 80L24 39C28 23 44 22 52 34H78C86 22 102 23 106 39L116 80C120 94 102 99 96 87L86 68H44L34 87C28 99 10 94 15 80Z"/>',
  web: '<circle cx="65" cy="58" r="39"/><ellipse cx="65" cy="58" rx="16" ry="39"/><path d="M26 58h78M33 36Q65 45 97 36M33 80Q65 71 97 80"/>',
  card: '<path fill-rule="evenodd" d="M18 29H113V87H32L18 74ZM25 54V70H41V54Z"/>',
  pictures: '<path d="M14 20h75v56H14zM38 77v17h75V38H99"/><circle cx="35" cy="38" r="5"/><path d="m22 73 18-20 17 17 10-9 10 12z"/>',
  spotify: '<path fill-rule="evenodd" d="M107 58a42 42 0 1 1-84 0 42 42 0 1 1 84 0M36 40Q67 30 95 45Q100 49 94 54Q64 40 37 49Q30 47 36 40M40 57Q66 49 89 62Q93 68 87 70Q64 58 41 65Q35 63 40 57M44 73Q63 66 83 77Q87 82 81 84Q64 75 45 80Q40 79 44 73"/>',
  cursor: '<path d="M64 12 104 35 65 57 26 35ZM25 40 61 61 25 82ZM65 63 100 85 65 105ZM104 40 72 59 104 79Z"/><path d="M29 85 59 67V102Z" opacity=".6"/>',
  arc: '<path d="M28 92 60 28Q65 18 72 30L102 92M24 64Q65 96 104 64" stroke-width="14" stroke-linejoin="round" stroke-linecap="round"/>',
  terminal: '<rect x="17" y="23" width="96" height="70" rx="7"/><path d="m35 43 17 15-17 15m26-1h27"/>',
  chat: '<path d="M20 51a45 33 0 1 1 24 30L23 91l6-20Q20 62 20 51"/>',
  play: '<path d="M38 20 103 58 38 96Z" stroke-linejoin="round" stroke-width="6"/>',
  tools: '<rect x="17" y="35" width="96" height="58" rx="8"/><path d="M47 34V22H83V34M17 57H113M42 51V67M88 51V67"/>',
  power: '<path d="M65 13V55M49 28A36 36 0 1 0 81 28" stroke-width="8" stroke-linecap="round"/>',
  compass: '<circle cx="65" cy="58" r="40"/><path d="m40 83 16-34 34-16-16 34zM56 49l18 18"/>',
  chess: '<path d="M33 18h13v13h12V18h14v13h12V18h13v28H33ZM44 53H86Q82 73 93 85H37Q48 73 44 53M32 91h66v8H32Z"/>',
  folder: '<path d="M16 26H50L62 38H114V91H16Z"/>',
  sound: '<path d="M22 43H40L62 24V92L40 73H22ZM77 40Q94 58 77 76M89 28Q119 58 89 88" stroke-linejoin="round" stroke-linecap="round"/>',
  sparkle: '<path d="M60 13Q64 53 100 58Q64 63 60 103Q56 63 20 58Q56 53 60 13M96 12Q98 29 114 31Q98 33 96 50Q94 33 78 31Q94 29 96 12"/>',
  orb: '<circle cx="65" cy="58" r="42" fill="url(#blue)" stroke="#b5b7dc"/><g transform="rotate(-18 65 58)" stroke="url(#metal)" stroke-width="8" fill="none"><ellipse cx="65" cy="58" rx="19" ry="39"/><ellipse cx="65" cy="58" rx="39" ry="17"/><path d="M32 36Q68 47 88 90M32 80Q53 40 98 38"/></g><circle cx="65" cy="58" r="41" fill="url(#shine)" stroke="none"/>'
};
const outline = new Set(['sun','cloud','calendar','clock','sunset','video','web','pictures','terminal','compass','arc','tools','sound','power']);
const defs = `<svg width="0" height="0" style="position:absolute" aria-hidden="true"><defs>
<linearGradient id="pearl" x1="25%" y1="-10%" x2="65%" y2="110%">
<stop stop-color="#fff"/><stop offset=".25" stop-color="#fbfaff"/><stop offset=".48" stop-color="#d6d0ff"/>
<stop offset=".66" stop-color="#e1daff"/><stop offset=".93" stop-color="#fff"/><stop offset="1" stop-color="#cfc5ff"/>
</linearGradient>
<radialGradient id="blue" cx=".4" cy=".36" r=".66"><stop stop-color="#fdfbff"/><stop offset=".3" stop-color="#838fe3"/><stop offset=".63" stop-color="#3c4882"/><stop offset=".87" stop-color="#1d244b"/><stop offset="1" stop-color="#999ece"/></radialGradient>
<linearGradient id="metal" x2="40%" y2="100%"><stop stop-color="#3b4c99"/><stop offset=".39" stop-color="#fff"/><stop offset=".69" stop-color="#6577bc"/><stop offset="1" stop-color="#a2a8e0"/></linearGradient>
<radialGradient id="shine" cx=".39" cy=".35" r=".57"><stop stop-color="white"/><stop offset=".19" stop-color="#ffffffac"/><stop offset=".6" stop-color="#ffffff00"/><stop offset="1" stop-color="#899df533"/></radialGradient>
</defs></svg>`;
document.body.insertAdjacentHTML('afterbegin', defs);
function icon(key) {
  const stroke = outline.has(key);
  return `<span class="icon" aria-hidden="true"><svg viewBox="0 0 130 116"
    fill="${stroke?'none':'url(#pearl)'}" stroke="${stroke?'url(#pearl)':'#fff'}"
    stroke-width="${stroke?5:1.7}">${glyphs[key]}</svg></span>`;
}

// Faint veils with narrow highlights. Fade the surface inward from each curved edge.
function veil(id, path, side) {
  const strokes = Array.from({length:24}, (_,i) => [3+i*4.5, .115*Math.exp(-i/9)]);
  return `<svg viewBox="0 0 2000 1030" preserveAspectRatio="none"><defs>
    <linearGradient id="v${id}"><stop stop-color="#fff" stop-opacity=".32"/>
    <stop offset=".1" stop-color="#fff"/><stop offset=".27" stop-color="#fff" stop-opacity=".12"/>
    <stop offset=".48" stop-color="#fff"/><stop offset=".72" stop-color="#fff" stop-opacity=".09"/>
    <stop offset="1" stop-color="#fff" stop-opacity=".65"/></linearGradient>
    <clipPath id="c${id}"><path d="${path}V${side}H0Z"/></clipPath></defs>

    <g fill="none" stroke="url(#v${id})" clip-path="url(#c${id})">
    <g opacity=".225">${strokes.map(([w,a])=>`<path d="${path}" stroke-width="${w*2}" opacity="${a}"/>`).join('')}</g>
    <path d="${path}" stroke-width="4" opacity=".14"/><path d="${path}" stroke-width="2.7" opacity=".56"/>
    </g></svg>`;
}
document.getElementById('light').innerHTML =
  veil(1,'M0 461 C700 -36 1040 953 2000 419',1030) +
  veil(2,'M0 660 C535 926 870 196 1575 342 S1850 421 2000 201',0) +
  veil(3,'M0 723 C454 854 563 943 999 676 C1330 487 1740 746 2000 186',0);
