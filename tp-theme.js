/* TIMPRINT — Telegram ilovalari uchun Tun / Kun ko'rinishi (06.12.2026, v2).
   Odam o'zi tanlaydi: o'ng pastdagi oy/quyosh tugmasi yoki Telegram menyusidagi «Sozlamalar».
   Tanlamagan bo'lsa — Telegram'ning o'z rejimi (kunduzgi/tungi).
   Tekshirish uchun: ?th=kun yoki ?th=tun. Ilovalar asli to'q (tungi) — bu fayl kunduzgi variantni qo'shadi. */
(function () {
  var TG = window.Telegram && window.Telegram.WebApp;
  function saved() { try { var s = localStorage.getItem('tp_theme'); if (s === 'kun' || s === 'tun') return s; } catch (e) {} return ''; }
  function want() {
    var q = /[?&]th=(kun|tun)/.exec(location.search);
    if (q) return q[1];
    var s = saved(); if (s) return s;
    if (TG && TG.colorScheme) return TG.colorScheme === 'light' ? 'kun' : 'tun';
    return (window.matchMedia && matchMedia('(prefers-color-scheme: light)').matches) ? 'kun' : 'tun';
  }
  var css = [
    'html.th-kun{--bg:#EEF2FB;--card:rgba(255,255,255,.72);--ink:#0A1630;--mut:rgba(10,22,48,.62);--line:rgba(20,39,90,.12);--cy:rgba(20,39,90,.06);--pu:rgba(20,39,90,.06);',
    '--grad:radial-gradient(900px 600px at 0% 0%,#C9D8FF 0%,rgba(201,216,255,0) 60%),radial-gradient(800px 500px at 100% 10%,rgba(246,214,140,.6) 0%,rgba(246,214,140,0) 60%),linear-gradient(180deg,#F4F6FC,#EEF2FB);color-scheme:light}',
    'html.th-kun body{background:var(--grad)!important;background-attachment:fixed!important;color:var(--ink)!important}',
    'html.th-kun *{transition:background-color .3s,color .3s,border-color .3s}',
    '@media(prefers-reduced-motion:reduce){html.th-kun *{transition:none!important}}',
    '#tpthb{position:fixed;right:max(12px,env(safe-area-inset-right,0px));bottom:calc(env(safe-area-inset-bottom,0px) + 84px);z-index:2147483000;width:40px;height:40px;border-radius:50%;',
    'display:flex;align-items:center;justify-content:center;padding:0;cursor:pointer;-webkit-tap-highlight-color:transparent;',
    'background:rgba(255,255,255,.12);border:1px solid rgba(255,255,255,.22);color:#F3D27A;backdrop-filter:blur(14px) saturate(160%);-webkit-backdrop-filter:blur(14px) saturate(160%);',
    'box-shadow:0 6px 20px rgba(0,0,0,.28);transition:transform .2s,background-color .3s,color .3s}',
    '#tpthb:active{transform:scale(.9)}#tpthb svg{width:20px;height:20px}',
    'html.th-kun #tpthb{background:rgba(255,255,255,.78)!important;border-color:rgba(20,39,90,.14)!important;color:#B07A12!important;box-shadow:0 6px 20px rgba(20,39,90,.16)}',
    '@media print{#tpthb{display:none!important}}'
  ].join('\n');
  var MOON = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M21 12.8A9 9 0 1 1 11.2 3a7 7 0 0 0 9.8 9.8z"/></svg>';
  var SUN = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 8a4 4 0 1 0 0 8 4 4 0 0 0 0-8zM12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"/></svg>';
  var TS = null, ST = null, BT = null;
  function rgb(s) { var m = /rgba?\(\s*(\d+)[,\s]+(\d+)[,\s]+(\d+)(?:[,\s\/]+([\d.]+))?/.exec(s || ''); return m ? [+m[1], +m[2], +m[3], m[4] == null ? 1 : +m[4]] : null; }
  function lum(c) { return (0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]) / 255; }
  function sat(c) { var mx = Math.max(c[0], c[1], c[2]), mn = Math.min(c[0], c[1], c[2]); return mx ? (mx - mn) / mx : 0; }
  // to'q ko'k/kulrang — fon; to'q qizil, yashil, oltin kabi rangli tugmalar — tegilmaydi
  function darkBg(c) { return lum(c) < 0.22 && (sat(c) < 0.75 || (c[2] >= c[0] && c[2] >= c[1])); }
  // to'q fon -> oq shisha; och matn -> to'q matn
  function conv(st) {
    var o = '', b = rgb(st.getPropertyValue('background-color')), keep = false, t, bc;
    if (b && b[3] > 0.3) { if (darkBg(b)) o += 'background-color:rgba(255,255,255,.72)!important;'; else if (lum(b) > 0.3) keep = true; }
    var gi = st.getPropertyValue('background-image');
    if (gi.indexOf('gradient') >= 0) { var gs = gi.match(/rgba?\([^)]*\)|#[0-9a-fA-F]{6}\b/g) || [], dark = gs.length > 0; gs.forEach(function (x) { var q = x.charAt(0) === '#' ? [parseInt(x.substr(1, 2), 16), parseInt(x.substr(3, 2), 16), parseInt(x.substr(5, 2), 16), 1] : rgb(x); if (!q || !(lum(q) < 0.25)) dark = false; }); if (dark) o += 'background-image:none!important;background-color:rgba(255,255,255,.72)!important;'; }
    t = rgb(st.getPropertyValue('color'));
    if (t && !keep && lum(t) > 0.62 && sat(t) < 0.35) o += 'color:' + (lum(t) > 0.8 ? '#0A1630' : 'rgba(10,22,48,.62)') + '!important;';
    else if (t && !keep && lum(t) > 0.55 && sat(t) >= 0.35) o += 'color:rgb(' + Math.round(t[0] * 0.62) + ',' + Math.round(t[1] * 0.62) + ',' + Math.round(t[2] * 0.62) + ')!important;';
    ['border-top-color', 'border-bottom-color', 'border-left-color', 'border-right-color'].forEach(function (p) { bc = rgb(st.getPropertyValue(p)); if (bc && lum(bc) < 0.25 && sat(bc) < 0.75) o += p + ':rgba(20,39,90,.12)!important;'; });
    return o;
  }
  function scan() {
    if (!TS) { TS = document.createElement('style'); TS.id = 'tpkun'; document.head.appendChild(TS); }
    var out = [], sh = document.styleSheets, i, j, r, rs, c;
    for (i = 0; i < sh.length; i++) {
      if (sh[i].ownerNode === TS || sh[i].ownerNode === ST) continue;
      try { rs = sh[i].cssRules; } catch (e) { continue; }
      for (j = 0; j < rs.length; j++) {
        r = rs[j];
        if (!r.selectorText || /^\s*(:root|html)\s*$/.test(r.selectorText)) continue;
        c = conv(r.style);
        if (c) out.push(':where(html.th-kun) :is(' + r.selectorText.replace(/^(html|body)\b\s*/, '') + '){' + c + '}');
      }
    }
    TS.textContent = out.join('\n');
  }
  function inl(root) {
    if (document.documentElement.className.indexOf('th-kun') < 0 || !root) return;
    var els = root.querySelectorAll ? root.querySelectorAll('[style]') : [], k, e, c;
    for (k = 0; k < els.length; k++) {
      e = els[k]; if (e.hasAttribute('data-tpo') || e.id === 'tpthb') continue; c = conv(e.style);
      if (c) { e.setAttribute('data-tpo', e.getAttribute('style')); c.split(';').forEach(function (d) { var p = d.indexOf(':'); if (p > 0) e.style.setProperty(d.slice(0, p), d.slice(p + 1).replace('!important', ''), 'important'); }); }
    }
  }
  function uninl() { var els = document.querySelectorAll('[data-tpo]'); for (var k = 0; k < els.length; k++) { els[k].setAttribute('style', els[k].getAttribute('data-tpo')); els[k].removeAttribute('data-tpo'); } }
  function tgColors(th) {
    if (!TG) return;
    try { TG.setHeaderColor && TG.setHeaderColor(th === 'kun' ? '#F4F6FC' : '#14275A'); TG.setBackgroundColor && TG.setBackgroundColor(th === 'kun' ? '#EEF2FB' : '#0A1530'); TG.setBottomBarColor && TG.setBottomBarColor(th === 'kun' ? '#EEF2FB' : '#0A1530'); } catch (e) {}
  }
  function btn() {
    if (!document.body) return;
    if (!BT) {
      BT = document.createElement('button'); BT.id = 'tpthb'; BT.type = 'button';
      BT.addEventListener('click', function (e) { e.preventDefault(); e.stopPropagation(); toggle(); });
      document.body.appendChild(BT);
    } else if (!BT.isConnected) document.body.appendChild(BT);
    var k = document.documentElement.className.indexOf('th-kun') >= 0;
    BT.innerHTML = k ? MOON : SUN;
    BT.setAttribute('aria-label', k ? 'Tungi ko‘rinish' : 'Kunduzgi ko‘rinish');
    BT.title = BT.getAttribute('aria-label');
  }
  function apply(th) {
    var h = document.documentElement;
    h.className = h.className.replace(/\s*th-(tun|kun)/g, '') + ' th-' + th;
    tgColors(th);
    if (th === 'kun') { scan(); inl(document.body || document); } else uninl();
    btn();
  }
  function toggle() {
    var t = document.documentElement.className.indexOf('th-kun') >= 0 ? 'tun' : 'kun';
    try { localStorage.setItem('tp_theme', t); } catch (e) {}
    try { TG && TG.HapticFeedback && TG.HapticFeedback.selectionChanged(); } catch (e) {}
    cur = t; apply(t);
  }
  if (!ST) { ST = document.createElement('style'); ST.id = 'tpthk'; ST.textContent = css; (document.head || document.documentElement).appendChild(ST); }
  var cur = want();
  document.documentElement.className += ' th-' + cur;
  var rq = 0, n = -1;
  function run() { rq = 0; if (BT && !BT.isConnected) btn(); if (document.documentElement.className.indexOf('th-kun') < 0) return; if (document.styleSheets.length !== n) { n = document.styleSheets.length; scan(); } inl(document.body); }
  function sched() { if (!rq) rq = requestAnimationFrame(run); }
  function start() {
    apply(cur);
    // ilovaning o'z kodi Telegram rangini keyinroq qo'ysa ham, bizniki qolsin
    setTimeout(function () { tgColors(cur); }, 400); setTimeout(function () { tgColors(cur); }, 1500);
    try { new MutationObserver(sched).observe(document.body, { childList: true, subtree: true }); } catch (e) {}
    try { new MutationObserver(function () { n = -1; sched(); }).observe(document.head, { childList: true }); } catch (e) {}
    if (TG && TG.onEvent) {
      TG.onEvent('themeChanged', function () { if (!saved()) { cur = want(); apply(cur); } });
      try { if (TG.SettingsButton) { TG.SettingsButton.show(); TG.onEvent('settingsButtonClicked', toggle); } } catch (e) {}
    }
  }
  window.tpTheme = function (t) { try { localStorage.setItem('tp_theme', t); } catch (e) {} cur = t; apply(t); };
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', start); else start();
})();
