(() => {
  const STRINGS = {
    en: {
      sign_in: "Sign in",
      lede: "Notes, passwords, messages, and daily work in one panel — under your control.",
      gloss_matters: "Our motto",
      gloss_merry: "Shared notes",
      gloss_notstradamus: "Note tomorrow today",
      gloss_notella: "Spread notes here — not on toast",
      gloss_forest: "Spaces under one canopy",
      signals_title: "What the lines mean",
      signals_lede: "Wordplay always ships with an icon and a plain gloss.",
      enter_panel: "Enter panel",
      member_sign_in: "Member sign-in",
      features_title: "What's inside",
      features_lede: "Core areas that already work in the panel.",
      feat_notes: "Notes",
      feat_notes_body: "TipTap editor, search, templates, and a mobile shell.",
      feat_passwords: "Passwords",
      feat_passwords_body: "Vaultwarden link; secrets stay out of AI context.",
      feat_messages: "Messages",
      feat_messages_body: "In-panel chat with an unread badge in the Me menu.",
      feat_files: "Files & Calendar",
      feat_files_body: "Markdown/TSV file mirror and calendar view.",
      feat_today: "Today & Approvals",
      feat_today_body: "Daily work / ticket rows and vault approval flow.",
      feat_mcp: "MCP / AI",
      feat_mcp_body: "MCP endpoint and Connect for ChatGPT and similar clients.",
      downloads_title: "Download Android",
      downloads_lede:
        "Capacitor shell APK (v0.1.0) — connects to the notingen.com panel. Sign-in required to download. iPhone: Safari → Add to Home Screen for now; native iOS later.",
      setup_notes: "Setup notes",
      setup_meta: "SHA-256 and steps (sign-in required)"
    },
    tr: {
      sign_in: "Giriş",
      lede: "Notlar, şifreler, mesajlar ve günlük işlerin tek panelde. Elin Musk'ının değil, senin kontrolünde.",
      gloss_matters: "Sloganımız",
      gloss_merry: "Paylaşılan notlar",
      gloss_notstradamus: "Yarını bugünden not al.",
      gloss_notella: "Notlarını ekmeğe değil, Notella'ya sür.",
      gloss_forest: "Tek çatı altında Space’ler",
      signals_title: "Bu satırlar ne demek",
      signals_lede: "Kelime oyunu her zaman ikon ve sade açıklamayla gelir.",
      enter_panel: "Panele gir",
      member_sign_in: "Üye girişi",
      features_title: "Ne var?",
      features_lede: "Panelde gerçekten çalışan çekirdek alanlar.",
      feat_notes: "Notlar",
      feat_notes_body: "TipTap editör, arama, şablonlar ve mobil kabuk.",
      feat_passwords: "Şifreler",
      feat_passwords_body: "Vaultwarden bağlantısı; sırlar AI bağlamına girmez.",
      feat_messages: "Mesajlar",
      feat_messages_body: "Panel içi sohbet ve okunmamış rozeti (Ben menüsünde).",
      feat_files: "Dosyalar & Takvim",
      feat_files_body: "Markdown/TSV dosya aynası ve takvim görünümü.",
      feat_today: "Bugün & Onaylar",
      feat_today_body: "Günlük iş / ticket satırları ve vault onay akışı.",
      feat_mcp: "MCP / AI",
      feat_mcp_body: "ChatGPT ve benzeri istemciler için MCP uç noktası ve Bağla.",
      downloads_title: "Android indir",
      downloads_lede:
        "Capacitor kabuk APK (v0.1.0) — notingen.com paneline bağlanır. İndirme için giriş gerekir. iPhone: şimdilik Safari → Ana Ekrana Ekle; native iOS sonra.",
      setup_notes: "Kurulum notları",
      setup_meta: "SHA-256 ve adımlar (giriş gerekir)"
    },
    de: {
      sign_in: "Anmelden",
      lede: "Notizen, Passwörter, Nachrichten und Tagesarbeit in einem Panel — unter Ihrer Kontrolle.",
      gloss_matters: "Unser Motto",
      gloss_merry: "Geteilte Notizen",
      gloss_notstradamus: "Morgen heute notieren",
      gloss_notella: "Notizen hier ablegen — nicht auf Toast",
      gloss_forest: "Spaces unter einem Dach",
      signals_title: "Was die Zeilen bedeuten",
      signals_lede: "Wortspiele kommen immer mit Icon und Klartext.",
      enter_panel: "Zum Panel",
      member_sign_in: "Mitglieder-Login",
      features_title: "Inhalt",
      features_lede: "Kernbereiche, die im Panel bereits funktionieren.",
      feat_notes: "Notizen",
      feat_notes_body: "TipTap-Editor, Suche, Vorlagen und mobile Hülle.",
      feat_passwords: "Passwörter",
      feat_passwords_body: "Vaultwarden-Link; Geheimnisse bleiben außerhalb des KI-Kontexts.",
      feat_messages: "Nachrichten",
      feat_messages_body: "Chat im Panel mit Ungelesen-Badge im Ich-Menü.",
      feat_files: "Dateien & Kalender",
      feat_files_body: "Markdown/TSV-Dateispiegel und Kalenderansicht.",
      feat_today: "Heute & Freigaben",
      feat_today_body: "Tagesarbeit / Tickets und Vault-Freigabeprozess.",
      feat_mcp: "MCP / AI",
      feat_mcp_body: "MCP-Endpunkt und Connect für ChatGPT und ähnliche Clients.",
      downloads_title: "Android laden",
      downloads_lede:
        "Capacitor-Shell-APK (v0.1.0) — verbindet mit dem notingen.com-Panel. Anmeldung zum Download nötig. iPhone: Safari → Zum Home-Bildschirm; natives iOS später.",
      setup_notes: "Setup-Hinweise",
      setup_meta: "SHA-256 und Schritte (Anmeldung nötig)"
    },
    fr: {
      sign_in: "Connexion",
      lede: "Notes, mots de passe, messages et travail quotidien dans un seul panneau — sous votre contrôle.",
      gloss_matters: "Notre devise",
      gloss_merry: "Notes partagées",
      gloss_notstradamus: "Noter demain dès aujourd'hui",
      gloss_notella: "Étalez vos notes ici — pas sur du pain",
      gloss_forest: "Spaces sous un même toit",
      signals_title: "Ce que disent les lignes",
      signals_lede: "Le jeu de mots vient toujours avec icône et glossaire.",
      enter_panel: "Entrer au panneau",
      member_sign_in: "Connexion membre",
      features_title: "Contenu",
      features_lede: "Domaines centraux déjà opérationnels dans le panneau.",
      feat_notes: "Notes",
      feat_notes_body: "Éditeur TipTap, recherche, modèles et coque mobile.",
      feat_passwords: "Mots de passe",
      feat_passwords_body: "Lien Vaultwarden ; les secrets restent hors contexte IA.",
      feat_messages: "Messages",
      feat_messages_body: "Chat dans le panneau avec badge non lu dans le menu Moi.",
      feat_files: "Fichiers & Calendrier",
      feat_files_body: "Miroir de fichiers Markdown/TSV et vue calendrier.",
      feat_today: "Aujourd'hui & Approbations",
      feat_today_body: "Travail quotidien / tickets et flux d'approbation vault.",
      feat_mcp: "MCP / AI",
      feat_mcp_body: "Point de terminaison MCP et Connect pour ChatGPT et clients similaires.",
      downloads_title: "Télécharger Android",
      downloads_lede:
        "APK shell Capacitor (v0.1.0) — se connecte au panneau notingen.com. Connexion requise pour télécharger. iPhone : Safari → Sur l'écran d'accueil pour l'instant.",
      setup_notes: "Notes d'installation",
      setup_meta: "SHA-256 et étapes (connexion requise)"
    },
    es: {
      sign_in: "Entrar",
      lede: "Notas, contraseñas, mensajes y trabajo diario en un panel — bajo tu control.",
      gloss_matters: "Nuestro lema",
      gloss_merry: "Notas compartidas",
      gloss_notstradamus: "Anota el mañana hoy",
      gloss_notella: "Unta las notas aquí — no en el pan",
      gloss_forest: "Spaces bajo un mismo dosel",
      signals_title: "Qué significan las líneas",
      signals_lede: "El juego de palabras siempre va con icono y glosa clara.",
      enter_panel: "Entrar al panel",
      member_sign_in: "Acceso de miembro",
      features_title: "Qué incluye",
      features_lede: "Áreas centrales que ya funcionan en el panel.",
      feat_notes: "Notas",
      feat_notes_body: "Editor TipTap, búsqueda, plantillas y shell móvil.",
      feat_passwords: "Contraseñas",
      feat_passwords_body: "Enlace Vaultwarden; los secretos no entran al contexto de IA.",
      feat_messages: "Mensajes",
      feat_messages_body: "Chat en el panel con insignia de no leídos en el menú Yo.",
      feat_files: "Archivos y calendario",
      feat_files_body: "Espejo de archivos Markdown/TSV y vista de calendario.",
      feat_today: "Hoy y aprobaciones",
      feat_today_body: "Trabajo diario / tickets y flujo de aprobación del vault.",
      feat_mcp: "MCP / AI",
      feat_mcp_body: "Endpoint MCP y Connect para ChatGPT y clientes similares.",
      downloads_title: "Descargar Android",
      downloads_lede:
        "APK shell Capacitor (v0.1.0) — se conecta al panel notingen.com. Se requiere inicio de sesión para descargar. iPhone: Safari → Añadir a pantalla de inicio por ahora.",
      setup_notes: "Notas de instalación",
      setup_meta: "SHA-256 y pasos (se requiere inicio de sesión)"
    }
  };

  const apply = (locale) => {
    const pack = STRINGS[locale] || STRINGS.en;
    document.documentElement.lang = locale;
    document.querySelectorAll("[data-i18n]").forEach((el) => {
      const key = el.getAttribute("data-i18n");
      if (pack[key]) el.textContent = pack[key];
    });
    try {
      localStorage.setItem("notingen-locale", locale);
    } catch (_e) {}
  };

  const select = document.getElementById("site-locale");
  if (!select) return;

  let initial = "en";
  try {
    initial = localStorage.getItem("notingen-locale") || "en";
  } catch (_e) {}
  if (!STRINGS[initial]) initial = "en";
  select.value = initial;
  apply(initial);
  select.addEventListener("change", () => apply(select.value));
})();
