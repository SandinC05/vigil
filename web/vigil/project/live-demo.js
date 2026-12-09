// ============ LIVE NOTCH DEMO ============
// Recreates screenshots as live HTML. Cycles through states. Supports i18n.

(function () {

// ---------- i18n dictionary for demos ----------
const DEMO_I18N = {
  en: {
    total: 'Full', agentCount: '3 agents',
    permTitle: 'Permission request', bash: 'Bash',
    deny: 'Deny', allow: 'Allow',
    deployLabel: 'Deploy',
    deployQ: 'Which environment should we deploy to?',
    opt1: 'Production', opt1d: 'Live customer traffic',
    opt2: 'Staging',    opt2d: 'Pre-production validation',
    opt3: 'Local only', opt3d: 'Stay on this machine',
    completed: 'Completed',
    awake: 'Keep awake', awakeFor: 'For',
    off: 'Off', whileRunning: 'While running',
    plus15: '+15 min after finish', plus30: '+30 min after finish',
    plus1h: '+1 hour after finish', plus2h: '+2 hours after finish',
    untilStopped: 'Until I stop it',
    sceneAgents: 'Live agents', sceneMusic: 'Music in the notch',
    sceneAwake: 'Keep awake picker',
    scenePerm: 'Permission request', sceneDeploy: 'Pick environment',
    sceneDone: 'Completed',
    menuFile: 'File', menuEdit: 'Edit', menuView: 'View',
    menuGo: 'Go', menuWin: 'Window', menuHelp: 'Help',
    menuShell: 'Shell', menuHistory: 'History', menuFav: 'Favorites',
    menuProfile: 'Profile', menuTab: 'Tab',
    weekday: 'Fri', month: 'Apr', dayPm: 'PM',
    weekShort: ['S','M','T','W','T','F','S'], monthHead: 'APRIL',
    city: 'Queretaro', wxCond: 'Partly cloudy',
    wxMinmax: 'High: 30° Low: 14°',
    today: 'Today', tomorrow: 'Tomorrow',
  },
  es: {
    total: 'Completa', agentCount: '3 agentes',
    permTitle: 'Solicitud de permiso', bash: 'Bash',
    deny: 'Denegar', allow: 'Permitir',
    deployLabel: 'Deploy',
    deployQ: '¿En qué entorno desplegamos?',
    opt1: 'Producción', opt1d: 'Tráfico real de clientes',
    opt2: 'Staging',    opt2d: 'Validación pre-producción',
    opt3: 'Solo local', opt3d: 'Quedarse en esta máquina',
    completed: 'Completado',
    awake: 'Mantener despierto', awakeFor: 'Para',
    off: 'Apagado', whileRunning: 'Mientras se ejecuta',
    plus15: '+15 min tras terminar', plus30: '+30 min tras terminar',
    plus1h: '+1 hora tras terminar', plus2h: '+2 horas tras terminar',
    untilStopped: 'Hasta que yo lo detenga',
    sceneAgents: 'Agentes en vivo', sceneMusic: 'Música en la notch',
    sceneAwake: 'Selector mantener despierto',
    scenePerm: 'Solicitud de permiso', sceneDeploy: 'Elegir entorno',
    sceneDone: 'Completado',
    menuFile: 'Archivo', menuEdit: 'Edición', menuView: 'Visualización',
    menuGo: 'Ir', menuWin: 'Ventana', menuHelp: 'Ayuda',
    menuShell: 'Shell', menuHistory: 'Historial', menuFav: 'Favoritos',
    menuProfile: 'Perfiles', menuTab: 'Pestaña',
    weekday: 'Vie', month: 'abr', dayPm: 'p.m.',
    weekShort: ['D','L','M','M','J','V','S'], monthHead: 'ABRIL',
    city: 'Querétaro', wxCond: 'Parcialmente nublado',
    wxMinmax: 'Máx.: 30° Mín.: 14°',
    today: 'Hoy', tomorrow: 'Mañana',
  },
  pt: {
    total: 'Completa', agentCount: '3 agentes',
    permTitle: 'Pedido de permissão', bash: 'Bash',
    deny: 'Negar', allow: 'Permitir',
    deployLabel: 'Deploy',
    deployQ: 'Em qual ambiente fazemos deploy?',
    opt1: 'Produção', opt1d: 'Tráfego real de clientes',
    opt2: 'Staging', opt2d: 'Validação pré-produção',
    opt3: 'Só local', opt3d: 'Ficar nesta máquina',
    completed: 'Concluído',
    awake: 'Manter acordado', awakeFor: 'Para',
    off: 'Desligado', whileRunning: 'Enquanto roda',
    plus15: '+15 min após terminar', plus30: '+30 min após terminar',
    plus1h: '+1 hora após terminar', plus2h: '+2 horas após terminar',
    untilStopped: 'Até eu parar',
    sceneAgents: 'Agentes ao vivo', sceneMusic: 'Música no notch',
    sceneAwake: 'Seletor manter acordado',
    scenePerm: 'Pedido de permissão', sceneDeploy: 'Escolher ambiente',
    sceneDone: 'Concluído',
    menuFile: 'Arquivo', menuEdit: 'Editar', menuView: 'Visualizar',
    menuGo: 'Ir', menuWin: 'Janela', menuHelp: 'Ajuda',
    menuShell: 'Shell', menuHistory: 'Histórico', menuFav: 'Favoritos',
    menuProfile: 'Perfil', menuTab: 'Aba',
    weekday: 'Sex', month: 'abr', dayPm: 'PM',
    weekShort: ['D','S','T','Q','Q','S','S'], monthHead: 'ABRIL',
    city: 'Querétaro', wxCond: 'Parcialmente nublado',
    wxMinmax: 'Máx.: 30° Mín.: 14°',
    today: 'Hoje', tomorrow: 'Amanhã',
  },
  fr: {
    total: 'Complet', agentCount: '3 agents',
    permTitle: 'Demande de permission', bash: 'Bash',
    deny: 'Refuser', allow: 'Autoriser',
    deployLabel: 'Déployer',
    deployQ: 'Vers quel environnement déployer ?',
    opt1: 'Production', opt1d: 'Trafic client en direct',
    opt2: 'Staging', opt2d: 'Validation pré-production',
    opt3: 'Local uniquement', opt3d: 'Rester sur cette machine',
    completed: 'Terminé',
    awake: 'Garder éveillé', awakeFor: 'Pour',
    off: 'Désactivé', whileRunning: 'Pendant l\u2019exécution',
    plus15: '+15 min après la fin', plus30: '+30 min après la fin',
    plus1h: '+1 heure après la fin', plus2h: '+2 heures après la fin',
    untilStopped: 'Jusqu\u2019à ce que j\u2019arrête',
    sceneAgents: 'Agents en direct', sceneMusic: 'Musique dans le notch',
    sceneAwake: 'Sélecteur garder éveillé',
    scenePerm: 'Demande de permission', sceneDeploy: 'Choisir l\u2019environnement',
    sceneDone: 'Terminé',
    menuFile: 'Fichier', menuEdit: 'Édition', menuView: 'Affichage',
    menuGo: 'Aller', menuWin: 'Fenêtre', menuHelp: 'Aide',
    menuShell: 'Shell', menuHistory: 'Historique', menuFav: 'Favoris',
    menuProfile: 'Profil', menuTab: 'Onglet',
    weekday: 'Ven', month: 'avr', dayPm: 'PM',
    weekShort: ['D','L','M','M','J','V','S'], monthHead: 'AVRIL',
    city: 'Paris', wxCond: 'Partiellement nuageux',
    wxMinmax: 'Max. : 30° Min. : 14°',
    today: 'Aujourd\u2019hui', tomorrow: 'Demain',
  },
  de: {
    total: 'Voll', agentCount: '3 Agenten',
    permTitle: 'Berechtigungsanfrage', bash: 'Bash',
    deny: 'Ablehnen', allow: 'Erlauben',
    deployLabel: 'Deploy',
    deployQ: 'In welche Umgebung deployen?',
    opt1: 'Produktion', opt1d: 'Echter Kundenverkehr',
    opt2: 'Staging', opt2d: 'Pre-Production Validierung',
    opt3: 'Nur lokal', opt3d: 'Auf diesem Gerät bleiben',
    completed: 'Fertig',
    awake: 'Wach halten', awakeFor: 'Für',
    off: 'Aus', whileRunning: 'Während der Ausführung',
    plus15: '+15 Min nach Ende', plus30: '+30 Min nach Ende',
    plus1h: '+1 Std nach Ende', plus2h: '+2 Std nach Ende',
    untilStopped: 'Bis ich stoppe',
    sceneAgents: 'Live-Agenten', sceneMusic: 'Musik im Notch',
    sceneAwake: 'Wach-halten-Auswahl',
    scenePerm: 'Berechtigungsanfrage', sceneDeploy: 'Umgebung wählen',
    sceneDone: 'Fertig',
    menuFile: 'Datei', menuEdit: 'Bearbeiten', menuView: 'Darstellung',
    menuGo: 'Gehe zu', menuWin: 'Fenster', menuHelp: 'Hilfe',
    menuShell: 'Shell', menuHistory: 'Verlauf', menuFav: 'Favoriten',
    menuProfile: 'Profil', menuTab: 'Tab',
    weekday: 'Fr', month: 'Apr', dayPm: '',
    weekShort: ['S','M','D','M','D','F','S'], monthHead: 'APRIL',
    city: 'Berlin', wxCond: 'Teilweise bewölkt',
    wxMinmax: 'Max.: 30° Min.: 14°',
    today: 'Heute', tomorrow: 'Morgen',
  },
  ja: {
    total: 'フル', agentCount: '3エージェント',
    permTitle: '権限リクエスト', bash: 'Bash',
    deny: '拒否', allow: '許可',
    deployLabel: 'デプロイ',
    deployQ: 'どの環境にデプロイしますか？',
    opt1: '本番', opt1d: '顧客トラフィック',
    opt2: 'ステージング', opt2d: '本番前検証',
    opt3: 'ローカルのみ', opt3d: 'このマシンに留まる',
    completed: '完了',
    awake: 'スリープ防止', awakeFor: '対象',
    off: 'オフ', whileRunning: '実行中のみ',
    plus15: '終了後 +15分', plus30: '終了後 +30分',
    plus1h: '終了後 +1時間', plus2h: '終了後 +2時間',
    untilStopped: '手動停止まで',
    sceneAgents: 'ライブエージェント', sceneMusic: 'ノッチで音楽',
    sceneAwake: 'スリープ防止ピッカー',
    scenePerm: '権限リクエスト', sceneDeploy: '環境を選択',
    sceneDone: '完了',
    menuFile: 'ファイル', menuEdit: '編集', menuView: '表示',
    menuGo: '移動', menuWin: 'ウインドウ', menuHelp: 'ヘルプ',
    menuShell: 'シェル', menuHistory: '履歴', menuFav: 'お気に入り',
    menuProfile: 'プロフィール', menuTab: 'タブ',
    weekday: '金', month: '4月', dayPm: '',
    weekShort: ['日','月','火','水','木','金','土'], monthHead: '4月',
    city: '東京', wxCond: '晴れ時々くもり',
    wxMinmax: '最高: 30° 最低: 14°',
    today: '今日', tomorrow: '明日',
  },
  zh: {
    total: '完整', agentCount: '3 个智能体',
    permTitle: '权限请求', bash: 'Bash',
    deny: '拒绝', allow: '允许',
    deployLabel: '部署',
    deployQ: '部署到哪个环境？',
    opt1: '生产', opt1d: '实时客户流量',
    opt2: '预发布', opt2d: '生产前验证',
    opt3: '仅本地', opt3d: '留在本机',
    completed: '已完成',
    awake: '保持唤醒', awakeFor: '对象',
    off: '关闭', whileRunning: '运行期间',
    plus15: '完成后 +15 分钟', plus30: '完成后 +30 分钟',
    plus1h: '完成后 +1 小时', plus2h: '完成后 +2 小时',
    untilStopped: '直到我停止',
    sceneAgents: '实时智能体', sceneMusic: '刘海中的音乐',
    sceneAwake: '保持唤醒选择器',
    scenePerm: '权限请求', sceneDeploy: '选择环境',
    sceneDone: '已完成',
    menuFile: '文件', menuEdit: '编辑', menuView: '视图',
    menuGo: '前往', menuWin: '窗口', menuHelp: '帮助',
    menuShell: 'Shell', menuHistory: '历史', menuFav: '收藏',
    menuProfile: '配置', menuTab: '标签页',
    weekday: '周五', month: '4月', dayPm: '',
    weekShort: ['日','一','二','三','四','五','六'], monthHead: '四月',
    city: '北京', wxCond: '局部多云',
    wxMinmax: '最高: 30° 最低: 14°',
    today: '今天', tomorrow: '明天',
  },
};

const getLang = () => 'en';
const t = (key) => DEMO_I18N[getLang()][key] || DEMO_I18N.en[key] || key;

// ---------- Small helpers ----------
const h = (tag, attrs = {}, ...kids) => {
  const el = document.createElement(tag);
  for (const k in attrs || {}) {
    if (k === 'class') el.className = attrs[k];
    else if (k === 'style') el.setAttribute('style', attrs[k]);
    else if (k.startsWith('on')) el.addEventListener(k.slice(2).toLowerCase(), attrs[k]);
    else el.setAttribute(k, attrs[k]);
  }
  for (const kid of kids) {
    if (kid == null || kid === false) continue;
    el.appendChild(typeof kid === 'string' ? document.createTextNode(kid) : kid);
  }
  return el;
};

function raw(html) {
  const tmp = document.createElement('div');
  tmp.innerHTML = html;
  const frag = document.createDocumentFragment();
  while (tmp.firstChild) frag.appendChild(tmp.firstChild);
  return frag;
}

// ---------- Invader ----------
const invader = (color = '#FF8A4A') => {
  const svg = `<svg viewBox="0 0 11 8" xmlns="http://www.w3.org/2000/svg" shape-rendering="crispEdges" width="100%" height="100%">
    <g fill="${color}">
      <rect x="2" y="0" width="1" height="1"/><rect x="8" y="0" width="1" height="1"/>
      <rect x="3" y="1" width="1" height="1"/><rect x="7" y="1" width="1" height="1"/>
      <rect x="2" y="2" width="7" height="1"/>
      <rect x="1" y="3" width="2" height="1"/><rect x="4" y="3" width="3" height="1"/><rect x="8" y="3" width="2" height="1"/>
      <rect x="0" y="4" width="11" height="1"/>
      <rect x="0" y="5" width="1" height="1"/><rect x="2" y="5" width="7" height="1"/><rect x="10" y="5" width="1" height="1"/>
      <rect x="0" y="6" width="1" height="1"/><rect x="2" y="6" width="1" height="1"/><rect x="8" y="6" width="1" height="1"/><rect x="10" y="6" width="1" height="1"/>
      <rect x="3" y="7" width="2" height="1"/><rect x="6" y="7" width="2" height="1"/>
    </g>
  </svg>`;
  const wrap = document.createElement('span');
  wrap.className = 'v-inv';
  wrap.innerHTML = svg;
  return wrap;
};

// ---------- Desktop ----------
function buildDesktop(variant) {
  const menus = {
    Finder:   [t('menuFile'), t('menuEdit'), t('menuView'), t('menuGo'), t('menuWin'), t('menuHelp')],
    Terminal: [t('menuShell'), t('menuEdit'), t('menuView'), t('menuWin'), t('menuHelp')],
    Chrome:   [t('menuFile'), t('menuEdit'), t('menuView'), t('menuHistory'), t('menuFav'), t('menuProfile'), t('menuTab'), t('menuWin'), t('menuHelp')],
  };
  const items = menus[variant.app] || menus.Finder;

  const menuLeft = h('div', { class: 'v-sim-menu' },
    h('span', { style: 'font-size:13px' }, '\uF8FF'),
    h('span', { class: 'app' }, variant.app),
    ...items.map(x => h('span', { class: 'sep' }, x))
  );

  const pm = t('dayPm') ? ' ' + t('dayPm') : '';
  const menuRight = h('div', { class: 'v-sim-menu-right' },
    h('span', { class: 'v-sim-ico' }, '☀'),
    h('span', { class: 'v-sim-ico' }, '〰'),
    h('span', { class: 'v-sim-ico' }, '▶'),
    h('span', { class: 'v-sim-ico' }, '🔋'),
    h('span', { class: 'v-sim-ico' }, '📶'),
    h('span', { class: 'v-sim-ico' }, '🔍'),
    h('span', null, `${t('weekday')} 17 ${t('month')}  ${variant.time || '9:58'}${pm}`)
  );

  const weekShort = t('weekShort');
  const widgets = h('div', { class: 'v-widgets' },
    h('div', { class: 'v-widget v-widget-cal' },
      h('div', { class: 'v-cal-head' }, t('monthHead')),
      h('div', { class: 'v-cal-grid' },
        ...weekShort.map(d => h('span', { class: 'v-cal-dow' }, d)),
        ...Array.from({length: 30}, (_, i) => {
          const day = i + 1;
          const isToday = day === 17;
          return h('span', { class: 'v-cal-day' + (isToday ? ' today' : '') }, String(day));
        })
      )
    ),
    h('div', { class: 'v-widget v-widget-wx' },
      h('div', { class: 'v-wx-city' }, t('city')),
      h('div', { class: 'v-wx-temp' }, '19°'),
      h('div', { class: 'v-wx-cond' }, h('span', null, '☁'), h('span', null, t('wxCond'))),
      h('div', { class: 'v-wx-minmax' }, t('wxMinmax'))
    ),
    h('div', { class: 'v-widget v-widget-clocks' },
      ...[
        { city: 'Lima', note: t('today'), tz: '+1 h', hr: 8 },
        { city: 'Barcelona', note: t('tomorrow'), tz: '+8 h', hr: 3 },
        { city: 'Caracas', note: t('today'), tz: '+2 h', hr: 9 },
        { city: 'Tokio', note: t('tomorrow'), tz: '+15 h', hr: 1 },
      ].map(c => h('div', { class: 'v-clock' },
        makeClockFace(c.hr),
        h('div', { class: 'v-clock-city' }, c.city),
        h('div', { class: 'v-clock-note' }, c.note),
        h('div', { class: 'v-clock-tz' }, c.tz)
      ))
    )
  );

  return { menuLeft, menuRight, widgets };
}

function makeClockFace(hour) {
  const face = document.createElement('div');
  face.className = 'v-clock-face';
  face.innerHTML = `
    <svg viewBox="0 0 40 40" width="100%" height="100%">
      <circle cx="20" cy="20" r="18" fill="rgba(255,255,255,0.06)" stroke="rgba(255,255,255,0.15)" stroke-width="1"/>
      ${Array.from({length:12}, (_,i)=>{
        const a = (i/12) * Math.PI * 2 - Math.PI/2;
        const x1 = 20 + Math.cos(a)*14, y1 = 20 + Math.sin(a)*14;
        const x2 = 20 + Math.cos(a)*16.5, y2 = 20 + Math.sin(a)*16.5;
        return `<line x1="${x1}" y1="${y1}" x2="${x2}" y2="${y2}" stroke="rgba(255,255,255,0.5)" stroke-width="0.8"/>`;
      }).join('')}
      ${(()=>{
        const ha = ((hour % 12) / 12) * Math.PI * 2 - Math.PI/2;
        const hx = 20 + Math.cos(ha)*8, hy = 20 + Math.sin(ha)*8;
        return `<line x1="20" y1="20" x2="${hx}" y2="${hy}" stroke="white" stroke-width="1.5" stroke-linecap="round"/>`;
      })()}
      <line x1="20" y1="20" x2="20" y2="7" stroke="white" stroke-width="1" stroke-linecap="round"/>
      <circle cx="20" cy="20" r="1.2" fill="white"/>
    </svg>
  `;
  return face;
}

// ---------- Notch renderers ----------
function stateAgents(opts = {}) {
  const { withMusic = false, highlightFirst = false } = opts;
  const items = [
    { name: 'project-1', age: '11d', actions: highlightFirst },
    { name: 'project-2', age: '4h'  },
    { name: 'project-3', age: '1d'  },
  ];
  const head = h('div', { class: 'v-head' },
    h('span', { style: 'font-weight:600;font-size:13px' }, 'Vigil'),
    h('span', { class: 'v-dot green' }),
    h('span', { style: 'font-size:11px;color:#C8CAD4' }, t('total')),
    h('span', { class: 'v-spacer' }),
    h('span', { class: 'v-count' }, t('agentCount')),
    h('span', { class: 'v-gear' },
      raw(`<svg viewBox="0 0 20 20" width="12" height="12" fill="none" stroke="currentColor" stroke-width="1.5"><circle cx="10" cy="10" r="3"/><path d="M10 2v3M10 15v3M2 10h3M15 10h3M4.2 4.2l2.1 2.1M13.7 13.7l2.1 2.1M4.2 15.8l2.1-2.1M13.7 6.3l2.1-2.1"/></svg>`)
    )
  );
  const list = h('div', { class: 'v-agents' },
    ...items.map((it, i) => {
      const row = h('div', { class: 'v-agent' + (it.actions ? ' hovered' : '') },
        invader('#FF8A4A'),
        h('span', { class: 'v-name' }, it.name),
        it.actions ? h('span', { class: 'v-hover-actions' },
          raw(`<svg viewBox="0 0 20 20" fill="currentColor" width="12" height="12"><path d="M10 3c-1 0-2 .4-2.7 1.2L6 5.5V5a1 1 0 00-2 0v3a1 1 0 001 1h3a1 1 0 000-2h-.6l1.3-1.3A2 2 0 0110 5a3 3 0 013 3 3 3 0 01-3 3 3 3 0 01-2.8-2 1 1 0 00-1.9.6A5 5 0 0010 13a5 5 0 005-5 5 5 0 00-5-5z"/></svg>`),
          raw(`<svg viewBox="0 0 20 20" fill="currentColor" width="12" height="12"><path d="M14.7 3.3a1 1 0 011.4 0l.6.6a1 1 0 010 1.4l-1 1-2-2 1-1zm-2 2L4 14v2h2l8.7-8.7-2-2z"/></svg>`),
        ) : null,
        h('span', { class: 'v-agent-tag' }, 'Claude Code'),
        h('span', { class: 'v-age' }, it.age)
      );
      return row;
    })
  );
  const music = withMusic ? h('div', { class: 'v-music' },
    h('div', { class: 'v-music-art' }),
    h('div', { class: 'v-music-info' },
      h('div', { class: 'v-music-title' }, 'I Wish (Volterix Remix)'),
      h('div', { class: 'v-music-artist' }, 'Krys Talk')
    ),
    h('div', { class: 'v-music-ctrl' },
      h('button', null, raw(`<svg viewBox="0 0 20 20" fill="currentColor"><path d="M5 4h1.5v12H5zM8 10l8 6V4z"/></svg>`)),
      h('button', null, raw(`<svg viewBox="0 0 20 20" fill="currentColor"><rect x="5" y="4" width="3" height="12" rx="0.5"/><rect x="12" y="4" width="3" height="12" rx="0.5"/></svg>`)),
      h('button', null, raw(`<svg viewBox="0 0 20 20" fill="currentColor"><path d="M13.5 4H15v12h-1.5zM12 10L4 4v12z"/></svg>`)),
    )
  ) : null;

  return { size: 'wide', children: [head, list, music].filter(Boolean) };
}

function statePermission() {
  const head = h('div', { class: 'v-head' },
    h('span', { class: 'v-dot' }),
    h('span', { class: 'v-title' }, t('permTitle'))
  );
  const chips = h('div', { class: 'v-chips' },
    h('span', { class: 'v-chip claude' },
      raw(`<svg viewBox="0 0 20 20" fill="currentColor"><path d="M10 2l3 6 6 1-4.5 4 1 6-5.5-3-5.5 3 1-6L1 9l6-1z"/></svg>`),
      'Claude'),
    h('span', { class: 'v-chip vigil' },
      raw(`<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="2"><path d="M10 2L3 5v5c0 4 3 7 7 8 4-1 7-4 7-8V5l-7-3z"/></svg>`),
      'Vigil'),
    h('span', { class: 'v-chip' },
      raw(`<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.5"><rect x="2.5" y="4" width="15" height="12" rx="2"/><path d="M6 8l3 2-3 2M10 12h4"/></svg>`),
      'Terminal'),
  );
  const codeHead = h('div', { class: 'v-code-header' },
    raw(`<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.5"><rect x="2.5" y="4" width="15" height="12" rx="2"/><path d="M6 8l3 2-3 2M10 12h4"/></svg>`),
    h('span', null, t('bash'))
  );
  const code = h('div', { class: 'v-code' }, raw(
`cat > /tmp/vigil-cap-1.json <<'EOF'
<span class="json-punct">{</span>
  <span class="json-key">"tool_name"</span>: <span class="json-str">"AskUserQuestion"</span>,
  <span class="json-key">"tool_input"</span>: <span class="json-punct">{</span>
    <span class="json-key">"questions"</span>: <span class="json-punct">[</span>
      <span class="json-punct">{</span>`
  ));
  const actions = h('div', { class: 'v-actions' },
    h('button', { class: 'v-btn v-btn-deny' },
      h('span', null, t('deny')),
      h('span', { class: 'v-kbd' }, '⌘N')),
    h('button', { class: 'v-btn v-btn-allow' },
      h('span', null, t('allow')),
      h('span', { class: 'v-kbd' }, '⌘Y'))
  );
  return { size: 'wide', children: [head, chips, codeHead, code, actions] };
}

function stateDeploy() {
  const qhead = h('div', { class: 'v-qhead' },
    raw(`<svg viewBox="0 0 20 20" fill="currentColor"><path d="M3 5a2 2 0 012-2h10a2 2 0 012 2v7a2 2 0 01-2 2h-4l-3 3v-3H5a2 2 0 01-2-2V5z"/></svg>`),
    h('span', { class: 'label' }, t('deployLabel'))
  );
  const title = h('div', { class: 'v-qtitle' }, t('deployQ'));
  const opts = [
    { key: '⌘1', name: t('opt1'), desc: t('opt1d') },
    { key: '⌘2', name: t('opt2'), desc: t('opt2d') },
    { key: '⌘3', name: t('opt3'), desc: t('opt3d') },
  ];
  const list = h('div', { class: 'v-qopts' },
    ...opts.map((o) => h('div', { class: 'v-qopt' },
      h('span', { class: 'v-qkbd' }, o.key),
      h('div', { class: 'v-qinfo' },
        h('div', { class: 'v-qname' }, o.name),
        h('div', { class: 'v-qdesc' }, o.desc)
      )
    ))
  );
  return { size: 'wide', children: [qhead, title, list] };
}

function stateKeepAwake() {
  const head = h('div', { class: 'v-awake-head' },
    h('span', { class: 'v-awake-cup' },
      raw(`<svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M17 8h1a4 4 0 010 8h-1"/><path d="M3 8h14v9a4 4 0 01-4 4H7a4 4 0 01-4-4V8z"/><line x1="6" y1="2" x2="6" y2="4"/><line x1="10" y1="2" x2="10" y2="4"/><line x1="14" y1="2" x2="14" y2="4"/></svg>`)
    ),
    h('span', { class: 'v-awake-title' }, t('awake')),
    h('span', { class: 'v-spacer' }),
    h('span', { class: 'v-awake-close' }, '×')
  );
  const forRow = h('div', { class: 'v-awake-for' }, t('awakeFor') + ' project-2');
  const opts = [
    { label: t('off'), selected: true },
    { label: t('whileRunning') },
    { label: t('plus15') },
    { label: t('plus30') },
    { label: t('plus1h') },
    { label: t('plus2h') },
    { label: t('untilStopped') },
  ];
  const list = h('div', { class: 'v-awake-opts' },
    ...opts.map(o => h('div', { class: 'v-awake-opt' + (o.selected ? ' sel' : '') },
      h('span', { class: 'v-awake-radio' }),
      h('span', { class: 'v-awake-label' }, o.label)
    ))
  );
  return { size: 'wide', children: [head, forRow, list] };
}

function stateCompleted() {
  const body = h('div', { class: 'v-toast' },
    raw(`<svg class="v-check" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"><polyline points="4 10 8 14 16 6"/></svg>`),
    h('span', { class: 'v-toast-app' }, 'Vigil'),
    h('span', { class: 'v-toast-msg' }, t('completed'))
  );
  return { size: 'pill', children: [body] };
}

// ---------- Scene builder ----------
function renderScene(target, opts = {}) {
  const { variant = { app: 'Finder', time: '9:58' }, state = 'agents' } = opts;
  target.innerHTML = '';
  const sim = h('div', { class: 'v-sim' });
  sim.appendChild(h('div', { class: 'v-curve' }));
  const desk = buildDesktop(variant);
  sim.appendChild(desk.menuLeft);
  sim.appendChild(desk.menuRight);
  sim.appendChild(desk.widgets);
  const holder = h('div', { class: 'v-sim-notch-holder' });
  const notch = h('div', { class: 'v-notch' });
  const stateFn =
    state === 'agents'        ? stateAgents() :
    state === 'agents-hover'  ? stateAgents({ highlightFirst: true }) :
    state === 'agents+music'  ? stateAgents({ withMusic: true }) :
    state === 'permission'    ? statePermission() :
    state === 'deploy'        ? stateDeploy() :
    state === 'keepawake'     ? stateKeepAwake() :
    state === 'completed'     ? stateCompleted() :
    stateAgents();
  notch.classList.add('v-notch-' + stateFn.size);
  const inner = h('div', { class: 'v-notch-inner' }, ...stateFn.children);
  notch.appendChild(inner);
  holder.appendChild(notch);
  sim.appendChild(holder);
  target.appendChild(sim);
}

window.VigilLiveDemo = { renderScene, DEMO_I18N };

// ---------- Hero cycle ----------
const heroEl = document.getElementById('heroDemo');
let heroInterval = null, heroIdx = 0;

const HERO_CYCLE = [
  { variant: { app: 'Finder', time: '9:58' },    state: 'agents',       labelKey: 'sceneAgents' },
  { variant: { app: 'Finder', time: '10:19' },   state: 'agents-hover', labelKey: 'sceneAgents' },
  { variant: { app: 'Chrome', time: '10:20' },   state: 'keepawake',    labelKey: 'sceneAwake'  },
  { variant: { app: 'Finder', time: '10:01' },   state: 'agents+music', labelKey: 'sceneMusic'  },
  { variant: { app: 'Terminal', time: '10:02' }, state: 'permission',   labelKey: 'scenePerm'   },
  { variant: { app: 'Chrome', time: '10:03' },   state: 'deploy',       labelKey: 'sceneDeploy' },
  { variant: { app: 'Chrome', time: '10:03' },   state: 'completed',    labelKey: 'sceneDone'   },
];

function renderHero() {
  if (!heroEl) return;
  const step = HERO_CYCLE[heroIdx];
  let scene = heroEl.querySelector('.v-scene');
  if (!scene) {
    heroEl.innerHTML = '';
    scene = document.createElement('div');
    scene.className = 'v-scene';
    heroEl.appendChild(scene);
    const label = document.createElement('div');
    label.className = 'hero-demo-label';
    label.id = 'heroDemoLabel';
    heroEl.appendChild(label);
  }
  renderScene(scene, step);
  const label = document.getElementById('heroDemoLabel');
  if (label) label.textContent = '● ' + t(step.labelKey) + '  ·  ' + (heroIdx+1) + '/' + HERO_CYCLE.length;
}

function startHeroCycle() {
  if (heroInterval) clearInterval(heroInterval);
  renderHero();
  heroInterval = setInterval(() => {
    heroIdx = (heroIdx + 1) % HERO_CYCLE.length;
    renderHero();
  }, 3000);
}

// Story visuals
function renderStories() {
  const s1 = document.getElementById('storyPerm');
  if (s1) renderScene(s1, { variant: { app: 'Terminal', time: '10:02' }, state: 'permission' });
  const s2 = document.getElementById('storyAnswer');
  if (s2) renderScene(s2, { variant: { app: 'Chrome', time: '10:03' }, state: 'deploy' });
  const s3 = document.getElementById('storyAwake');
  if (s3) renderScene(s3, { variant: { app: 'Chrome', time: '10:20' }, state: 'keepawake' });
}

// React to language changes
window.addEventListener('vigil:langChange', () => {
  heroIdx = 0;
  startHeroCycle();
  renderStories();
});

// Kick off
startHeroCycle();
renderStories();

})();
