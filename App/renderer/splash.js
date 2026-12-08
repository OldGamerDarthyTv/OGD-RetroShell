// OGD RetroShell - splash. Copyright (C) 2026 #OGD Productions - GPL-3.0-or-later
'use strict';
const q = new URLSearchParams(location.search);
document.getElementById('v').textContent = (q.get('v') || '1.7.0') + '.0 PRE-ALPHA';
if (q.get('t') === 'light') document.body.classList.add('light');
