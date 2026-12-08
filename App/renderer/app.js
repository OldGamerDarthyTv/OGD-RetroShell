// OGD RetroShell - the one app: patch (old launcher), #OGD Retro Debloater, restore, settings, activity/verbose.
// Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio) - GPL-3.0-or-later
'use strict';
(() => {
  const $ = (s, r = document) => r.querySelector(s);
  const $$ = (s, r = document) => [...r.querySelectorAll(s)];
  const api = window.ogd || null;   // null = preview in a normal browser (sample data)
  let lang = 'it', theme = 'Dark', version = '1.7.0.0 PRE-ALPHA';
  let T = window.OGD_TEXT.it, P = window.OGD_PATCH_TEXT.it;
  let state = null;          // patch state from the engine
  let cat = null, group = 'app', profile = null;   // debloater
  const selected = new Set();
  let handler = null;

  // ---------------------------------------------------------------- texts
  const fmt = (s, args) => String(s ?? '').replace(/\{(\d+)\}/g, (_, i) => (args && args[i] !== undefined ? args[i] : '')).replaceAll('{version}', version);
  const t = (k, vars) => { let s = T[k] ?? P[k] ?? k; if (vars) for (const [a, b] of Object.entries(vars)) s = s.replaceAll('{' + a + '}', b); return s; };
  const p = (k, ...args) => fmt(P[k] ?? T[k] ?? k, args);
  const L = (o) => (o && (o[lang] ?? o.it)) || '';
  const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  function applyTexts() {
    $$('[data-t]').forEach((e) => { e.textContent = t(e.dataset.t); });
    $$('[data-tp]').forEach((e) => { e.placeholder = t(e.dataset.tp); });
    $('#safeList').innerHTML = T.safe.map((s) => `<li>${esc(s)}</li>`).join('');
    const w = $('#oWall').value;
    $('#oWall').innerHTML = ['Onde', 'Aurora', 'Orizzonte', 'Windows 10', 'Pack: Onde', 'Pack: Aurora', 'Pack: Orizzonte', 'Pack: Prisma'].map((x) => `<option>${x}</option>`).join('');
    if (w) $('#oWall').value = w;
    $('#aboutText').textContent = `OGD RetroShell ${version} — #OGD Productions. ` + (lang === 'it' ? 'Interfaccia Electron, motore C# .NET 11, moduli PowerShell provati.' : 'Electron interface, C# .NET 11 engine, tested PowerShell modules.');
    document.documentElement.lang = lang;
    $('#drawerToggle').textContent = $('#drawer').classList.contains('min') ? t('drawerShow') : t('drawerHide');
    $$('#segLang button').forEach((b) => b.classList.toggle('on', b.dataset.v === lang));
    $$('#segTheme button').forEach((b) => b.classList.toggle('on', b.dataset.v === theme));
  }

  // ---------------------------------------------------------------- activity and verbose
  const now = () => new Date().toLocaleTimeString(lang === 'it' ? 'it-IT' : 'en-GB');
  function addLine(box, cls, text) {
    const d = document.createElement('div'); if (cls) d.className = cls; d.textContent = text;
    box.appendChild(d); while (box.childNodes.length > 3000) box.removeChild(box.firstChild); box.scrollTop = 1e9;
  }
  function logAct(text, cls) { addLine($('#dLog'), cls || '', now() + '  ' + text); }
  function verbose(line) {
    const x = line.replace(/^\S+\s+/, '');
    const cls = /^ERR |ERRORE|NON applicat|NON eseguit|NON rimoss|NON mantenut|failed|errori/i.test(x) ? 'err'
      : /ATTENZIONE|WARNING|SALTATO/i.test(x) ? 'warn' : x.startsWith('== ') ? 'step' : x.startsWith('> ') ? 'cmd' : 'dim';
    addLine($('#dVerbose'), cls, line);
  }
  $$('.dtab').forEach((b) => b.addEventListener('click', () => {
    $$('.dtab').forEach((x) => x.classList.toggle('on', x === b));
    $('#dLog').classList.toggle('on', b.dataset.d === 'log'); $('#dVerbose').classList.toggle('on', b.dataset.d === 'verbose');
    $('#drawer').classList.remove('min'); $('#drawerToggle').textContent = t('drawerHide');
  }));
  $('#drawerToggle').addEventListener('click', () => { const m = $('#drawer').classList.toggle('min'); $('#drawerToggle').textContent = m ? t('drawerShow') : t('drawerHide'); });

  // Engine events: verbose and activity always; the rest goes to whoever started the run.
  function onEvent(ev) {
    if (ev.type === 'v') { verbose(ev.line); return; }
    if (ev.type === 'log') {
      const txt = ev.text ?? p(ev.k, ...(ev.a || []));
      logAct(txt, ev.k === 'Failed' || ev.k === 'RestoreFail' || /exit [1-9]/.test(txt) ? 'err' : '');
    }
    if (handler) handler(ev);
  }
  if (api) api.onEvent(onEvent);

  function setBusy(b) {
    const locked = !!(state && state.missing && state.missing.length);
    $$('.act').forEach((x) => { x.disabled = b || (locked && ['btnApplyPatch', 'btnRemove', 'btnMeasure', 'btnCheck'].includes(x.id)); });
    $('#tbBusy').classList.toggle('hidden', !b);
    if (b) logAct(p('Busy'));
  }
  async function runEngine(args, h) {
    setBusy(true); handler = h || null;
    try { if (api) return await api.run(args); return { code: 0 }; }
    finally { handler = null; setBusy(false); }
  }

  // ---------------------------------------------------------------- dialogs
  function ask(title, body, buttons, opts = {}) {
    return new Promise((res) => {
      $('#askTitle').textContent = title;
      const b = $('#askBody'); b.innerHTML = '';
      if (opts.html) b.innerHTML = body; else b.textContent = body;
      $('.dialog', $('#ask')).classList.toggle('wide', !!opts.wide);
      $('#askBtns').innerHTML = buttons.map((x, i) => `<button class="btn ${x.cls || ''}" data-i="${i}">${esc(x.text)}</button>`).join('');
      $('#ask').classList.remove('hidden');
      if (opts.onOpen) opts.onOpen(b, $('#askBtns'));
      $$('#askBtns button').forEach((btn) => btn.addEventListener('click', () => {
        const r = buttons[+btn.dataset.i].value;
        const input = $('input[type=text]', b);
        $('#ask').classList.add('hidden'); res(input && r === true ? input.value : r);
      }));
    });
  }
  const confirm = (body, title = 'OGD RetroShell') => ask(title, body, [{ text: t('cancel'), value: false, cls: 'ghost' }, { text: t('ok'), value: true, cls: 'primary' }]);
  const notify = (body, title = 'OGD RetroShell') => ask(title, body, [{ text: t('ok'), value: true, cls: 'primary' }]);

  // ---------------------------------------------------------------- navigation
  function go(page) {
    $$('.nav').forEach((b) => b.classList.toggle('active', b.dataset.page === page));
    $$('.page').forEach((x) => x.classList.toggle('active', x.id === 'page-' + page));
    if ((page === 'debloat' || page === 'restore') && !cat) loadDebloat();
    else if (page === 'restore') renderBackups();
  }
  $$('.nav').forEach((b) => b.addEventListener('click', () => go(b.dataset.page)));
  $$('[data-goto]').forEach((b) => b.addEventListener('click', () => go(b.dataset.goto)));
  $$('[data-win]').forEach((b) => b.addEventListener('click', () => api && api.win(b.dataset.win)));

  // ================================================================= PATCH
  async function checkState() {
    $('#status').innerHTML = `<div class="loading">${esc(t('checking'))}</div>`;
    let data = null;
    await runEngine(['patch-stato'], (ev) => { if (ev.type === 'stato') data = ev.data; });
    if (!api) data = demoState();
    if (!data) { $('#status').innerHTML = `<div class="loading">${esc(T.engineMissing)}</div>`; return; }
    state = data;
    renderState(); syncOptions(); logAct(p('Done'));
    setBusy(false);
    if (state.missing && state.missing.length) await notify(p('MissingFiles', state.missing.join(', ')));
    if (!state.admin) await notify(t('notAdmin'));
  }
  function renderState() {
    const s = state; const rows = [];
    const yn = (v) => (v ? p('Yes') : p('No'));
    const add = (on, k, text, warn) => rows.push({ on, k, text, warn });
    if (!s.flat) { $('#status').innerHTML = ''; return; }
    const mode = { Light: p('ModeLight'), Dark: p('ModeDark') }[s.flat.mode] || p('ModeMixed');
    add(s.flat.active, t('grpLook'), s.flat.active ? p('StFlatOn', mode) : p('StFlatOff', mode));
    add(s.menu.active || s.start.installed, t('grpExtra'), (s.menu.active ? p('StMenuOn') + (s.menu.byEP ? ' (ExplorerPatcher)' : '') : p('StMenuOff')) + '   |   ' + (s.start.installed ? p('StStartOn') : p('StStartOff')));
    add(s.perf.total > 0 && s.perf.match === s.perf.total, lang === 'it' ? 'Prestazioni' : 'Performance', p('StPerf', s.perf.match, s.perf.total));
    const iconInfo = [s.look.iconStyle === 'Light' ? p('IconLight') : p('IconModern'), s.look.systemWide ? p('OptIconsAll').split(':')[0] : ''].filter(Boolean).join(', ');
    add(s.look.icons || !!s.look.theme, t('grpTheme') + ' / ' + t('grpIcons'),
      p('StLook', s.look.theme || p('StNotOgd'), s.look.icons ? p('StIconsOn', yn(s.look.ogdIcons), iconInfo) : p('StIconsOff'), s.look.views ? p('StViewsOn') : p('StViewsOff')));
    let dll;
    if (s.dll.state === 'Installed') dll = p('StDllOn', yn(s.dll.flatWindows));
    else if (s.dll.state === 'ExplorerPatcher') dll = p('StDllEP');
    else if (!s.dll.canInstall && s.dll.blockers.length) dll = p('StDllNo', s.dll.blockers.join(' '));
    else dll = p('StDllNone');
    add(s.dll.state === 'Installed', t('grpDll'), dll);
    if (s.aero) add(s.aero.active, 'Aero Lite', s.aero.active ? p('StAeroOn', p('Tint' + (s.aero.tint || 'Aero')), p('Str' + (s.aero.strength || 'Media'))) : p('StAeroOff'));
    add(false, 'Smart App Control', p('StSac', s.sac), s.sac === 'On' || s.sac === 'Evaluation');
    if (s.ai) add(!s.ai.widgets, 'Widget / Recall', p('StAI', s.ai.widgets ? p('Installed') : p('NotInstalled'), s.ai.recall));
    add(s.ux.installed, 'UltraUXThemePatcher', (s.ux.installed ? p('StUxtpOn', s.ux.version) : p('StUxtpOff')) + '  —  ' + (s.ux.thirdParty ? p('StStyle3rd', s.ux.styleName) : p('StStyleWin')), s.ux.notLoaded);
    add(s.menu.backup || s.perf.backup, 'Backup', p('StBackup', yn(s.menu.backup), yn(s.perf.backup)));
    $('#status').innerHTML = rows.map((r) => `<div class="st ${r.on ? 'on' : ''} ${r.warn ? 'warn' : ''}"><span class="dot"></span><div><div class="k">${esc(r.k)}</div><div class="t">${esc(r.text)}</div></div></div>`).join('');
    const b = $('#adminBadge'); b.textContent = s.admin ? T.adminOk : T.adminNo; b.className = 'badge ' + (s.admin ? 'ok' : 'no');
  }

  // options: same rules as the old launcher
  const o = (id) => $('#' + id);
  let startSynced = false, aeroSynced = false;
  function syncOptions() {
    const s = state;
    $('#flatModes').classList.toggle('disabled', !o('oFlat').checked);
    o('oPack').closest('label').classList.toggle('disabled', !o('oTheme').checked); o('oWall').disabled = !o('oTheme').checked;
    const ic = o('oIcons').checked;
    ['oOgdIcons', 'oIconsAll'].forEach((x) => o(x).closest('label').classList.toggle('disabled', !ic));
    o('oIconStyle').disabled = !ic; if (!ic) o('oOgdIcons').checked = false;
    const dllAvail = !!(s && s.dll && s.dll.available);
    o('oDll').closest('label').classList.toggle('disabled', !dllAvail); if (!dllAvail) o('oDll').checked = false;
    const sub = dllAvail && o('oDll').checked; const third = !!(s && s.ux && s.ux.thirdParty);
    ['oInstant', 'oEverywhere'].forEach((x) => o(x).closest('label').classList.toggle('disabled', !sub));
    ['oAccent', 'oTitle'].forEach((x) => { o(x).closest('label').classList.toggle('disabled', !sub || third); if (third) o(x).checked = false; });
    $('#dllNote').textContent = third ? p('UxKeep') : (s && s.dll && !dllAvail && s.dll.blockers.length ? p('StDllNo', s.dll.blockers.join(' ')) : '');
    if (s && s.start && s.start.installed && !startSynced) { o('oStart').checked = true; startSynced = true; }
    // Aero Lite needs the DLL layer: ticking it ticks the DLL too (unless already installed).
    const aero = o('oAero').checked; const dllIn = !!(s && s.dll && s.dll.state === 'Installed');
    o('oAeroTint').disabled = !aero; o('oAeroStrength').disabled = !aero;
    o('oAero').closest('label').classList.toggle('disabled', !!s && !dllAvail && !dllIn);
    if (aero && !dllIn && dllAvail && !o('oDll').checked) { o('oDll').checked = true; syncOptions(); return; }
    const notes = [p('AeroNote')];
    if (aero && !dllIn) notes.push(p('AeroNeedsDll'));
    if (s && s.aero && dllIn && !s.aero.dllReady) notes.push(p('AeroOldDll', s.aero.dllVersion));
    $('#aeroNote').textContent = notes.join(' ');
    if (s && s.aero && s.aero.active && !aeroSynced) { o('oAero').checked = true; o('oAeroTint').value = s.aero.tint || 'Aero'; o('oAeroStrength').value = s.aero.strength || 'Media'; aeroSynced = true; syncOptions(); }
  }
  $$('#page-patch input, #page-patch select').forEach((x) => x.addEventListener('change', syncOptions));

  function options() {
    return {
      flat: o('oFlat').checked, flatMode: ($('input[name=flatMode]:checked') || {}).value || 'Keep',
      theme: o('oTheme').checked, wall: o('oWall').value, pack: o('oPack').checked,
      icons: o('oIcons').checked, ogdIcons: o('oOgdIcons').checked, iconsAll: o('oIconsAll').checked, iconStyle: o('oIconStyle').value,
      fast: o('oFast').checked, menu: o('oMenu').checked, start: o('oStart').checked, perf: o('oPerf').checked, ai: o('oAI').checked,
      aero: o('oAero').checked, aeroTint: o('oAeroTint').value, aeroStrength: o('oAeroStrength').value,
      dll: o('oDll').checked, accent: o('oAccent').checked, instant: o('oInstant').checked, title: o('oTitle').checked, everywhere: o('oEverywhere').checked,
    };
  }
  $('#btnApplyPatch').addEventListener('click', async () => {
    const x = options();
    if (!['flat', 'theme', 'icons', 'fast', 'menu', 'start', 'perf', 'dll', 'ai', 'aero'].some((k) => x[k])) { await notify(p('NothingSelected')); return; }
    if (x.dll && state && (state.sac === 'On' || state.sac === 'Evaluation') && !(await confirm(p('DllConfirmSac', state.sac)))) return;
    const what = [];
    if (x.flat) what.push(p('OptFlat'));
    if (x.theme) what.push(p('OptTheme') + ' ' + x.wall + (x.pack ? ' + ' + p('OptPack') : ''));
    if (x.icons) what.push(p('OptIcons'));
    if (x.fast) what.push(p('OptFast'));
    if (x.menu) what.push(p('OptMenu'));
    if (x.start) what.push(p('OptStart'));
    if (x.perf) what.push(p('OptPerf'));
    if (x.ai) what.push(p('OptAI'));
    if (x.dll) what.push(p('OptEP'));
    if (x.aero) what.push(p('OptAero').split(':')[0] + ' (' + $('#oAeroTint').selectedOptions[0].textContent + ', ' + $('#oAeroStrength').selectedOptions[0].textContent + ')');
    logAct(p('Applying', what.join('; ')), 'step');
    $('#drawer').classList.remove('min');
    const bytes = new TextEncoder().encode(JSON.stringify(x));
    let bin = ''; bytes.forEach((c) => { bin += String.fromCharCode(c); });
    await runEngine(['patch-applica', '--opzioni', btoa(bin)]);
    await checkState();
  });
  $('#btnRemove').addEventListener('click', async () => {
    if (!(await confirm(p('ConfirmRemove')))) return;
    $('#drawer').classList.remove('min');
    await runEngine(['patch-rimuovi']);
    await checkState();
  });
  $('#btnCheck').addEventListener('click', checkState);
  $('#btnExplorer').addEventListener('click', () => runEngine(['explorer']));
  $('#btnReports').addEventListener('click', () => api && state && api.openPath('', state.reports));
  $('#btnMeasure').addEventListener('click', async () => {
    let label = 'prima';
    if (api) { const r = await api.get(['misura-etichetta'], 'etichetta'); if (r.ok) label = r.data.label; }
    const msg = p('MeasureLabel') + '\n' + (state && state.applied ? p('MeasureAfter') : p('MeasureBefore'));
    const v = await ask(t('measureTitle'), `<div>${esc(msg)}</div><input type="text" value="${esc(label)}">`, [{ text: t('cancel'), value: false, cls: 'ghost' }, { text: p('BtnMeasure'), value: true, cls: 'primary' }], { html: true });
    if (!v) return;
    $('#drawer').classList.remove('min');
    await runEngine(['misura', '--etichetta', String(v)]);
  });

  // ================================================================= RETRO DEBLOATER
  const items = () => (cat ? cat.items : []);
  const usable = (it) => it.available !== false;
  async function loadDebloat() {
    $('#items').innerHTML = `<div class="loading">${esc(t('loading'))}</div>`;
    const r = api ? await api.get(['stato'], 'json') : { ok: true, data: await demoCatalog() };
    if (!r.ok) { $('#items').innerHTML = `<div class="loading">${esc(t('engineMissing'))}<br><small>${esc(r.error)}</small></div>`; return; }
    cat = r.data;
    renderProfiles(); renderTabs(); renderItems(); renderBackups();
  }
  function renderProfiles() {
    $('#profiles').innerHTML = cat.profiles.map((x) => `<button class="profile ${profile === x.id ? 'on' : ''}" data-p="${x.id}">
      <b>${esc(lang === 'it' ? x.it : x.en)}</b><span>${esc(lang === 'it' ? x.descIt : x.descEn)}</span></button>`).join('');
    $$('.profile').forEach((b) => b.addEventListener('click', () => pickProfile(b.dataset.p)));
  }
  function pickProfile(id) {
    profile = id; selected.clear();
    let done = 0, na = 0, user = 0;
    for (const it of items()) {
      if (!it.profiles.includes(id)) continue;
      if (!usable(it)) { na++; continue; }
      if (it.applied) { done++; continue; }
      if (it.group === 'app' && it.appState !== 'preinstallata') { user++; continue; }   // never apps the user installed
      selected.add(it.id);
    }
    // 1.7.1.0: always say what the profile did, and show the first tab that has ticked items.
    const pr = cat.profiles.find((x) => x.id === id); const name = pr ? (lang === 'it' ? pr.it : pr.en) : id;
    const first = cat.groups.find((g) => items().some((i) => i.group === g.id && selected.has(i.id)));
    if (first) group = first.id;
    const info = (selected.size ? t('profPicked', { p: name, n: selected.size, done, na }) : t('profNone', { p: name, done, na })) + (user ? t('profUserApps', { u: user }) : '');
    const el = $('#profileInfo'); el.textContent = info; el.classList.remove('hidden'); el.classList.toggle('none', !selected.size);
    renderProfiles(); renderTabs(); renderItems();
    if (!selected.size) notify(info);
  }
  function renderTabs() {
    $('#tabs').innerHTML = cat.groups.map((g) => {
      const n = items().filter((i) => i.group === g.id && selected.has(i.id)).length;
      return `<button class="tab ${group === g.id ? 'on' : ''}" data-g="${g.id}">${esc(lang === 'it' ? g.it : g.en)}${n ? `<small>${n}</small>` : ''}</button>`;
    }).join('');
    $$('.tab').forEach((b) => b.addEventListener('click', () => { group = b.dataset.g; renderTabs(); renderItems(); }));
    $('#selCount').textContent = selected.size;
  }
  function tags(it) {
    const out = [];
    if (it.group === 'app') {
      if (it.appState === 'preinstallata') out.push(`<span class="tag">${esc(t('preinstalled'))}</span>`);
      else if (it.appState === 'utente') out.push(`<span class="tag prot">${esc(t('userApp'))}</span>`);
      else if (it.appState === 'protetta') out.push(`<span class="tag prot">${esc(t('protectedB'))}</span>`);
      else out.push(`<span class="tag">${esc(t('notPresent'))}</span>`);
    } else if (!usable(it)) out.push(`<span class="tag">${esc(it.note === 'protetto' ? t('protectedB') : t('notPresent'))}</span>`);
    else if (it.applied) out.push(`<span class="tag ok">${esc(t('applied'))}</span>`);
    else if (it.partial) out.push(`<span class="tag part">${esc(t('partial'))}</span>`);
    if (it.risk === 'medio') out.push(`<span class="tag mid">${esc(t('riskMid'))}</span>`);
    return out.join('');
  }
  function renderItems() {
    const q = $('#filter').value.trim().toLowerCase();
    const list = items().filter((i) => i.group === group).filter((i) => !q || (L(i.title) + ' ' + L(i.desc)).toLowerCase().includes(q))
      .sort((a, b) => (usable(b) - usable(a)) || L(a.title).localeCompare(L(b.title)));
    $('#items').innerHTML = list.map((it) => `<div class="item ${selected.has(it.id) ? 'sel' : ''} ${usable(it) ? '' : 'off'}" data-id="${esc(it.id)}">
      <div class="box"></div><div><div class="t">${esc(L(it.title))}</div><div class="d">${esc(L(it.desc))}</div></div><div class="tags">${tags(it)}</div></div>`).join('') || '<div class="loading">—</div>';
    $$('.item').forEach((e) => e.addEventListener('click', () => {
      const it = items().find((i) => i.id === e.dataset.id);
      if (!it || !usable(it)) return;
      if (selected.has(it.id)) selected.delete(it.id); else selected.add(it.id);
      e.classList.toggle('sel'); renderTabs();
    }));
    $('#selCount').textContent = selected.size;
  }
  $('#filter').addEventListener('input', renderItems);
  $('#selAll').addEventListener('click', () => { items().filter((i) => i.group === group && usable(i) && !i.applied).forEach((i) => selected.add(i.id)); renderTabs(); renderItems(); });
  $('#selNone').addEventListener('click', () => { items().filter((i) => i.group === group).forEach((i) => selected.delete(i.id)); renderTabs(); renderItems(); });
  $('#btnRefresh').addEventListener('click', loadDebloat);

  // progress dialog
  let total = 0, count = 0;
  function openProgress(title, n) {
    total = Math.max(1, n); count = 0;
    $('#mTitle').textContent = title; $('#mLog').innerHTML = ''; $('#mBar').style.width = '0';
    $('#mSum').textContent = ''; $('#mClose').disabled = true; $('#modal').classList.remove('hidden');
  }
  function mline(cls, text, html) { const d = document.createElement('div'); d.className = cls; if (html) d.innerHTML = html; else d.textContent = text; $('#mLog').appendChild(d); $('#mLog').scrollTop = 1e9; }
  const titleOf = (id) => { const it = items().find((i) => i.id === id); return it ? L(it.title) : id; };
  function debloatEvent(ev) {
    switch (ev.type) {
      case 'phase': mline('info', ev.msg); logAct(ev.msg); break;
      case 'restorepoint': mline(ev.ok ? 'ok' : 'bad', (ev.ok ? '✓ ' : '✗ ') + ev.msg); logAct(ev.msg, ev.ok ? '' : 'err'); break;
      case 'item':
        count++; $('#mBar').style.width = Math.round((count / total) * 100) + '%';
        if (ev.partial) mline('warn', '⚠ ' + titleOf(ev.id) + ' — ' + ev.msg);
        else mline(ev.ok ? 'ok' : 'bad', (ev.ok ? '✓ ' : '✗ ') + titleOf(ev.id) + (ev.msg ? ' — ' + ev.msg : ''));
        logAct((ev.ok ? (ev.partial ? '⚠ ' : '✓ ') : '✗ ') + titleOf(ev.id) + (ev.msg ? ' — ' + ev.msg : ''), ev.ok ? (ev.partial ? 'warn' : '') : 'err');
        break;
      case 'error': mline('bad', '✗ ' + ev.msg); logAct(ev.msg, 'err'); break;
      case 'done':
        $('#mBar').style.width = '100%';
        if (ev.aborted) $('#mSum').textContent = t('aborted');
        else $('#mSum').textContent = (ev.errors ? t('doneErr', { ok: ev.ok, err: ev.errors }) : t('doneOk', { ok: ev.ok })) + (ev.restartSuggested ? t('restartHint') : '');
        if (ev.reinstall && ev.reinstall.length) {
          mline('info', t('reinstallTitle'));
          for (const a of ev.reinstall) {
            if (!a.store) { mline('', ' • ' + a.name); continue; }
            mline('', '', ` • ${esc(a.name)} — <a data-url="${esc(a.store)}">${esc(t('reinstall'))}</a>`);
          }
          $$('#mLog a').forEach((x) => x.addEventListener('click', () => api && api.openExternal(x.dataset.url)));
        }
        $('#mClose').disabled = false; break;
      default: break;
    }
  }
  $('#mClose').addEventListener('click', () => { $('#modal').classList.add('hidden'); loadDebloat(); });
  $('#btnApply').addEventListener('click', async () => {
    if (!selected.size) { await notify(t('nothing')); return; }
    const rp = $('#chkRestore').checked;
    if (!(await confirm(t('confirmApply', { n: selected.size, rp: rp ? t('rpYes') : t('rpNo') })))) return;
    openProgress(t('applying'), selected.size);
    const ids = [...selected];
    selected.clear(); profile = null; $('#profileInfo').classList.add('hidden'); renderProfiles(); renderTabs(); renderItems();
    if (api) { const args = ['applica', '--voci', ids.join(',')]; if (!rp) args.push('--senza-ripristino'); await runEngine(args, debloatEvent); }
    else demoRun(ids);
  });

  function renderBackups() {
    const list = (cat && cat.backups) || [];
    const f = (s) => { try { return new Date(s).toLocaleString(lang === 'it' ? 'it-IT' : 'en-GB'); } catch { return s; } };
    $('#backups').innerHTML = list.length ? list.map((b, i) => `<div class="bk"><div><div class="when">${esc(f(b.createdUtc))}</div>
      <div class="what">${esc(b.items)} ${esc(t('items'))}: ${esc((b.ids || []).slice(0, 8).map(titleOf).join(', '))}${(b.ids || []).length > 8 ? '…' : ''}</div></div>
      <button class="btn act" data-i="${i}">${esc(t('restore'))}</button></div>`).join('') : `<p class="muted">${esc(t('noBackups'))}</p>`;
    $$('#backups .btn').forEach((btn) => btn.addEventListener('click', async () => {
      const b = list[+btn.dataset.i];
      if (!(await confirm(t('confirmRestore', { d: f(b.createdUtc) })))) return;
      openProgress(t('restoring'), b.items);
      if (api) await runEngine(['ripristina', '--file', b.file], debloatEvent);
    }));
  }
  $('#btnFolder').addEventListener('click', () => api && api.openPath('debloater'));

  // ================================================================= SETTINGS, CREDITS, DISCLAIMER
  async function setLang(l) {
    lang = l; T = window.OGD_TEXT[l]; P = window.OGD_PATCH_TEXT[l]; applyTexts();
    if (state) renderState();
    if (cat) { renderProfiles(); renderTabs(); renderItems(); renderBackups(); }
    if (api) await api.setPrefs({ Language: l });
  }
  async function setTheme(th) { theme = th; document.documentElement.dataset.theme = th === 'Light' ? 'light' : 'dark'; applyTexts(); if (api) await api.setPrefs({ AppTheme: th }); }
  $$('#segLang button').forEach((b) => b.addEventListener('click', () => setLang(b.dataset.v)));
  $$('#segTheme button').forEach((b) => b.addEventListener('click', () => setTheme(b.dataset.v)));
  $('#btnCredits').addEventListener('click', () => ask(t('credits'), `<div class="disc">${esc(credits())}</div>`, [{ text: t('close'), value: true, cls: 'primary' }], { html: true, wide: true }));
  $('#btnReadme').addEventListener('click', async () => {
    const r = api ? await api.get(['liberatoria', 'stato', '--lingua', lang], 'liberatoria') : { ok: true, data: { text: 'LEGGIMI' } };
    await ask(t('discTitle'), `<div class="disc">${esc((r.ok && r.data.text) || '')}</div>`, [{ text: t('close'), value: true, cls: 'primary' }], { html: true, wide: true });
  });
  function credits() {
    const it = lang === 'it';
    return [
      `OGD RetroShell ${version}`,
      it ? 'Windows 11 piatto e veloce come Windows 10, senza spostare niente.' : 'Windows 11 flat and fast like Windows 10, without moving anything.', '',
      it ? 'IDEATO, DIRETTO E PUBBLICATO DA' : 'CREATED, DIRECTED AND PUBLISHED BY',
      '  Luigi Sestili Spurio  -  #OGD Productions (OldGamerDarthy)', '  https://oldgamerdarthytv.github.io', '',
      it ? 'SVILUPPO' : 'DEVELOPMENT',
      it ? '  Progettazione, prove in macchina virtuale e sul PC, decisioni: #OGD Productions' : '  Design, virtual machine and PC testing, decisions: #OGD Productions',
      it ? '  Scrittura del codice con l\'assistenza dell\'IA Claude (Anthropic)' : '  Code written with the assistance of the Claude AI (Anthropic)',
      it ? '  Interfaccia Electron, motore C# .NET 11, moduli PowerShell' : '  Electron interface, C# .NET 11 engine, PowerShell modules', '',
      it ? 'GRAFICA' : 'GRAPHICS',
      it ? '  Logo #OGD, sfondi Onde, Aurora, Orizzonte: originali #OGD Productions' : '  #OGD logo, Onde, Aurora, Orizzonte wallpapers: #OGD Productions originals',
      it ? '  Icone "Windows 10 modernizzato" e sfondi dell\'OGD Themes Pack: generati con ChatGPT (OpenAI) per #OGD Productions' : '  "Modernized Windows 10" icons and OGD Themes Pack wallpapers: generated with ChatGPT (OpenAI) for #OGD Productions', '',
      it ? 'RIFERIMENTI E RINGRAZIAMENTI' : 'REFERENCES AND THANKS',
      it ? '  ExplorerPatcher di valinet (GPL-2.0) e Win11Debloat di Raphire (MIT): studiati come riferimento, nessun codice copiato' : '  ExplorerPatcher by valinet (GPL-2.0) and Win11Debloat by Raphire (MIT): studied as references, no code copied',
      it ? '  Documentazione ufficiale Microsoft' : '  Official Microsoft documentation',
      it ? '  A chi prova le versioni PRE-ALPHA e segnala i problemi' : '  Everyone testing the PRE-ALPHA versions and reporting problems', '',
      it ? 'LICENZA' : 'LICENSE',
      it ? '  GPL-3.0-or-later. Fornito "così com\'è", senza garanzie (vedi Leggimi).' : '  GPL-3.0-or-later. Provided "as is", without warranty (see Read me).',
      it ? '  Windows è un marchio di Microsoft Corporation. Progetto indipendente, non affiliato a Microsoft.' : '  Windows is a trademark of Microsoft Corporation. Independent project, not affiliated with Microsoft.',
    ].join('\n');
  }
  async function disclaimer() {
    if (!api) return true;
    const r = await api.get(['liberatoria', 'stato', '--lingua', lang], 'liberatoria');
    if (r.ok && r.data.accepted) return true;
    const text = (r.ok && r.data.text) || (lang === 'it' ? 'Testo della liberatoria mancante (LEGGIMI-PRIMA.txt): reinstalla il pacchetto completo.' : 'Disclaimer text missing (README-FIRST.txt): reinstall the full package.');
    const ok = await ask(t('discTitle'), `<p><b>${esc(t('discHead'))}</b></p><div class="disc">${esc(text)}</div><label class="chk"><input type="checkbox" id="discChk"><span>${esc(t('discCheck'))}</span></label>`,
      [{ text: t('discDecline'), value: false, cls: 'ghost' }, { text: t('discAccept'), value: 'yes', cls: 'primary' }],
      { html: true, wide: true, onOpen: (body, btns) => { const acc = btns.lastElementChild; acc.disabled = true; $('#discChk', body).addEventListener('change', (e) => { acc.disabled = !e.target.checked; }); } });
    if (ok !== 'yes') { await api.win('quit'); return false; }
    await api.get(['liberatoria', 'accetta', '--lingua', lang], 'liberatoria');
    return true;
  }

  // ================================================================= preview without Electron (sample data)
  function demoState() {
    return { admin: true, missing: [], reports: '', applied: true,
      flat: { active: true, mode: 'Dark' }, menu: { active: true, byEP: false, backup: true }, start: { installed: true },
      perf: { match: 18, total: 22, backup: true }, sac: 'Off', dll: { state: '', canInstall: true, available: true, blockers: [], flatWindows: false },
      look: { theme: 'Piatto scuro - Onde', icons: true, ogdIcons: false, iconStyle: 'Modern', systemWide: true, views: true },
      ai: { widgets: false, recall: 'Disabled' }, aero: { active: false, tint: 'Aero', strength: 'Media', dllReady: false, dllVersion: '' }, ux: { installed: true, version: '4.6.1', thirdParty: false, styleName: '', notLoaded: false } };
  }
  async function demoCatalog() {
    const c = await (await fetch('../../Engine/catalogo-debloater.json')).json();
    c.admin = true;
    c.items.forEach((it, i) => {
      if (it.group === 'app') { it.appState = ['preinstallata', 'preinstallata', 'utente', 'assente'][i % 4]; it.available = it.appState !== 'assente'; }
      else { it.applied = i % 5 === 0; it.partial = i % 7 === 0; it.available = true; }
    });
    c.backups = [{ file: 'x', createdUtc: new Date().toISOString(), items: 3, ids: ['privacy.telemetria', 'gaming.dvr', 'app.Microsoft.BingNews'] }];
    return c;
  }
  function demoRun(ids) {
    debloatEvent({ type: 'phase', msg: 'Creo il punto di ripristino di Windows...' });
    debloatEvent({ type: 'restorepoint', ok: true, msg: 'Punto di ripristino creato' });
    ids.forEach((id, i) => setTimeout(() => debloatEvent({ type: 'item', id, ok: true, partial: i === 2, msg: i === 2 ? 'bloccato da Windows (valore protetto)' : undefined }), 120 * (i + 1)));
    setTimeout(() => debloatEvent({ type: 'done', ok: ids.length, errors: 0, restartSuggested: true }), 120 * (ids.length + 2));
  }

  // ================================================================= start
  (async () => {
    if (api) {
      const info = await api.info();
      version = (info.version || '1.7.0') + '.0 PRE-ALPHA';
      lang = info.prefs.Language === 'en' ? 'en' : 'it';
      theme = info.prefs.AppTheme === 'Light' ? 'Light' : 'Dark';
    } else {
      const q = new URLSearchParams(location.search);
      lang = q.get('lang') === 'en' ? 'en' : 'it'; theme = q.get('theme') === 'light' ? 'Light' : 'Dark';
    }
    T = window.OGD_TEXT[lang]; P = window.OGD_PATCH_TEXT[lang];
    document.documentElement.dataset.theme = theme === 'Light' ? 'light' : 'dark';
    $('#ver').textContent = version; $('#tbVer').textContent = version;
    applyTexts(); syncOptions();
    const start = new URLSearchParams(location.search).get('page');
    if (start) go(start);
    if (!(await disclaimer())) return;
    if (api) await api.policyApply();
    if (!api) { const demo = new URLSearchParams(location.search).get('demo'); if (demo === 'busy') { setBusy(true); verbose('08:00:00.000  > FlatLook.ps1 -Action Inspect   [PowerShell 7]'); verbose('08:00:00.400  [Piatto] trasparenze: spente'); verbose('08:00:01.000  ERR esempio di errore'); logAct(p('RestoreOk', 42)); } }
    await checkState();
  })();
})();
