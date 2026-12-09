// ============ DEEP MERGE EXTRA I18N ============
(function mergeExtras(){
  if (!window.I18N_EXTRA) return;
  const merge = (a, b) => {
    for (const k in b) {
      if (b[k] && typeof b[k] === 'object' && !Array.isArray(b[k])) {
        a[k] = a[k] || {};
        merge(a[k], b[k]);
      } else {
        a[k] = b[k];
      }
    }
  };
  for (const lang in I18N_EXTRA) {
    I18N[lang] = I18N[lang] || {};
    merge(I18N[lang], I18N_EXTRA[lang]);
  }
})();

// ============ STATE ============
const state = { ...TWEAK_DEFAULTS };

// Tweak keys we added
state.demo = state.demo || 'perm';
state.loop = state.loop || 'on';

// ============ I18N ============
function t(path) {
  const dict = I18N[state.lang] || I18N.en;
  return path.split('.').reduce((acc, k) => acc && acc[k], dict);
}
function applyI18n() {
  document.documentElement.lang = state.lang;
  window.CURRENT_LANG = state.lang;
  document.querySelectorAll('[data-i18n]').forEach(el => {
    const key = el.getAttribute('data-i18n');
    const val = t(key);
    if (val == null) return;
    if (el.hasAttribute('data-i18n-html')) {
      el.innerHTML = val;
    } else {
      el.textContent = val;
    }
  });
  // Re-render dynamic sections
  renderFeatureGrid();
  renderFaq();
  renderLangPop();
  const l = LANGS.find(x => x.code === state.lang);
  if (l) {
    document.getElementById('langFlag').textContent = l.flag;
    document.getElementById('langCode').textContent = l.code.toUpperCase().split('-')[0];
  }
  updateHeroNotch();
  window.dispatchEvent(new CustomEvent('vigil:langChange', { detail: { lang: state.lang } }));
}

// ============ ACCENT (live color tweak) ============
function applyAccent(hex) {
  document.documentElement.style.setProperty('--accent', hex);
  // approximate dim
  document.documentElement.style.setProperty('--accent-dim', hex);
}

// ============ RENDER ICONS ============
function renderIcons() {
  document.getElementById('iconDownload').innerHTML = ICONS.download;
  document.getElementById('installInfoIcon').innerHTML = ICONS.info;

  // Invader in hero notch
  const inv = document.getElementById('heroInv');
  if (inv) inv.innerHTML = invaderSVG('currentColor', 14);

  // Pricing invader
  const pinv = document.getElementById('pricingInv');
  if (pinv) pinv.innerHTML = invaderSVG('currentColor', 32);

  // Replace all notch-invaders that have VIG placeholder
  document.querySelectorAll('.notch-invader').forEach(el => {
    if (el.textContent.trim() === 'VIG') {
      el.innerHTML = invaderSVG('currentColor', 14);
    }
  });
}

// ============ FEATURE GRID ============
function renderFeatureGrid() {
  const container = document.getElementById('featureGrid');
  if (!container) return;
  const items = [
    { key: 'f1', icon: ICONS.shield },
    { key: 'f2', icon: ICONS.question },
    { key: 'f3', icon: ICONS.monitor },
    { key: 'f4', icon: ICONS.bolt },
    { key: 'f5', icon: ICONS.jump },
    { key: 'f6', icon: ICONS.globe },
  ];
  container.innerHTML = items.map(it => `
    <div class="fcard">
      <div class="fcard-icon">${it.icon}</div>
      <h3>${t('grid.' + it.key + '.t')}</h3>
      <p>${t('grid.' + it.key + '.d')}</p>
    </div>
  `).join('');
}

// ============ FAQ ============
function renderFaq() {
  const list = document.getElementById('faqList');
  if (!list) return;
  const items = ['q1', 'q2', 'q3', 'q4', 'q5'];
  list.innerHTML = items.map((k, i) => `
    <div class="faq-item${i===0?' open':''}">
      <button class="faq-q">
        <span>${t('faq.' + k + '.q')}</span>
        <span class="plus">${ICONS.plus}</span>
      </button>
      <div class="faq-a"><p>${t('faq.' + k + '.a')}</p></div>
    </div>
  `).join('');
  list.querySelectorAll('.faq-item').forEach(item => {
    item.querySelector('.faq-q').addEventListener('click', () => {
      item.classList.toggle('open');
    });
  });
}

// ============ LANG POPOVER ============
function renderLangPop() {
  const pop = document.getElementById('langPop');
  if (!pop) return;
  pop.innerHTML = LANGS.map(l => `
    <button data-lang="${l.code}" class="${l.code === state.lang ? 'sel' : ''}">
      <span class="flag">${l.flag}</span>
      <span>${l.label}</span>
      <span class="code">${l.code}</span>
    </button>
  `).join('');
  pop.querySelectorAll('button').forEach(b => {
    b.addEventListener('click', e => {
      state.lang = b.getAttribute('data-lang');
      applyI18n();
      pop.classList.remove('active');
      persist();
    });
  });
}

// ============ HERO NOTCH DEMO ============
let heroAnimTimer = null;

function buildHeroPermission() {
  return `
    <div class="notch-expanded-head">
      <span class="notch-invader">${invaderSVG('currentColor', 14)}</span>
      <span class="notch-title">${t('notch.prompt')}</span>
      <span class="notch-badge">${t('notch.danger')}</span>
    </div>
    <div class="notch-body">
      <div style="font-size:11px;color:var(--muted);font-family:var(--mono);margin-bottom:8px">
        claude-code · ${t('notch.willRun')}
      </div>
      <div class="notch-cmd">
        <span class="danger">sudo</span> <span class="warn">rm</span> -rf /tmp/test
      </div>
      <div class="notch-meta">
        <span>${t('notch.project')}: acme-api</span>
        <span>pid 48221</span>
      </div>
    </div>
    <div class="notch-actions">
      <button class="notch-btn notch-btn-deny">${t('notch.deny')}</button>
      <button class="notch-btn notch-btn-allow">${t('notch.allow')}</button>
    </div>
  `;
}
function buildHeroAsk() {
  return `
    <div class="notch-expanded-head">
      <span class="notch-invader">${invaderSVG('currentColor', 14)}</span>
      <span class="notch-title">Which deployment target?</span>
    </div>
    <div style="padding:0 20px 12px;font-size:11px;color:var(--muted);font-family:var(--mono)">
      claude · AskUserQuestion
    </div>
    <div class="q-choices">
      <button class="q-choice"><span>Production</span><span class="kbd">⌘1</span></button>
      <button class="q-choice sel"><span>Staging</span><span class="kbd">⌘2</span></button>
      <button class="q-choice"><span>Local</span><span class="kbd">⌘3</span></button>
    </div>
  `;
}
function buildHeroMonitor() {
  return `
    <div class="notch-expanded-head">
      <span class="notch-invader">${invaderSVG('currentColor', 14)}</span>
      <span class="notch-title">Agents — 3 running</span>
    </div>
    <div class="agent-list">
      <div class="agent-row"><span class="a-dot"></span><span class="a-name">claude-code</span><span class="a-meta"><span>Edit tool</span><span>2h 14m</span></span></div>
      <div class="agent-row"><span class="a-dot" style="background:var(--warn);box-shadow:0 0 6px var(--warn)"></span><span class="a-name">codex</span><span class="a-meta"><span>Bash</span><span>0h 08m</span></span></div>
      <div class="agent-row"><span class="a-dot"></span><span class="a-name">gemini</span><span class="a-meta"><span>idle</span><span>1h 02m</span></span></div>
    </div>
  `;
}
function buildHeroAwake() {
  return `
    <div class="notch-expanded-head">
      <span class="notch-invader">${invaderSVG('currentColor', 14)}</span>
      <span class="notch-title">Keep Mac awake</span>
      <span class="notch-badge" style="background:rgba(77,255,150,.15);color:var(--accent)">ACTIVE</span>
    </div>
    <div class="ka-picker">
      <div class="ka-agent">
        <span style="width:6px;height:6px;border-radius:50%;background:var(--accent);box-shadow:0 0 6px var(--accent)"></span>
        <span style="color:var(--text);font-weight:600">claude-code</span>
        <span style="color:var(--muted);margin-left:auto">pid 48221</span>
      </div>
      <div style="font-size:11px;color:var(--muted);font-family:var(--mono);margin-bottom:10px;text-transform:uppercase;letter-spacing:.05em">Grace period</div>
      <div class="ka-options">
        <button class="ka-opt">+15m</button>
        <button class="ka-opt">+30m</button>
        <button class="ka-opt">+1h</button>
        <button class="ka-opt sel">+2h</button>
        <button class="ka-opt" style="grid-column:span 2">until I stop it</button>
      </div>
    </div>
  `;
}
const heroBuilders = {
  perm: buildHeroPermission,
  ask: buildHeroAsk,
  monitor: buildHeroMonitor,
  awake: buildHeroAwake
};

function setHeroExpanded(kind) {
  const notch = document.getElementById('heroNotch');
  if (!notch) return;
  notch.classList.remove('notch-pill');
  notch.classList.add('notch-expanded');
  notch.style.width = '';
  notch.innerHTML = (heroBuilders[kind] || buildHeroPermission)();
}
function setHeroPill() {
  const notch = document.getElementById('heroNotch');
  if (!notch) return;
  notch.classList.remove('notch-expanded');
  notch.classList.add('notch-pill');
  notch.innerHTML = `
    <span class="notch-invader">${invaderSVG('currentColor', 14)}</span>
    <span style="font-family:var(--mono);font-size:12px">${t('notch.pill')}</span>
  `;
}
function updateHeroNotch() {
  // Stop any running animation
  if (heroAnimTimer) { clearTimeout(heroAnimTimer); heroAnimTimer = null; }
  if (state.loop === 'on') {
    startHeroLoop();
  } else {
    setHeroExpanded(state.demo);
  }
}
function startHeroLoop() {
  const sequence = ['pill', 'expand'];
  let phase = 0;
  const step = () => {
    if (phase % 2 === 0) {
      setHeroPill();
      heroAnimTimer = setTimeout(step, 2200);
    } else {
      setHeroExpanded(state.demo);
      heroAnimTimer = setTimeout(step, 4200);
    }
    phase++;
  };
  setHeroPill();
  heroAnimTimer = setTimeout(step, 1800);
}

// ============ TWEAKS PANEL ============
function initTweaks() {
  const tLang = document.getElementById('tweakLang');
  tLang.innerHTML = LANGS.map(l => `<option value="${l.code}">${l.label}</option>`).join('');
  tLang.value = state.lang;
  tLang.addEventListener('change', e => { state.lang = e.target.value; applyI18n(); persist(); });

  const tAcc = document.getElementById('tweakAccent');
  tAcc.value = state.accent;
  tAcc.addEventListener('input', e => { state.accent = e.target.value; applyAccent(state.accent); persist(); });

  const tDemo = document.getElementById('tweakDemo');
  tDemo.value = state.demo;
  tDemo.addEventListener('change', e => { state.demo = e.target.value; updateHeroNotch(); persist(); });

  const tLoop = document.getElementById('tweakLoop');
  tLoop.value = state.loop;
  tLoop.addEventListener('change', e => { state.loop = e.target.value; updateHeroNotch(); persist(); });
}

function persist() {
  try {
    window.parent.postMessage({
      type: '__edit_mode_set_keys',
      edits: { lang: state.lang, accent: state.accent, demo: state.demo, loop: state.loop }
    }, '*');
  } catch(e) {}
}

// ============ EDIT MODE INTEGRATION ============
window.addEventListener('message', e => {
  const d = e.data || {};
  if (d.type === '__activate_edit_mode') {
    document.getElementById('tweaksPanel').classList.add('active');
  }
  if (d.type === '__deactivate_edit_mode') {
    document.getElementById('tweaksPanel').classList.remove('active');
  }
});
try {
  window.parent.postMessage({ type: '__edit_mode_available' }, '*');
} catch(e) {}

// ============ LANG BTN ============
document.addEventListener('DOMContentLoaded', () => {
  const btn = document.getElementById('langBtn');
  const pop = document.getElementById('langPop');
  btn.addEventListener('click', e => {
    e.stopPropagation();
    pop.classList.toggle('active');
  });
  document.addEventListener('click', () => pop.classList.remove('active'));
});

// ============ INSTALL STEP VISUALS ============
function renderInstallSteps() {
  document.getElementById('stepVis1').innerHTML = `
    <div class="ss">
      <div style="text-align:center">
        <div style="width:56px;height:56px;margin:0 auto 10px;background:rgba(77,255,150,.08);border-radius:14px;display:flex;align-items:center;justify-content:center;box-shadow:0 0 20px rgba(77,255,150,.3)">
          ${invaderSVG('var(--accent)', 28)}
        </div>
        <div style="font-family:var(--mono);font-size:10px;color:var(--muted)">Vigil.dmg · 4.2 MB</div>
        <div style="margin-top:6px;display:flex;gap:4px;justify-content:center">
          <div style="width:40px;height:3px;background:var(--accent);border-radius:2px"></div>
          <div style="width:20px;height:3px;background:var(--border-strong);border-radius:2px"></div>
        </div>
      </div>
    </div>
  `;
  document.getElementById('stepVis2').innerHTML = `
    <div class="ss">
      <div class="install-dialog">
        <h5>"Vigil" cannot be opened</h5>
        <p>macOS cannot verify this app is free from malware.</p>
        <div class="btns">
          <button>Move to Bin</button>
          <button class="primary">OK</button>
        </div>
      </div>
    </div>
  `;
  document.getElementById('stepVis3').innerHTML = `
    <div class="ss">
      <div style="width:92%;background:#1c1c1e;border:1px solid #3a3a3e;border-radius:10px;padding:12px;font-size:10px;color:#e0e0e2">
        <div style="font-weight:600;margin-bottom:8px">Privacy &amp; Security</div>
        <div style="display:flex;align-items:center;gap:8px;padding:8px;background:#2a2a2e;border-radius:6px">
          ${invaderSVG('#4DFF96', 16)}
          <span>"Vigil" was blocked from use</span>
          <button style="margin-left:auto;background:#3b82f6;color:#fff;border:none;padding:4px 10px;border-radius:4px;font-size:9px">Open Anyway</button>
        </div>
      </div>
    </div>
  `;
  document.getElementById('stepVis4').innerHTML = `
    <div class="ss" style="background:linear-gradient(160deg,#1a2036,#0e1020)">
      <div class="mbp-top" style="height:100%">
        <div class="mbp-top-bar" style="height:18px"></div>
        <div class="notch-wrap" style="margin-top:0">
          <div class="notch notch-pill" style="padding:4px 14px;min-height:18px">
            ${invaderSVG('var(--accent)', 10)}
            <span style="font-family:var(--mono);font-size:9px">all quiet</span>
          </div>
        </div>
      </div>
    </div>
  `;
}

// ============ BOOT ============
applyAccent(state.accent);
renderIcons();
applyI18n();
renderInstallSteps();
initTweaks();

// ============ HERO SCREENSHOT ROTATOR ============
const HERO_SHOTS = [
  { src: 'assets/crop-shot-permission.png' },
  { src: 'assets/crop-shot-deploy.png' },
  { src: 'assets/crop-shot-agents.png' },
  { src: 'assets/crop-shot-music.png' },
  { src: 'assets/crop-shot-done.png' }
];
let heroRotTimer = null;
let heroIdx = 0;
function startHeroRotator() {
  if (heroRotTimer) { clearInterval(heroRotTimer); heroRotTimer = null; }
  const img = document.getElementById('heroShot');
  if (!img) return;
  if (state.loop === 'off') return;
  heroRotTimer = setInterval(() => {
    heroIdx = (heroIdx + 1) % HERO_SHOTS.length;
    img.style.opacity = '0';
    setTimeout(() => {
      img.src = HERO_SHOTS[heroIdx].src;
      img.style.opacity = '1';
    }, 300);
  }, 3400);
}

// ============ COUNTDOWN (dummy, 14 days out) ============
function updateCountdown() {
  const el = document.getElementById('cdNum');
  if (!el) return;
  const end = new Date();
  end.setDate(end.getDate() + 14);
  end.setHours(23, 59, 59, 0);
  const diff = end - new Date();
  if (diff <= 0) { el.textContent = '00d 00h 00m'; return; }
  const d = Math.floor(diff / 86400000);
  const h = Math.floor((diff % 86400000) / 3600000);
  const m = Math.floor((diff % 3600000) / 60000);
  el.textContent = `${String(d).padStart(2,'0')}d ${String(h).padStart(2,'0')}h ${String(m).padStart(2,'0')}m`;
}
setInterval(updateCountdown, 30000);
updateCountdown();

// Music icon inline
const mIcon = document.getElementById('musicIcon');
if (mIcon) mIcon.innerHTML = `<svg viewBox="0 0 20 20" width="22" height="22" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"><path d="M8 15V5l9-2v10"/><circle cx="6" cy="15" r="2"/><circle cx="15" cy="13" r="2"/></svg>`;

// Swap the old notch animation for the image rotator
window.updateHeroNotch = function(){};
startHeroRotator();

// Image fade transition
(function(){
  const img = document.getElementById('heroShot');
  if (img) { img.style.transition = 'opacity .3s ease'; }
})();
