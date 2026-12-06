/* TIMPRINT — Telegram ilovalari uchun Tun / Kun ko'rinishi (06.12.2026).
   Telegram'ning o'z rejimiga (kunduzgi/tungi) avtomatik moslashadi.
   Tekshirish uchun: ?th=kun yoki ?th=tun. Ilovalar asli to'q (tungi) — bu fayl kunduzgi variantni qo'shadi. */
(function () {
  var TG = window.Telegram && window.Telegram.WebApp;
  function want() {
    var q = /[?&]th=(kun|tun)/.exec(location.search);
    if (q) return q[1];
    if (TG && TG.colorScheme) return TG.colorScheme === 'light' ? 'kun' : 'tun';
    try { var s = localStorage.getItem('tp_theme'); if (s === 'kun' || s === 'tun') return s; } catch (e) {}
    return (window.matchMedia && matchMedia('(prefers-color-scheme: light)').matches) ? 'kun' : 'tun';
  }
  var css = [
    'html.th-kun{--bg:#EEF2FB;--card:rgba(255,255,255,.72);--ink:#0A1630;--mut:rgba(10,22,48,.62);--line:rgba(20,39,90,.12);--cy:rgba(20,39,90,.06);--pu:rgba(20,39,90,.06);',
    '--grad:radial-gradient(900px 600px at 0% 0%,#C9D8FF 0%,rgba(201,216,255,0) 60%),radial-gradient(800px 500px at 100% 10%,rgba(246,214,140,.6) 0%,rgba(246,214,140,0) 60%),linear-gradient(180deg,#F4F6FC,#EEF2FB);color-scheme:light}',
    'html.th-kun body{background:var(--grad)!important;background-attachment:fixed!important;color:var(--ink)!important}',
    'html.th-kun *{transition:background-color .3s,color .3s,border-color .3s}',
    '@media(prefers-reduced-motion:reduce){html.th-kun *{transition:none!important}}'
  ].join('\n');
  var TS = null, ST = null;
  function rgb(s) { var m = /rgba?\(\s*(\d+)[,\s]+(\d+)[,\s]+(\d+)(?:[,\s\/]+([\d.]+))?/.exec(s || ''); return m ? [+m[1], +m[2], +m[3], m[4] == null ? 1 : +m[4]] : null; }
  function lum(c) { return (0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]) / 255; }
  function sat(c) { var mx = Math.max(c[0], c[1], c[2]), mn = Math.min(c[0], c[1], c[2]); return mx ? (mx - mn) / mx : 0; }
  // to'q fon -> oq shisha; och matn -> to'q matn (oltin, qizil kabi rangli tugmalarga tegmaydi)
  function conv(st) {
    var o = '', b = rgb(st.getPropertyValue('background-color')), keep = false, t, bc;
    if (b && b[3] > 0.3) { var L = lum(b); if (L < 0.22 && (sat(b) < 0.75)) o += 'background-color:rgba(255,255,255,.72)!important;'; else if (L > 0.3) keep = true; }
    var gi = st.getPropertyValue('background-image');
    if (gi.indexOf('gradient') >= 0) { var gs = gi.match(/rgba?\([^)]*\)/g) || [], dark = gs.length > 0; gs.forEach(function (x) { var q = rgb(x); if (!q || lum(q) > 0.25) dark = false; }); if (dark) o += 'background-image:none!important;background-color:rgba(255,255,255,.72)!important;'; }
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
    if (document.documentElement.className.indexOf('th-kun') < 0) return;
    var els = root.querySelectorAll ? root.querySelectorAll('[style]') : [], k, e, c;
    for (k = 0; k < els.length; k++) {
      e = els[k]; if (e.hasAttribute('data-tpo')) continue; c = conv(e.style);
      if (c) { e.setAttribute('data-tpo', e.getAttribute('style')); c.split(';').forEach(function (d) { var p = d.indexOf(':'); if (p > 0) e.style.setProperty(d.slice(0, p), d.slice(p + 1).replace('!important', ''), 'important'); }); }
    }
  }
  function uninl() { var els = document.querySelectorAll('[data-tpo]'); for (var k = 0; k < els.length; k++) { els[k].setAttribute('style', els[k].getAttribute('data-tpo')); els[k].removeAttribute('data-tpo'); } }
  function apply(th) {
    var h = document.documentElement;
    h.className = h.className.replace(/\s*th-(tun|kun)/g, '') + ' th-' + th;
    if (TG) { try { var c = th === 'kun' ? '#EEF2FB' : '#0A1530'; TG.setHeaderColor && TG.setHeaderColor(th === 'kun' ? '#F4F6FC' : '#14275A'); TG.setBackgroundColor && TG.setBackgroundColor(c); } catch (e) {} }
    if (th === 'kun') { scan(); inl(document.body || document); } else uninl();
  }
  if (!ST) { ST = document.createElement('style'); ST.id = 'tpthk'; ST.textContent = css; (document.head || document.documentElement).appendChild(ST); }
  var cur = want();
  document.documentElement.className += ' th-' + cur;
  var rq = 0, n = -1;
  function run() { rq = 0; if (document.documentElement.className.indexOf('th-kun') < 0) return; if (document.styleSheets.length !== n) { n = document.styleSheets.length; scan(); } inl(document.body); }
  function sched() { if (!rq) rq = requestAnimationFrame(run); }
  function start() {
    apply(cur);
    try { new MutationObserver(sched).observe(document.body, { childList: true, subtree: true }); } catch (e) {}
    try { new MutationObserver(function () { n = -1; sched(); }).observe(document.head, { childList: true }); } catch (e) {}
    if (TG && TG.onEvent) TG.onEvent('themeChanged', function () { cur = want(); apply(cur); });
  }
  window.tpTheme = function (t) { try { localStorage.setItem('tp_theme', t); } catch (e) {} cur = t; apply(t); };
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', start); else start();
})();
