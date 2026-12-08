// OGD RetroShell - interface logic (#OGD Retro Debloater).
// Copyright (C) 2026 #OGD Productions (Luigi Sestili Spurio) - GPL-3.0-or-later
'use strict';
(() => {
  const $ = (s, r = document) => r.querySelector(s);
  const $$ = (s, r = document) => [...r.querySelectorAll(s)];
  const api = window.ogd || null;   // null = preview in a normal browser (sample data)
  let lang = 'it', T = window.OGD_TEXT.it;
  let cat = null, group = 'app', profile = null;
  const selected = new Set();

  const t = (k, vars) => { let s = T[k] ?? k; if (vars) for (const [a, b] of Object.entries(vars)) s = s.replaceAll('{' + a + '}', b); return s; };
  const L = (o) => (o && (o[lang] ?? o.it)) || '';
  const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

  function applyTexts() {
    $$('[data-t]').forEach((e) => { e.textContent = t(e.dataset.t); });
    $$('[data-tp]').forEach((e) => { e.placeholder = t(e.dataset.tp); });
    $('#safeList').innerHTML = T.safe.map((s) => `<li>${esc(s)}</li>`).join('');
    document.documentElement.lang = lang;
  }

  // ---------------------------------------------------------------- navigation
  function go(page) {
    $$('.nav').forEach((b) => b.classList.toggle('active', b.dataset.page === page));
    $$('.page').forEach((p) => p.classList.toggle('active', p.id === 'page-' + page));
    if (page === 'restore') renderBackups();
  }
  $$('.nav').forEach((b) => b.addEventListener('click', () => go(b.dataset.page)));
  $$('[data-goto]').forEach((b) => b.addEventListener('click', () => go(b.dataset.goto)));
  $$('[data-win]').forEach((b) => b.addEventListener('click', () => api && api.win(b.dataset.win)));

  // ---------------------------------------------------------------- state
  async function load() {
    $('#items').innerHTML = `<div class="loading">${esc(t('loading'))}</div>`;
    let r;
    if (api) r = await api.state();
    else r = { ok: true, data: await demoData() };
    if (!r.ok) { $('#items').innerHTML = `<div class="loading">${esc(t('engineMissing'))}<br><small>${esc(r.error)}</small></div>`; return; }
    cat = r.data;
    const b = $('#adminBadge');
    b.textContent = cat.admin ? t('adminOk') : t('adminNo'); b.className = 'badge ' + (cat.admin ? 'ok' : 'no');
    renderProfiles(); renderTabs(); renderItems(); renderCards(); renderBackups();
  }

  const items = () => (cat ? cat.items : []);
  const usable = (it) => it.available !== false;

  function renderCards() {
    const c = (g) => { const all = items().filter((i) => i.group === g && usable(i)); return { a: all.filter((i) => i.applied).length, t: all.length }; };
    const cards = [['cardApps', 'app'], ['cardPriv', 'privacy'], ['cardGaming', 'gaming'], ['cardSvc', 'servizi']];
    $('#homeCards').innerHTML = cards.map(([k, g]) => {
      const v = c(g); const pct = v.t ? Math.round((v.a / v.t) * 100) : 0;
      const shown = g === 'app' ? items().filter((i) => i.group === 'app' && i.appState === 'preinstallata').length : v.a;
      const sub = g === 'app' ? (lang === 'it' ? 'ancora presenti' : 'still installed') : t('cardSub', { a: v.a, t: v.t });
      return `<div class="card"><div class="k">${esc(t(k))}</div><div class="v">${shown}</div><div class="k">${esc(sub)}</div>
        <div class="meter"><i data-w="${g === 'app' ? 100 - Math.min(100, shown * 5) : pct}"></i></div></div>`;
    }).join('');
    $$('.meter i').forEach((i) => { i.style.width = i.dataset.w + '%'; });   // CSP: no inline style attributes
  }

  function renderProfiles() {
    $('#profiles').innerHTML = cat.profiles.map((p) => `<button class="profile ${profile === p.id ? 'on' : ''}" data-p="${p.id}">
      <b>${esc(lang === 'it' ? p.it : p.en)}</b><span>${esc(lang === 'it' ? p.descIt : p.descEn)}</span></button>`).join('');
    $$('.profile').forEach((b) => b.addEventListener('click', () => pickProfile(b.dataset.p)));
  }
  function pickProfile(id) {
    profile = id; selected.clear();
    for (const it of items()) {
      if (!usable(it) || it.applied) continue;
      if (it.group === 'app' && it.appState !== 'preinstallata') continue;   // never apps the user installed
      if (it.profiles.includes(id)) selected.add(it.id);
    }
    renderProfiles(); renderTabs(); renderItems();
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
      <div class="box"></div><div><div class="t">${esc(L(it.title))}</div><div class="d">${esc(L(it.desc))}</div></div><div class="tags">${tags(it)}</div></div>`).join('')
      || `<div class="loading">—</div>`;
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
  $('#btnRefresh').addEventListener('click', load);

  // ---------------------------------------------------------------- dialogs
  function confirmBox(text) {
    return new Promise((res) => {
      const m = $('#modal'); const d = $('.dialog', m);
      const old = d.innerHTML;
      d.innerHTML = `<h3>#OGD Retro Debloater</h3><p>${esc(text)}</p><div class="confirm-actions">
        <button class="btn ghost" id="cNo">${lang === 'it' ? 'Annulla' : 'Cancel'}</button><button class="btn primary" id="cYes">OK</button></div>`;
      m.classList.remove('hidden');
      const done = (v) => { m.classList.add('hidden'); d.innerHTML = old; bindClose(); res(v); };
      $('#cYes').onclick = () => done(true); $('#cNo').onclick = () => done(false);
    });
  }
  function bindClose() { $('#mClose').onclick = () => { $('#modal').classList.add('hidden'); load(); }; }
  bindClose();

  let total = 0, count = 0;
  function openProgress(title, n) {
    total = Math.max(1, n); count = 0;
    $('#mTitle').textContent = title; $('#mLog').innerHTML = ''; $('#mBar').style.width = '0';
    $('#mSum').textContent = ''; $('#mClose').disabled = true; $('#modal').classList.remove('hidden');
  }
  function logLine(cls, text, html) {
    const div = document.createElement('div'); div.className = cls;
    if (html) div.innerHTML = html; else div.textContent = text;
    $('#mLog').appendChild(div); $('#mLog').scrollTop = 1e9;
  }
  const titleOf = (id) => { const it = items().find((i) => i.id === id); return it ? L(it.title) : id; };

  function onEvent(ev) {
    switch (ev.type) {
      case 'phase': logLine('info', ev.msg); break;
      case 'restorepoint': logLine(ev.ok ? 'ok' : 'bad', (ev.ok ? '✓ ' : '✗ ') + ev.msg); break;
      case 'item':
        count++; $('#mBar').style.width = Math.round((count / total) * 100) + '%';
        if (ev.partial) logLine('warn', '⚠ ' + titleOf(ev.id) + ' — ' + ev.msg);
        else logLine(ev.ok ? 'ok' : 'bad', (ev.ok ? '✓ ' : '✗ ') + titleOf(ev.id) + (ev.msg ? ' — ' + ev.msg : '')); break;
      case 'error': logLine('bad', '✗ ' + ev.msg); break;
      case 'done':
        $('#mBar').style.width = '100%';
        if (ev.aborted) $('#mSum').textContent = t('aborted');
        else $('#mSum').textContent = (ev.errors ? t('doneErr', { ok: ev.ok, err: ev.errors }) : t('doneOk', { ok: ev.ok })) + (ev.restartSuggested ? t('restartHint') : '');
        if (ev.reinstall && ev.reinstall.length) {
          logLine('info', t('reinstallTitle'));
          for (const a of ev.reinstall) {
            if (!a.store) { logLine('', ' • ' + a.name); continue; }
            logLine('', '', ` • ${esc(a.name)} — <a data-url="${esc(a.store)}">${esc(t('reinstall'))}</a>`);
          }
          $$('#mLog a').forEach((x) => x.addEventListener('click', () => api && api.openExternal(x.dataset.url)));
        }
        $('#mClose').disabled = false; break;
    }
  }
  if (api) api.onEvent(onEvent);

  $('#btnApply').addEventListener('click', async () => {
    if (!selected.size) { await confirmBox(t('nothing')); return; }
    const rp = $('#chkRestore').checked;
    if (!(await confirmBox(t('confirmApply', { n: selected.size, rp: rp ? t('rpYes') : t('rpNo') })))) return;
    openProgress(t('applying'), selected.size);
    if (api) await api.apply([...selected], rp);
    else demoRun([...selected]);
    selected.clear(); profile = null; renderProfiles(); renderTabs(); renderItems();
  });

  // ---------------------------------------------------------------- backups
  function renderBackups() {
    const list = (cat && cat.backups) || [];
    const fmt = (s) => { try { return new Date(s).toLocaleString(lang === 'it' ? 'it-IT' : 'en-GB'); } catch { return s; } };
    $('#backups').innerHTML = list.length ? list.map((b, i) => `<div class="bk"><div><div class="when">${esc(fmt(b.createdUtc))}</div>
      <div class="what">${esc(b.items)} ${esc(t('items'))}: ${esc((b.ids || []).slice(0, 8).map(titleOf).join(', '))}${(b.ids || []).length > 8 ? '…' : ''}</div></div>
      <button class="btn" data-i="${i}">${esc(t('restore'))}</button></div>`).join('') : `<p class="muted">${esc(t('noBackups'))}</p>`;
    $$('#backups .btn').forEach((btn) => btn.addEventListener('click', async () => {
      const b = list[+btn.dataset.i];
      if (!(await confirmBox(t('confirmRestore', { d: fmt(b.createdUtc) })))) return;
      openProgress(t('restoring'), b.items);
      if (api) await api.rollback(b.file);
    }));
  }
  $('#btnFolder').addEventListener('click', () => api && api.openFolder());

  // ---------------------------------------------------------------- preview without Electron (sample data)
  async function demoData() {
    const c = await (await fetch('../../Engine/catalogo-debloater.json')).json();
    c.admin = true;
    c.items.forEach((it, i) => {
      if (it.group === 'app') { it.appState = ['preinstallata', 'preinstallata', 'utente', 'assente'][i % 4]; it.available = it.appState !== 'assente'; }
      else { it.applied = i % 5 === 0; it.partial = i % 7 === 0; it.available = true; }
    });
    c.backups = [{ file: 'x', createdUtc: new Date().toISOString(), items: 3, ids: ['privacy.telemetria', 'gaming.dvr', 'app.Microsoft.BingNews'] }];
    document.title += ' — ' + t('demo');
    return c;
  }
  function demoRun(ids) {
    onEvent({ type: 'phase', msg: 'Creo il punto di ripristino di Windows...' });
    onEvent({ type: 'restorepoint', ok: true, msg: 'Punto di ripristino creato' });
    ids.forEach((id, i) => setTimeout(() => onEvent({ type: 'item', id, ok: i !== 2, msg: i === 2 ? 'esempio di errore' : undefined }), 120 * (i + 1)));
    setTimeout(() => onEvent({ type: 'done', ok: ids.length - 1, errors: 1, restartSuggested: true }), 120 * (ids.length + 2));
  }

  // ---------------------------------------------------------------- start
  (async () => {
    if (api) {
      const info = await api.info();
      lang = info.language === 'en' ? 'en' : 'it';
      $('#ver').textContent = (info.version || '1.6.0') + '.0 PRE-ALPHA';
    } else lang = (new URLSearchParams(location.search).get('lang') === 'en') ? 'en' : 'it';
    T = window.OGD_TEXT[lang];
    applyTexts();
    const start = new URLSearchParams(location.search).get('page');
    if (start) go(start);
    load();
  })();
})();
