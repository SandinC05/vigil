import Foundation

/// Translation key catalog + per-language dictionaries.
///
/// Every user-visible string in Vigil's UI should route through one
/// of these keys via `LocalizationService.shared.t(.key)`. Developer-
/// facing strings (NSLog messages, hook protocol names, feedback
/// emitted to the LLM like `"User selected: X"`) stay in English.
///
/// Translations are hand-curated machine translations — good enough
/// to ship a v1 but worth a native-speaker pass before marketing a
/// release in any given market. Untranslated keys fall back to the
/// English string automatically.
enum L: String {
    // MARK: Common
    case common_cancel
    case common_close
    case common_quit

    // MARK: Mode names
    case mode_off_short
    case mode_guard_short
    case mode_full_short
    case mode_off_summary
    case mode_guard_summary
    case mode_full_summary

    // MARK: Notch header & empty state
    case notch_brand
    case notch_idle
    case notch_agentsSingular    // "1 agent"
    case notch_agentsPlural      // "%@ agents"
    case notch_noAgents_title
    case notch_noAgents_body
    case notch_settings_tooltip

    // MARK: Toasts
    case toast_completed
    case toast_approved
    case toast_denied

    // MARK: Permission prompt
    case permission_title
    case permission_queued        // "%@ queued"
    case permission_allow
    case permission_deny

    // MARK: Question prompt
    case question_defaultHeader   // "Claude asks"
    case question_queued          // "%@ queued"

    // MARK: Keep awake picker
    case keepAwake_title
    case keepAwake_for            // "For %@"
    case keepAwake_off
    case keepAwake_whileRunning
    case keepAwake_plus15
    case keepAwake_plus30
    case keepAwake_plus60
    case keepAwake_plus120
    case keepAwake_untilStopped
    case keepAwake_tooltip_off    // "Keep Mac awake…"
    case keepAwake_tooltip_on     // "Keep Mac awake: %@"

    // MARK: Agent row
    case agent_rename_tooltip

    // MARK: Settings
    case settings_title
    case settings_general
    case settings_launchAtLogin
    case settings_approveInSettings
    case settings_defaultMode
    case settings_muteSounds
    case settings_showNowPlaying
    case settings_language
    case settings_featuresSection
    case settings_interceptQuestions
    case settings_interceptQuestions_footer
    case settings_interceptPermissions
    case settings_interceptPermissions_footer
    case settings_showCompletionToast
    case settings_questionTimeout
    case settings_questionTimeout_footer
    case settings_hooksSection
    case settings_reinstallHooks
    case settings_resetOnboarding
    case settings_hooksFooter
    case settings_about
    case settings_version
    case settings_quit
    case settings_hooks_installed
    case settings_hooks_notFound
    case settings_hooks_error     // "Error: %@"

    // MARK: Onboarding
    case onboarding_welcome_title
    case onboarding_welcome_tagline
    case onboarding_bullet_detects
    case onboarding_bullet_modes
    case onboarding_bullet_hook
    case onboarding_welcome_cta
    case onboarding_installing_title
    case onboarding_installing_body
    case onboarding_installed_title
    case onboarding_installed_body
    case onboarding_finish
    case onboarding_failed_title
    case onboarding_retry
    case onboarding_skip
    case onboarding_continue
    case onboarding_back
    case onboarding_language_title
    case onboarding_language_subtitle
    case onboarding_mode_title
    case onboarding_mode_subtitle
    case onboarding_mode_recommended
    case onboarding_mode_footer
    case onboarding_autostart_title
    case onboarding_autostart_body
    case onboarding_autostart_toggle
    case onboarding_install_title
    case onboarding_install_body
    case onboarding_install_cta

    // MARK: Updates
    case settings_updates_section
    case settings_updates_check
    case settings_updates_checking
    case settings_updates_upToDate
    case settings_updates_available
    case settings_updates_download
    case settings_updates_lastChecked
    case settings_updates_error

    // MARK: GUARD banner (system notification)
    case guard_banner_title

    /// Big table of translations. Missing keys fall back to English
    /// via `LocalizationService.t`. Order matches the enum above.
    static let translations: [L: [Language: String]] = [

        // MARK: Common
        .common_cancel: [
            .en: "Cancel",
            .es: "Cancelar",
            .ptBR: "Cancelar",
            .fr: "Annuler",
            .de: "Abbrechen",
            .ja: "キャンセル",
            .zhHans: "取消",
        ],
        .common_close: [
            .en: "Close",
            .es: "Cerrar",
            .ptBR: "Fechar",
            .fr: "Fermer",
            .de: "Schließen",
            .ja: "閉じる",
            .zhHans: "关闭",
        ],
        .common_quit: [
            .en: "Quit Vigil",
            .es: "Salir de Vigil",
            .ptBR: "Sair do Vigil",
            .fr: "Quitter Vigil",
            .de: "Vigil beenden",
            .ja: "Vigil を終了",
            .zhHans: "退出 Vigil",
        ],

        // MARK: Modes
        .mode_off_short: [
            .en: "Off",
            .es: "Apagado",
            .ptBR: "Desligado",
            .fr: "Arrêt",
            .de: "Aus",
            .ja: "オフ",
            .zhHans: "关闭",
        ],
        .mode_guard_short: [
            .en: "Guard",
            .es: "Guardia",
            .ptBR: "Guarda",
            .fr: "Garde",
            .de: "Wache",
            .ja: "ガード",
            .zhHans: "守卫",
        ],
        .mode_full_short: [
            .en: "Full",
            .es: "Total",
            .ptBR: "Total",
            .fr: "Complet",
            .de: "Voll",
            .ja: "フル",
            .zhHans: "全开",
        ],
        .mode_off_summary: [
            .en: "Manual approval for everything.",
            .es: "Aprobación manual para todo.",
            .ptBR: "Aprovação manual para tudo.",
            .fr: "Approbation manuelle pour tout.",
            .de: "Manuelle Genehmigung für alles.",
            .ja: "すべて手動で承認。",
            .zhHans: "所有操作需手动批准。",
        ],
        .mode_guard_summary: [
            .en: "Auto-approve except destructive commands.",
            .es: "Aprobación automática salvo comandos destructivos.",
            .ptBR: "Aprovação automática, exceto comandos destrutivos.",
            .fr: "Approbation automatique sauf commandes destructives.",
            .de: "Automatisch genehmigen, außer bei destruktiven Befehlen.",
            .ja: "破壊的なコマンド以外は自動承認。",
            .zhHans: "自动批准，破坏性命令除外。",
        ],
        .mode_full_summary: [
            .en: "Auto-approve absolutely everything.",
            .es: "Aprobar automáticamente absolutamente todo.",
            .ptBR: "Aprovar absolutamente tudo automaticamente.",
            .fr: "Tout approuver automatiquement.",
            .de: "Alles automatisch genehmigen.",
            .ja: "すべてを自動承認。",
            .zhHans: "自动批准所有操作。",
        ],

        // MARK: Notch
        .notch_brand: [
            .en: "Vigil",
            // brand name — same in every language
        ],
        .notch_idle: [
            .en: "idle",
            .es: "inactivo",
            .ptBR: "inativo",
            .fr: "inactif",
            .de: "bereit",
            .ja: "待機中",
            .zhHans: "空闲",
        ],
        .notch_agentsSingular: [
            .en: "%@ agent",
            .es: "%@ agente",
            .ptBR: "%@ agente",
            .fr: "%@ agent",
            .de: "%@ Agent",
            .ja: "%@ エージェント",
            .zhHans: "%@ 个代理",
        ],
        .notch_agentsPlural: [
            .en: "%@ agents",
            .es: "%@ agentes",
            .ptBR: "%@ agentes",
            .fr: "%@ agents",
            .de: "%@ Agenten",
            .ja: "%@ エージェント",
            .zhHans: "%@ 个代理",
        ],
        .notch_noAgents_title: [
            .en: "No agents running",
            .es: "No hay agentes en ejecución",
            .ptBR: "Nenhum agente em execução",
            .fr: "Aucun agent en cours d'exécution",
            .de: "Keine Agenten aktiv",
            .ja: "実行中のエージェントはありません",
            .zhHans: "没有正在运行的代理",
        ],
        .notch_noAgents_body: [
            .en: "Launch Claude Code, Codex, or Gemini and Vigil will pick them up automatically.",
            .es: "Ejecuta Claude Code, Codex o Gemini y Vigil los detectará automáticamente.",
            .ptBR: "Inicie o Claude Code, Codex ou Gemini e o Vigil os detectará automaticamente.",
            .fr: "Lancez Claude Code, Codex ou Gemini et Vigil les détectera automatiquement.",
            .de: "Starten Sie Claude Code, Codex oder Gemini — Vigil erkennt sie automatisch.",
            .ja: "Claude Code、Codex、Gemini を起動すると Vigil が自動的に検出します。",
            .zhHans: "启动 Claude Code、Codex 或 Gemini，Vigil 将自动检测。",
        ],
        .notch_settings_tooltip: [
            .en: "Settings",
            .es: "Configuración",
            .ptBR: "Configurações",
            .fr: "Réglages",
            .de: "Einstellungen",
            .ja: "設定",
            .zhHans: "设置",
        ],

        // MARK: Toasts
        .toast_completed: [
            .en: "Completed",
            .es: "Completado",
            .ptBR: "Concluído",
            .fr: "Terminé",
            .de: "Fertig",
            .ja: "完了",
            .zhHans: "已完成",
        ],
        .toast_approved: [
            .en: "Approved",
            .es: "Aprobado",
            .ptBR: "Aprovado",
            .fr: "Approuvé",
            .de: "Genehmigt",
            .ja: "承認",
            .zhHans: "已批准",
        ],
        .toast_denied: [
            .en: "Denied",
            .es: "Denegado",
            .ptBR: "Negado",
            .fr: "Refusé",
            .de: "Abgelehnt",
            .ja: "拒否",
            .zhHans: "已拒绝",
        ],

        // MARK: Permission
        .permission_title: [
            .en: "Permission Request",
            .es: "Solicitud de permiso",
            .ptBR: "Solicitação de permissão",
            .fr: "Demande d'autorisation",
            .de: "Berechtigungsanfrage",
            .ja: "権限リクエスト",
            .zhHans: "权限请求",
        ],
        .permission_queued: [
            .en: "%@ queued",
            .es: "%@ en cola",
            .ptBR: "%@ na fila",
            .fr: "%@ en file d'attente",
            .de: "%@ in der Warteschlange",
            .ja: "%@ 件待機中",
            .zhHans: "%@ 个待处理",
        ],
        .permission_allow: [
            .en: "Allow",
            .es: "Permitir",
            .ptBR: "Permitir",
            .fr: "Autoriser",
            .de: "Erlauben",
            .ja: "許可",
            .zhHans: "允许",
        ],
        .permission_deny: [
            .en: "Deny",
            .es: "Denegar",
            .ptBR: "Negar",
            .fr: "Refuser",
            .de: "Ablehnen",
            .ja: "拒否",
            .zhHans: "拒绝",
        ],

        // MARK: Question
        .question_defaultHeader: [
            .en: "Claude asks",
            .es: "Claude pregunta",
            .ptBR: "Claude pergunta",
            .fr: "Claude demande",
            .de: "Claude fragt",
            .ja: "Claude からの質問",
            .zhHans: "Claude 提问",
        ],
        .question_queued: [
            .en: "%@ queued",
            .es: "%@ en cola",
            .ptBR: "%@ na fila",
            .fr: "%@ en file d'attente",
            .de: "%@ in der Warteschlange",
            .ja: "%@ 件待機中",
            .zhHans: "%@ 个待处理",
        ],

        // MARK: Keep awake
        .keepAwake_title: [
            .en: "Keep awake",
            .es: "Mantener despierto",
            .ptBR: "Manter acordado",
            .fr: "Garder éveillé",
            .de: "Wach halten",
            .ja: "スリープ防止",
            .zhHans: "保持唤醒",
        ],
        .keepAwake_for: [
            .en: "For %@",
            .es: "Para %@",
            .ptBR: "Para %@",
            .fr: "Pour %@",
            .de: "Für %@",
            .ja: "%@ の場合",
            .zhHans: "用于 %@",
        ],
        .keepAwake_off: [
            .en: "Off",
            .es: "Apagado",
            .ptBR: "Desligado",
            .fr: "Arrêt",
            .de: "Aus",
            .ja: "オフ",
            .zhHans: "关闭",
        ],
        .keepAwake_whileRunning: [
            .en: "While running",
            .es: "Mientras se ejecuta",
            .ptBR: "Enquanto estiver rodando",
            .fr: "Pendant l'exécution",
            .de: "Während der Ausführung",
            .ja: "実行中のみ",
            .zhHans: "运行期间",
        ],
        .keepAwake_plus15: [
            .en: "+15 min after finishing",
            .es: "+15 min tras terminar",
            .ptBR: "+15 min após concluir",
            .fr: "+15 min après la fin",
            .de: "+15 Min. nach Abschluss",
            .ja: "終了後 +15 分",
            .zhHans: "完成后再 15 分钟",
        ],
        .keepAwake_plus30: [
            .en: "+30 min after finishing",
            .es: "+30 min tras terminar",
            .ptBR: "+30 min após concluir",
            .fr: "+30 min après la fin",
            .de: "+30 Min. nach Abschluss",
            .ja: "終了後 +30 分",
            .zhHans: "完成后再 30 分钟",
        ],
        .keepAwake_plus60: [
            .en: "+1 hour after finishing",
            .es: "+1 hora tras terminar",
            .ptBR: "+1 hora após concluir",
            .fr: "+1 heure après la fin",
            .de: "+1 Stunde nach Abschluss",
            .ja: "終了後 +1 時間",
            .zhHans: "完成后再 1 小时",
        ],
        .keepAwake_plus120: [
            .en: "+2 hours after finishing",
            .es: "+2 horas tras terminar",
            .ptBR: "+2 horas após concluir",
            .fr: "+2 heures après la fin",
            .de: "+2 Stunden nach Abschluss",
            .ja: "終了後 +2 時間",
            .zhHans: "完成后再 2 小时",
        ],
        .keepAwake_untilStopped: [
            .en: "Until I stop it",
            .es: "Hasta que yo lo detenga",
            .ptBR: "Até eu parar",
            .fr: "Jusqu'à ce que je l'arrête",
            .de: "Bis ich es stoppe",
            .ja: "手動で停止するまで",
            .zhHans: "直到我手动停止",
        ],
        .keepAwake_tooltip_off: [
            .en: "Keep Mac awake…",
            .es: "Mantener el Mac despierto…",
            .ptBR: "Manter o Mac acordado…",
            .fr: "Garder le Mac éveillé…",
            .de: "Mac wach halten…",
            .ja: "Mac をスリープさせない…",
            .zhHans: "保持 Mac 唤醒…",
        ],
        .keepAwake_tooltip_on: [
            .en: "Keep Mac awake: %@",
            .es: "Manteniendo el Mac despierto: %@",
            .ptBR: "Mantendo o Mac acordado: %@",
            .fr: "Mac éveillé : %@",
            .de: "Mac wach halten: %@",
            .ja: "Mac をスリープさせない: %@",
            .zhHans: "保持 Mac 唤醒:%@",
        ],

        // MARK: Agent row
        .agent_rename_tooltip: [
            .en: "Rename",
            .es: "Renombrar",
            .ptBR: "Renomear",
            .fr: "Renommer",
            .de: "Umbenennen",
            .ja: "名前を変更",
            .zhHans: "重命名",
        ],

        // MARK: Settings
        .settings_title: [
            .en: "Vigil Settings",
            .es: "Configuración de Vigil",
            .ptBR: "Configurações do Vigil",
            .fr: "Réglages Vigil",
            .de: "Vigil Einstellungen",
            .ja: "Vigil 設定",
            .zhHans: "Vigil 设置",
        ],
        .settings_general: [
            .en: "General",
            .es: "General",
            .ptBR: "Geral",
            .fr: "Général",
            .de: "Allgemein",
            .ja: "一般",
            .zhHans: "常规",
        ],
        .settings_launchAtLogin: [
            .en: "Launch Vigil at login",
            .es: "Iniciar Vigil al arrancar la sesión",
            .ptBR: "Iniciar o Vigil ao fazer login",
            .fr: "Lancer Vigil au démarrage",
            .de: "Vigil beim Anmelden starten",
            .ja: "ログイン時に Vigil を起動",
            .zhHans: "登录时启动 Vigil",
        ],
        .settings_approveInSettings: [
            .en: "Approve Vigil in System Settings → General → Login Items.",
            .es: "Aprueba Vigil en Ajustes del Sistema → General → Ítems de inicio.",
            .ptBR: "Aprove o Vigil em Ajustes do Sistema → Geral → Itens de Início.",
            .fr: "Autorisez Vigil dans Réglages Système → Général → Ouverture.",
            .de: "Bestätigen Sie Vigil in Systemeinstellungen → Allgemein → Anmeldeobjekte.",
            .ja: "「システム設定」→「一般」→「ログイン項目」で Vigil を許可してください。",
            .zhHans: "请在「系统设置 → 通用 → 登录项」中批准 Vigil。",
        ],
        .settings_defaultMode: [
            .en: "Default mode",
            .es: "Modo por defecto",
            .ptBR: "Modo padrão",
            .fr: "Mode par défaut",
            .de: "Standardmodus",
            .ja: "デフォルトモード",
            .zhHans: "默认模式",
        ],
        .settings_muteSounds: [
            .en: "Mute sound effects",
            .es: "Silenciar efectos de sonido",
            .ptBR: "Silenciar efeitos sonoros",
            .fr: "Couper les effets sonores",
            .de: "Soundeffekte stummschalten",
            .ja: "効果音をミュート",
            .zhHans: "静音效果音",
        ],
        .settings_showNowPlaying: [
            .en: "Show Now Playing in the notch",
            .es: "Mostrar música actual en el notch",
            .ptBR: "Mostrar Tocando Agora no notch",
            .fr: "Afficher En cours de lecture dans l'encoche",
            .de: "Aktuelle Wiedergabe im Notch anzeigen",
            .ja: "再生中の曲をノッチに表示",
            .zhHans: "在刘海中显示正在播放",
        ],
        .settings_language: [
            .en: "Language",
            .es: "Idioma",
            .ptBR: "Idioma",
            .fr: "Langue",
            .de: "Sprache",
            .ja: "言語",
            .zhHans: "语言",
        ],
        .settings_featuresSection: [
            .en: "Features",
            .es: "Funciones",
            .ptBR: "Funcionalidades",
            .fr: "Fonctionnalités",
            .de: "Funktionen",
            .ja: "機能",
            .zhHans: "功能",
        ],
        .settings_interceptQuestions: [
            .en: "Show questions in the notch",
            .es: "Mostrar preguntas en el notch",
            .ptBR: "Mostrar perguntas no notch",
            .fr: "Afficher les questions dans l'encoche",
            .de: "Fragen im Notch anzeigen",
            .ja: "質問をノッチに表示",
            .zhHans: "在刘海中显示问题",
        ],
        .settings_interceptQuestions_footer: [
            .en: "When off, Claude Code shows its own AskUserQuestion picker instead of the notch.",
            .es: "Si está desactivado, Claude Code muestra su propio selector de AskUserQuestion en vez del notch.",
            .ptBR: "Quando desativado, o Claude Code mostra seu próprio seletor de AskUserQuestion no lugar do notch.",
            .fr: "Si désactivé, Claude Code affiche son propre sélecteur AskUserQuestion au lieu de l'encoche.",
            .de: "Wenn deaktiviert, zeigt Claude Code seine eigene AskUserQuestion-Auswahl statt des Notches.",
            .ja: "オフにすると、ノッチではなく Claude Code 標準の AskUserQuestion ピッカーが表示されます。",
            .zhHans: "关闭后,由 Claude Code 自带的 AskUserQuestion 选择器代替刘海显示。",
        ],
        .settings_interceptPermissions: [
            .en: "Intercept tool permissions",
            .es: "Interceptar permisos de herramientas",
            .ptBR: "Interceptar permissões de ferramentas",
            .fr: "Intercepter les autorisations d'outils",
            .de: "Tool-Berechtigungen abfangen",
            .ja: "ツール権限を傍受",
            .zhHans: "拦截工具权限",
        ],
        .settings_interceptPermissions_footer: [
            .en: "When off, every Claude Code tool call is approved without consulting Vigil's mode.",
            .es: "Si está desactivado, todas las llamadas de herramienta se aprueban sin consultar el modo de Vigil.",
            .ptBR: "Quando desativado, todas as chamadas de ferramenta são aprovadas sem consultar o modo do Vigil.",
            .fr: "Si désactivé, tous les appels d'outils sont approuvés sans consulter le mode Vigil.",
            .de: "Wenn deaktiviert, werden alle Tool-Aufrufe ohne Vigil-Modus genehmigt.",
            .ja: "オフにすると、Vigil のモードを参照せずに全てのツール呼び出しが許可されます。",
            .zhHans: "关闭后,所有工具调用都将直接通过,不再参考 Vigil 的模式。",
        ],
        .settings_showCompletionToast: [
            .en: "Show completion toast",
            .es: "Mostrar aviso de tarea completada",
            .ptBR: "Mostrar aviso de tarefa concluída",
            .fr: "Afficher le toast de fin de tâche",
            .de: "Abschlussbenachrichtigung anzeigen",
            .ja: "完了トーストを表示",
            .zhHans: "显示完成提示",
        ],
        .settings_questionTimeout: [
            .en: "Question timeout (seconds)",
            .es: "Tiempo límite de pregunta (segundos)",
            .ptBR: "Tempo limite da pergunta (segundos)",
            .fr: "Délai de la question (secondes)",
            .de: "Frage-Timeout (Sekunden)",
            .ja: "質問のタイムアウト(秒)",
            .zhHans: "提问超时(秒)",
        ],
        .settings_questionTimeout_footer: [
            .en: "After this delay Vigil hands the prompt back to Claude Code's native picker so the agent doesn't hang.",
            .es: "Tras este tiempo, Vigil deja que Claude Code muestre su propio selector para que el agente no se quede colgado.",
            .ptBR: "Após esse tempo, o Vigil devolve o prompt para o seletor nativo do Claude Code para evitar travamentos.",
            .fr: "Passé ce délai, Vigil rend la question au sélecteur natif de Claude Code afin que l'agent ne se bloque pas.",
            .de: "Nach Ablauf gibt Vigil die Frage an Claude Codes Standardauswahl ab, damit der Agent nicht hängt.",
            .ja: "この時間を過ぎると、エージェントが止まらないよう Vigil は質問を Claude Code 標準のピッカーに戻します。",
            .zhHans: "超过此时间后,Vigil 会把问题交还给 Claude Code 自带选择器,避免代理卡住。",
        ],
        .settings_hooksSection: [
            .en: "Hooks & Onboarding",
            .es: "Hooks e introducción",
            .ptBR: "Hooks e integração",
            .fr: "Hooks et intégration",
            .de: "Hooks & Einrichtung",
            .ja: "フックとオンボーディング",
            .zhHans: "钩子与引导",
        ],
        .settings_reinstallHooks: [
            .en: "Reinstall Claude Code hooks",
            .es: "Reinstalar hooks de Claude Code",
            .ptBR: "Reinstalar hooks do Claude Code",
            .fr: "Réinstaller les hooks Claude Code",
            .de: "Claude Code Hooks neu installieren",
            .ja: "Claude Code のフックを再インストール",
            .zhHans: "重新安装 Claude Code 钩子",
        ],
        .settings_resetOnboarding: [
            .en: "Reset onboarding",
            .es: "Reiniciar introducción",
            .ptBR: "Redefinir introdução",
            .fr: "Réinitialiser l'introduction",
            .de: "Einführung zurücksetzen",
            .ja: "オンボーディングをリセット",
            .zhHans: "重置引导",
        ],
        .settings_hooksFooter: [
            .en: "Reinstalling rewrites the Vigil entries in ~/.claude/settings.json. Use this if permission prompts stop reaching Vigil.",
            .es: "Reinstalar reescribe las entradas de Vigil en ~/.claude/settings.json. Útil si los prompts de permiso dejan de llegar a Vigil.",
            .ptBR: "Reinstalar reescreve as entradas do Vigil em ~/.claude/settings.json. Use se os pedidos de permissão pararem de chegar.",
            .fr: "La réinstallation réécrit les entrées Vigil dans ~/.claude/settings.json. À utiliser si les demandes d'autorisation cessent d'arriver.",
            .de: "Die Neuinstallation überschreibt die Vigil-Einträge in ~/.claude/settings.json. Nutze dies, wenn Berechtigungsanfragen Vigil nicht mehr erreichen.",
            .ja: "再インストールすると ~/.claude/settings.json の Vigil エントリが書き換えられます。権限プロンプトが Vigil に届かなくなった場合に使用してください。",
            .zhHans: "重新安装会重写 ~/.claude/settings.json 中的 Vigil 条目。当权限提示无法到达 Vigil 时使用。",
        ],
        .settings_about: [
            .en: "About",
            .es: "Acerca de",
            .ptBR: "Sobre",
            .fr: "À propos",
            .de: "Info",
            .ja: "このアプリについて",
            .zhHans: "关于",
        ],
        .settings_version: [
            .en: "Version",
            .es: "Versión",
            .ptBR: "Versão",
            .fr: "Version",
            .de: "Version",
            .ja: "バージョン",
            .zhHans: "版本",
        ],
        .settings_quit: [
            .en: "Quit Vigil",
            .es: "Salir de Vigil",
            .ptBR: "Sair do Vigil",
            .fr: "Quitter Vigil",
            .de: "Vigil beenden",
            .ja: "Vigil を終了",
            .zhHans: "退出 Vigil",
        ],
        .settings_hooks_installed: [
            .en: "Installed",
            .es: "Instalado",
            .ptBR: "Instalado",
            .fr: "Installé",
            .de: "Installiert",
            .ja: "インストール済み",
            .zhHans: "已安装",
        ],
        .settings_hooks_notFound: [
            .en: "vigil-hook not found in bundle",
            .es: "No se encontró vigil-hook en el paquete",
            .ptBR: "vigil-hook não encontrado no pacote",
            .fr: "vigil-hook introuvable dans l'application",
            .de: "vigil-hook im Bundle nicht gefunden",
            .ja: "バンドル内に vigil-hook が見つかりません",
            .zhHans: "在应用中未找到 vigil-hook",
        ],
        .settings_hooks_error: [
            .en: "Error: %@",
            .es: "Error: %@",
            .ptBR: "Erro: %@",
            .fr: "Erreur : %@",
            .de: "Fehler: %@",
            .ja: "エラー: %@",
            .zhHans: "错误:%@",
        ],

        // MARK: Onboarding
        .onboarding_welcome_title: [
            .en: "Welcome to Vigil",
            .es: "Bienvenido a Vigil",
            .ptBR: "Bem-vindo ao Vigil",
            .fr: "Bienvenue sur Vigil",
            .de: "Willkommen bei Vigil",
            .ja: "Vigil へようこそ",
            .zhHans: "欢迎使用 Vigil",
        ],
        .onboarding_welcome_tagline: [
            .en: "Real-time supervision for your AI coding agents.",
            .es: "Supervisión en tiempo real para tus agentes de código con IA.",
            .ptBR: "Supervisão em tempo real para seus agentes de programação com IA.",
            .fr: "Supervision en temps réel pour vos agents de codage IA.",
            .de: "Echtzeit-Überwachung für Ihre KI-Codeagenten.",
            .ja: "AI コーディングエージェントをリアルタイムで監視。",
            .zhHans: "实时监督你的 AI 编程代理。",
        ],
        .onboarding_bullet_detects: [
            .en: "Detects Claude Code, Codex, and Gemini CLI",
            .es: "Detecta Claude Code, Codex y Gemini CLI",
            .ptBR: "Detecta Claude Code, Codex e Gemini CLI",
            .fr: "Détecte Claude Code, Codex et Gemini CLI",
            .de: "Erkennt Claude Code, Codex und Gemini CLI",
            .ja: "Claude Code、Codex、Gemini CLI を検出",
            .zhHans: "检测 Claude Code、Codex 和 Gemini CLI",
        ],
        .onboarding_bullet_modes: [
            .en: "Three auto-approval modes: Off, Guard, Full",
            .es: "Tres modos de aprobación automática: Apagado, Guardia, Total",
            .ptBR: "Três modos de aprovação automática: Desligado, Guarda, Total",
            .fr: "Trois modes d'approbation automatique : Arrêt, Garde, Complet",
            .de: "Drei automatische Genehmigungsmodi: Aus, Wache, Voll",
            .ja: "3 つの自動承認モード:オフ、ガード、フル",
            .zhHans: "三种自动批准模式:关闭、守卫、全开",
        ],
        .onboarding_bullet_hook: [
            .en: "Installs a hook into Claude Code to approve or deny commands",
            .es: "Instala un hook en Claude Code para aprobar o denegar comandos",
            .ptBR: "Instala um hook no Claude Code para aprovar ou negar comandos",
            .fr: "Installe un hook dans Claude Code pour approuver ou refuser des commandes",
            .de: "Installiert einen Hook in Claude Code zum Genehmigen oder Ablehnen von Befehlen",
            .ja: "Claude Code にフックを設置してコマンドを承認・拒否",
            .zhHans: "在 Claude Code 中安装钩子以批准或拒绝命令",
        ],
        .onboarding_welcome_cta: [
            .en: "Install Claude Code Hook",
            .es: "Instalar hook de Claude Code",
            .ptBR: "Instalar hook do Claude Code",
            .fr: "Installer le hook Claude Code",
            .de: "Claude Code Hook installieren",
            .ja: "Claude Code のフックをインストール",
            .zhHans: "安装 Claude Code 钩子",
        ],
        .onboarding_installing_title: [
            .en: "Installing hook…",
            .es: "Instalando hook…",
            .ptBR: "Instalando hook…",
            .fr: "Installation du hook…",
            .de: "Hook wird installiert…",
            .ja: "フックをインストール中…",
            .zhHans: "正在安装钩子…",
        ],
        .onboarding_installing_body: [
            .en: "Writing to ~/.claude/settings.json",
            .es: "Escribiendo en ~/.claude/settings.json",
            .ptBR: "Escrevendo em ~/.claude/settings.json",
            .fr: "Écriture dans ~/.claude/settings.json",
            .de: "Schreibe in ~/.claude/settings.json",
            .ja: "~/.claude/settings.json に書き込み中",
            .zhHans: "正在写入 ~/.claude/settings.json",
        ],
        .onboarding_installed_title: [
            .en: "You're all set",
            .es: "¡Todo listo!",
            .ptBR: "Tudo pronto!",
            .fr: "Tout est prêt",
            .de: "Alles bereit",
            .ja: "準備完了",
            .zhHans: "全部就绪",
        ],
        .onboarding_installed_body: [
            .en: "Vigil will now supervise Claude Code from the notch.",
            .es: "Vigil supervisará Claude Code desde el notch.",
            .ptBR: "O Vigil irá supervisionar o Claude Code a partir do notch.",
            .fr: "Vigil supervisera désormais Claude Code depuis l'encoche.",
            .de: "Vigil überwacht Claude Code jetzt vom Notch aus.",
            .ja: "Vigil がノッチから Claude Code を監視します。",
            .zhHans: "Vigil 现在将从刘海中监督 Claude Code。",
        ],
        .onboarding_finish: [
            .en: "Finish",
            .es: "Finalizar",
            .ptBR: "Concluir",
            .fr: "Terminer",
            .de: "Fertig",
            .ja: "完了",
            .zhHans: "完成",
        ],
        .onboarding_failed_title: [
            .en: "Install failed",
            .es: "La instalación falló",
            .ptBR: "Falha na instalação",
            .fr: "Échec de l'installation",
            .de: "Installation fehlgeschlagen",
            .ja: "インストールに失敗",
            .zhHans: "安装失败",
        ],
        .onboarding_retry: [
            .en: "Retry",
            .es: "Reintentar",
            .ptBR: "Tentar novamente",
            .fr: "Réessayer",
            .de: "Erneut versuchen",
            .ja: "再試行",
            .zhHans: "重试",
        ],
        .onboarding_skip: [
            .en: "Skip for now",
            .es: "Omitir por ahora",
            .ptBR: "Pular por enquanto",
            .fr: "Passer pour l'instant",
            .de: "Vorerst überspringen",
            .ja: "今はスキップ",
            .zhHans: "暂时跳过",
        ],
        .onboarding_continue: [
            .en: "Continue",
            .es: "Continuar",
            .ptBR: "Continuar",
            .fr: "Continuer",
            .de: "Weiter",
            .ja: "続ける",
            .zhHans: "继续",
        ],
        .onboarding_back: [
            .en: "Back",
            .es: "Atrás",
            .ptBR: "Voltar",
            .fr: "Retour",
            .de: "Zurück",
            .ja: "戻る",
            .zhHans: "返回",
        ],
        .onboarding_language_title: [
            .en: "Choose your language",
            .es: "Elige tu idioma",
            .ptBR: "Escolha seu idioma",
            .fr: "Choisissez votre langue",
            .de: "Wähle deine Sprache",
            .ja: "言語を選択",
            .zhHans: "选择你的语言",
        ],
        .onboarding_language_subtitle: [
            .en: "You can change this anytime in Settings.",
            .es: "Puedes cambiarlo cuando quieras en Configuración.",
            .ptBR: "Você pode mudar a qualquer momento em Configurações.",
            .fr: "Vous pouvez modifier cela à tout moment dans les Réglages.",
            .de: "Du kannst dies jederzeit in den Einstellungen ändern.",
            .ja: "設定からいつでも変更できます。",
            .zhHans: "你可以随时在设置中更改。",
        ],
        .onboarding_mode_title: [
            .en: "How should Vigil handle permissions?",
            .es: "¿Cómo debe Vigil manejar los permisos?",
            .ptBR: "Como o Vigil deve lidar com as permissões?",
            .fr: "Comment Vigil doit-il gérer les autorisations ?",
            .de: "Wie soll Vigil Berechtigungen handhaben?",
            .ja: "Vigil はどのように権限を扱いますか?",
            .zhHans: "Vigil 应该如何处理权限?",
        ],
        .onboarding_mode_subtitle: [
            .en: "Pick a default. You can switch modes anytime from the notch.",
            .es: "Elige uno por defecto. Puedes cambiar de modo en cualquier momento desde el notch.",
            .ptBR: "Escolha um padrão. Você pode trocar de modo a qualquer momento pelo notch.",
            .fr: "Choisissez un mode par défaut. Vous pouvez changer à tout moment depuis l'encoche.",
            .de: "Wähle einen Standard. Du kannst Modi jederzeit im Notch umschalten.",
            .ja: "デフォルトを選択。ノッチからいつでも変更できます。",
            .zhHans: "选择一个默认值。你可以随时从刘海中切换模式。",
        ],
        .onboarding_mode_recommended: [
            .en: "Recommended",
            .es: "Recomendado",
            .ptBR: "Recomendado",
            .fr: "Recommandé",
            .de: "Empfohlen",
            .ja: "おすすめ",
            .zhHans: "推荐",
        ],
        .onboarding_mode_footer: [
            .en: "Guard is the safe middle ground for most projects.",
            .es: "Guardia es el punto medio seguro para la mayoría de proyectos.",
            .ptBR: "Guarda é o meio-termo seguro para a maioria dos projetos.",
            .fr: "Garde est le juste milieu pour la plupart des projets.",
            .de: "Wache ist der sichere Mittelweg für die meisten Projekte.",
            .ja: "ほとんどのプロジェクトには「ガード」が安全で無難です。",
            .zhHans: "对于大多数项目,守卫模式是安全的折中选择。",
        ],
        .onboarding_autostart_title: [
            .en: "Launch Vigil when you sign in?",
            .es: "¿Iniciar Vigil al arrancar sesión?",
            .ptBR: "Iniciar o Vigil ao fazer login?",
            .fr: "Lancer Vigil à la connexion ?",
            .de: "Vigil beim Anmelden starten?",
            .ja: "ログイン時に Vigil を起動しますか?",
            .zhHans: "登录时启动 Vigil 吗?",
        ],
        .onboarding_autostart_body: [
            .en: "Vigil works best when it's always there. It sits silently in the notch and only appears when you need it.",
            .es: "Vigil funciona mejor cuando siempre está ahí. Vive silencioso en el notch y sólo aparece cuando lo necesitas.",
            .ptBR: "O Vigil funciona melhor quando está sempre presente. Fica silencioso no notch e só aparece quando você precisa.",
            .fr: "Vigil fonctionne mieux en étant toujours là. Il reste silencieux dans l'encoche et n'apparaît que lorsque vous en avez besoin.",
            .de: "Vigil funktioniert am besten, wenn es immer da ist. Es bleibt stumm im Notch und erscheint nur, wenn du es brauchst.",
            .ja: "Vigil は常駐している方が効果的です。ノッチに静かに控え、必要な時だけ現れます。",
            .zhHans: "Vigil 一直在后台时效果最佳。它安静地待在刘海中,仅在你需要时出现。",
        ],
        .onboarding_autostart_toggle: [
            .en: "Launch at login",
            .es: "Iniciar al arrancar sesión",
            .ptBR: "Iniciar no login",
            .fr: "Lancer à la connexion",
            .de: "Beim Anmelden starten",
            .ja: "ログイン時に起動",
            .zhHans: "登录时启动",
        ],
        .onboarding_install_title: [
            .en: "Install the Claude Code hook",
            .es: "Instalar el hook de Claude Code",
            .ptBR: "Instalar o hook do Claude Code",
            .fr: "Installer le hook Claude Code",
            .de: "Claude Code Hook installieren",
            .ja: "Claude Code のフックをインストール",
            .zhHans: "安装 Claude Code 钩子",
        ],
        .onboarding_install_body: [
            .en: "Vigil needs to hook into Claude Code's permission system. This writes a few lines to ~/.claude/settings.json. Nothing else is touched.",
            .es: "Vigil necesita engancharse al sistema de permisos de Claude Code. Escribe unas pocas líneas en ~/.claude/settings.json. Nada más se toca.",
            .ptBR: "O Vigil precisa se conectar ao sistema de permissões do Claude Code. Isso escreve algumas linhas em ~/.claude/settings.json. Nada mais é tocado.",
            .fr: "Vigil doit se connecter au système d'autorisations de Claude Code. Cela écrit quelques lignes dans ~/.claude/settings.json. Rien d'autre n'est modifié.",
            .de: "Vigil muss sich in das Berechtigungssystem von Claude Code einhängen. Dafür werden ein paar Zeilen in ~/.claude/settings.json geschrieben. Nichts anderes wird verändert.",
            .ja: "Vigil は Claude Code の権限システムにフックする必要があります。~/.claude/settings.json に数行書き込みます。他には一切触れません。",
            .zhHans: "Vigil 需要接入 Claude Code 的权限系统。这会在 ~/.claude/settings.json 中写入几行。其他文件不会被修改。",
        ],
        .onboarding_install_cta: [
            .en: "Install & Finish",
            .es: "Instalar y terminar",
            .ptBR: "Instalar e concluir",
            .fr: "Installer et terminer",
            .de: "Installieren & fertig",
            .ja: "インストールして完了",
            .zhHans: "安装并完成",
        ],

        // MARK: Updates
        .settings_updates_section: [
            .en: "Updates",
            .es: "Actualizaciones",
            .ptBR: "Atualizações",
            .fr: "Mises à jour",
            .de: "Aktualisierungen",
            .ja: "アップデート",
            .zhHans: "更新",
        ],
        .settings_updates_check: [
            .en: "Check for updates",
            .es: "Buscar actualizaciones",
            .ptBR: "Buscar atualizações",
            .fr: "Rechercher des mises à jour",
            .de: "Nach Updates suchen",
            .ja: "アップデートを確認",
            .zhHans: "检查更新",
        ],
        .settings_updates_checking: [
            .en: "Checking…",
            .es: "Buscando…",
            .ptBR: "Buscando…",
            .fr: "Recherche…",
            .de: "Suche läuft…",
            .ja: "確認中…",
            .zhHans: "检查中…",
        ],
        .settings_updates_upToDate: [
            .en: "You're on the latest version.",
            .es: "Estás en la última versión.",
            .ptBR: "Você está na versão mais recente.",
            .fr: "Vous êtes sur la dernière version.",
            .de: "Du verwendest die neueste Version.",
            .ja: "最新バージョンです。",
            .zhHans: "你已使用最新版本。",
        ],
        .settings_updates_available: [
            .en: "Update available: %@",
            .es: "Actualización disponible: %@",
            .ptBR: "Atualização disponível: %@",
            .fr: "Mise à jour disponible : %@",
            .de: "Update verfügbar: %@",
            .ja: "アップデートあり: %@",
            .zhHans: "有可用更新:%@",
        ],
        .settings_updates_download: [
            .en: "Download",
            .es: "Descargar",
            .ptBR: "Baixar",
            .fr: "Télécharger",
            .de: "Herunterladen",
            .ja: "ダウンロード",
            .zhHans: "下载",
        ],
        .settings_updates_lastChecked: [
            .en: "Last checked %@",
            .es: "Última verificación %@",
            .ptBR: "Última verificação %@",
            .fr: "Dernière vérification %@",
            .de: "Zuletzt geprüft %@",
            .ja: "最終確認 %@",
            .zhHans: "上次检查 %@",
        ],
        .settings_updates_error: [
            .en: "Couldn't check: %@",
            .es: "No se pudo verificar: %@",
            .ptBR: "Não foi possível verificar: %@",
            .fr: "Impossible de vérifier : %@",
            .de: "Prüfung fehlgeschlagen: %@",
            .ja: "確認できませんでした: %@",
            .zhHans: "无法检查:%@",
        ],

        // MARK: Guard banner
        .guard_banner_title: [
            .en: "Vigil blocked a destructive command",
            .es: "Vigil bloqueó un comando destructivo",
            .ptBR: "O Vigil bloqueou um comando destrutivo",
            .fr: "Vigil a bloqué une commande destructive",
            .de: "Vigil hat einen destruktiven Befehl blockiert",
            .ja: "Vigil が破壊的なコマンドをブロックしました",
            .zhHans: "Vigil 拦截了一条破坏性命令",
        ],
    ]
}
