'use strict';

(() => {
  const preference = 'nourish-atlas-language';
  const locales = new Map([
    ['en', {name: 'English', label: 'Language'}],
    ['es', {name: 'Español', label: 'Idioma'}],
    ['yue-Hant', {name: '粵語（繁體）', label: '語言', column: 0, note: '部分介面已譯成粵語。其他內容以英文顯示。'}],
    ['tl', {name: 'Tagalog', label: 'Wika', column: 1, note: 'May mga kontrol na nasa Tagalog. Nasa Ingles ang iba pang nilalaman.'}],
    ['fr', {name: 'Français', label: 'Langue', column: 2, note: 'Certaines commandes sont en français. Le reste du contenu s’affiche en anglais.'}],
    ['nl', {name: 'Nederlands', label: 'Taal', column: 3, note: 'Sommige bedieningselementen zijn in het Nederlands. De overige inhoud verschijnt in het Engels.'}],
    ['de', {name: 'Deutsch', label: 'Sprache', column: 4, note: 'Einige Bedienelemente sind auf Deutsch verfügbar. Weitere Inhalte erscheinen auf Englisch.'}],
    ['ja', {name: '日本語', label: '言語', note: 'Navigation translations are provisional. Other content falls back to English; not clinically reviewed.'}],
    ['hy', {name: 'Հայերեն', label: 'Լեզու', note: 'Navigation translations are provisional. Other content falls back to English; not clinically reviewed.'}],
    ['ar', {name: 'العربية', label: 'اللغة', note: 'Navigation translations are provisional. Other content falls back to English; not clinically reviewed.'}],
    ['fa', {name: 'فارسی', label: 'زبان', note: 'Navigation translations are provisional. Other content falls back to English; not clinically reviewed.'}],
    ['he', {name: 'עברית', label: 'שפה', note: 'Navigation translations are provisional. Other content falls back to English; not clinically reviewed.'}],
    ['hi', {name: 'हिन्दी', label: 'भाषा', note: 'Navigation translations are provisional. Other content falls back to English; not clinically reviewed.'}],
    ['nah', {name: 'Nahuatl — English fallback', label: 'Language', note: 'Nahuatl navigation is a placeholder pending a qualified translation and language-variety review.'}],
    ['sa', {name: 'Sanskrit / संस्कृतम् — English fallback', label: 'Language', note: 'Sanskrit navigation is a placeholder pending qualified translation.'}],
    ['und-IN', {name: 'Indian — choose a specific language', label: 'Language', note: 'Indian is not one language. Choose Hindi or request another specific Indian language; English is shown.'}],
    ['pt', {name: 'Português', label: 'Idioma', column: 5, note: 'Alguns controlos da interface estão em português. O restante conteúdo é apresentado em inglês.'}],
  ]);

  // The columns follow the order of the six interface translations above.
  const copy = {
    home: ['Nourish Atlas 首頁', 'Simula ng Nourish Atlas', 'Accueil de Nourish Atlas', 'Startpagina van Nourish Atlas', 'Nourish Atlas – Startseite', 'Início do Nourish Atlas'],
    explorer: ['搜尋食物', 'Maghanap ng pagkain', 'Explorer les aliments', 'Voedingsmiddelen zoeken', 'Lebensmittel suchen', 'Explorar alimentos'],
    journal: ['飲食日誌', 'Talaan ng pagkain', 'Journal alimentaire', 'Voedingsdagboek', 'Ernährungstagebuch', 'Diário alimentar'],
    evidence: ['研究證據', 'Talaan ng ebidensiya', 'Registre des études', 'Onderzoeksregister', 'Studienregister', 'Registo de estudos'],
    exercise: ['運動研究', 'Mga pag-aaral sa ehersisyo', 'Études sur l’activité physique', 'Onderzoek naar bewegen', 'Studien zu Bewegung', 'Estudos sobre atividade física'],
    conditions: ['按健康狀況瀏覽', 'Ayon sa kondisyon', 'Par problème de santé', 'Per aandoening', 'Nach Erkrankung', 'Por condição de saúde'],
    framework: ['架構同方法', 'Balangkas at mga paraan', 'Cadre et méthodes', 'Kader en methoden', 'Rahmen und Methoden', 'Estrutura e métodos'],
    research: ['研究同來源', 'Pananaliksik at mga sanggunian', 'Recherche et sources', 'Onderzoek en bronnen', 'Forschung und Quellen', 'Investigação e fontes'],
    community: ['社區同教學', 'Komunidad at pagtuturo', 'Communauté et apprentissage', 'Gemeenschap en onderwijs', 'Gemeinschaft und Bildung', 'Comunidade e ensino'],
    help: ['搵幫手', 'Humingi ng tulong', 'Obtenir de l’aide', 'Hulp krijgen', 'Hilfe erhalten', 'Obter ajuda'],
    helpQuestion: ['寫低你嘅問題', 'Isulat ang iyong tanong', 'Saisir votre question', 'Stel je vraag', 'Frage eingeben', 'Escrever a sua pergunta'],
    ask: ['提問', 'Magtanong', 'Poser la question', 'Vraag stellen', 'Frage stellen', 'Fazer a pergunta'],
    guest: ['以訪客身份試用', 'Subukan bilang bisita', 'Essayer en tant qu’invité', 'Proberen als gast', 'Als Gast ausprobieren', 'Experimentar como visitante'],
    account: ['帳戶同保安', 'Account at seguridad', 'Compte et sécurité', 'Account en beveiliging', 'Konto und Sicherheit', 'Conta e segurança'],
    signIn: ['登入', 'Mag-sign in', 'Se connecter', 'Inloggen', 'Anmelden', 'Entrar'],
    signOut: ['登出', 'Mag-sign out', 'Se déconnecter', 'Uitloggen', 'Abmelden', 'Sair'],
    email: ['電郵地址', 'Email address', 'Adresse e-mail', 'E-mailadres', 'E-Mail-Adresse', 'Endereço de e-mail'],
    password: ['密碼', 'Password', 'Mot de passe', 'Wachtwoord', 'Passwort', 'Palavra-passe'],
    code: ['驗證器代碼', 'Code ng authenticator', 'Code d’authentification', 'Authenticatiecode', 'Authentifizierungscode', 'Código de autenticação'],
    recovery: ['搵返帳戶', 'Ibalik ang access sa account', 'Récupération du compte', 'Accountherstel', 'Kontowiederherstellung', 'Recuperar a conta'],
    createAccount: ['開新帳戶', 'Gumawa ng account', 'Créer un compte', 'Account aanmaken', 'Konto erstellen', 'Criar uma conta'],
    usdaSearch: ['搜尋 FoodData Central', 'Maghanap sa FoodData Central', 'Rechercher dans FoodData Central', 'Zoeken in FoodData Central', 'FoodData Central durchsuchen', 'Pesquisar no FoodData Central'],
    usdaLink: ['去 USDA 網站搜尋', 'Maghanap sa site ng USDA', 'Rechercher sur le site de l’USDA', 'Zoeken op de USDA-website', 'Auf der USDA-Website suchen', 'Pesquisar no site do USDA'],
    search: ['搜尋', 'Maghanap', 'Rechercher', 'Zoeken', 'Suchen', 'Pesquisar'],
    loading: ['載入緊…', 'Nilo-load…', 'Chargement…', 'Laden…', 'Wird geladen…', 'A carregar…'],
    noResults: ['搵唔到結果。', 'Walang nahanap na resulta.', 'Aucun résultat.', 'Geen resultaten gevonden.', 'Keine Ergebnisse gefunden.', 'Nenhum resultado encontrado.'],
    searchSignIn: ['登入先可以喺 Atlas 搜尋，亦可以用下面嘅 USDA 網站。', 'Mag-sign in para maghanap sa Atlas, o gamitin ang site ng USDA sa ibaba.', 'Connectez-vous pour rechercher dans Atlas ou utilisez le site de l’USDA ci-dessous.', 'Log in om in Atlas te zoeken of gebruik de USDA-website hieronder.', 'Melden Sie sich für die Suche in Atlas an oder nutzen Sie die USDA-Website unten.', 'Entre para pesquisar no Atlas ou use o site do USDA abaixo.'],
    searchError: ['Atlas 暫時載入唔到 FoodData Central。請試用下面嘅 USDA 網站。', 'Hindi makuha ng Atlas ang FoodData Central. Gamitin ang site ng USDA sa ibaba.', 'FoodData Central est indisponible dans Atlas. Utilisez le site de l’USDA ci-dessous.', 'FoodData Central is in Atlas niet beschikbaar. Gebruik de USDA-website hieronder.', 'FoodData Central ist in Atlas derzeit nicht verfügbar. Nutzen Sie die USDA-Website unten.', 'O FoodData Central está indisponível no Atlas. Use o site do USDA abaixo.'],
    searchLimit: ['搜尋次數太多。等幾分鐘再試，或者用下面嘅 USDA 網站。', 'Masyadong maraming paghahanap. Subukan muli mamaya o gamitin ang site ng USDA sa ibaba.', 'Trop de recherches. Réessayez dans quelques minutes ou utilisez le site de l’USDA ci-dessous.', 'Te veel zoekopdrachten. Probeer het later opnieuw of gebruik de USDA-website hieronder.', 'Zu viele Suchanfragen. Versuchen Sie es in ein paar Minuten erneut oder nutzen Sie die USDA-Website unten.', 'Demasiadas pesquisas. Tente novamente em alguns minutos ou use o site do USDA abaixo.'],
    selectFood: ['同步同選擇', 'I-sync at piliin', 'Synchroniser et choisir', 'Synchroniseren en kiezen', 'Synchronisieren und auswählen', 'Sincronizar e selecionar'],
    photoDiary: ['相片飲食日誌', 'Talaan ng pagkain na may mga litrato', 'Journal alimentaire avec photos', 'Voedingsdagboek met foto’s', 'Ernährungstagebuch mit Fotos', 'Diário alimentar com fotografias'],
    takePhoto: ['影低餐飯', 'Kunan ng litrato ang pagkain', 'Photographier le repas', 'Maaltijd fotograferen', 'Mahlzeit fotografieren', 'Fotografar a refeição'],
    choosePhoto: ['揀一張現有相片', 'Pumili ng larawan', 'Choisir une photo existante', 'Een bestaande foto kiezen', 'Vorhandenes Foto auswählen', 'Escolher uma fotografia'],
    secondPhoto: ['加張側面相或者剩低嘅食物相（可選）', 'Magdagdag ng litrato mula sa gilid o ng natira (opsyonal)', 'Ajouter une photo de côté ou des restes (facultatif)', 'Een zijfoto of foto van restjes toevoegen (optioneel)', 'Ein Seitenfoto oder Foto der Reste hinzufügen (optional)', 'Adicionar uma fotografia de lado ou das sobras (opcional)'],
    food: ['食咗嘅食物', 'Pagkaing kinain mo', 'Aliment consommé', 'Gegeten voedingsmiddel', 'Verzehrtes Lebensmittel', 'Alimento consumido'],
    preparation: ['煮法同配料', 'Paraan ng paghahanda at mga idinagdag', 'Préparation et ajouts', 'Bereiding en toevoegingen', 'Zubereitung und Zutaten', 'Preparação e adições'],
    foodSource: ['搵 USDA 食物記錄（可選）', 'Hanapin ang rekord ng USDA (opsyonal)', 'Rechercher la fiche USDA (facultatif)', 'USDA-vermelding zoeken (optioneel)', 'USDA-Eintrag suchen (optional)', 'Procurar a ficha do USDA (opcional)'],
    estimatePortion: ['估算份量（可選）', 'Tantiyahin ang dami (opsyonal)', 'Estimer la portion (facultatif)', 'Portie schatten (optioneel)', 'Portion schätzen (optional)', 'Estimar a porção (opcional)'],
    amount: ['確認食咗幾多', 'Kumpirmahin ang dami ng kinain', 'Confirmer la quantité consommée', 'Bevestig de gegeten hoeveelheid', 'Verzehrte Menge bestätigen', 'Confirmar a quantidade consumida'],
    unit: ['單位', 'Yunit', 'Unité', 'Eenheid', 'Einheit', 'Unidade'],
    date: ['日期', 'Petsa', 'Date', 'Datum', 'Datum', 'Data'],
    grams: ['份量（克）', 'Dami sa gramo', 'Portion en grammes', 'Portie in gram', 'Portion in Gramm', 'Porção em gramas'],
    saveMeal: ['確認同儲存', 'Kumpirmahin at i-save', 'Confirmer et enregistrer', 'Bevestigen en opslaan', 'Bestätigen und speichern', 'Confirmar e guardar'],
    save: ['儲存', 'I-save', 'Enregistrer', 'Opslaan', 'Speichern', 'Guardar'],
    saved: ['記錄已儲存喺呢部裝置。', 'Na-save ang tala sa device na ito.', 'Entrée enregistrée sur cet appareil.', 'Invoer opgeslagen op dit apparaat.', 'Eintrag auf diesem Gerät gespeichert.', 'Registo guardado neste dispositivo.'],
    cancel: ['取消', 'Kanselahin', 'Annuler', 'Annuleren', 'Abbrechen', 'Cancelar'],
    edit: ['修改記錄', 'I-edit ang tala', 'Modifier l’entrée', 'Invoer wijzigen', 'Eintrag bearbeiten', 'Editar registo'],
    delete: ['刪除記錄', 'Burahin ang tala', 'Supprimer l’entrée', 'Invoer verwijderen', 'Eintrag löschen', 'Eliminar registo'],
    dailyTotals: ['已確認記錄同每日總計', 'Mga nakumpirmang tala at kabuuan bawat araw', 'Entrées confirmées et totaux quotidiens', 'Bevestigde invoer en dagtotalen', 'Bestätigte Einträge und Tagessummen', 'Registos confirmados e totais diários'],
    noEntries: ['呢日未有記錄。', 'Walang tala para sa petsang ito.', 'Aucune entrée à cette date.', 'Geen invoer voor deze datum.', 'Keine Einträge für dieses Datum.', 'Nenhum registo para esta data.'],
    languageAccess: ['語言支援', 'Mga opsyon sa wika', 'Options de langue', 'Taalopties', 'Sprachoptionen', 'Opções de idioma'],
  };

  // Navigation only: these provisional labels are not medical-content translations.
  const navigation = {
    ja: ['食品を探す', '食事日誌', 'エビデンス記録', '健康状態別', '枠組みと方法', '研究と出典', 'コミュニティと学習'],
    hy: ['Սննդի որոնում', 'Սննդի օրագիր', 'Ապացույցների մատյան', 'Ըստ վիճակի', 'Շրջանակ և մեթոդներ', 'Հետազոտություն և աղբյուրներ', 'Համայնք և ուսուցում'],
    ar: ['استكشاف الأغذية', 'يوميات الطعام', 'سجل الأدلة', 'حسب الحالة', 'الإطار والمنهجية', 'البحث والمصادر', 'المجتمع والتعليم'],
    fa: ['جستجوی غذا', 'دفترچهٔ غذا', 'دفتر شواهد', 'بر اساس وضعیت', 'چارچوب و روش‌ها', 'پژوهش و منابع', 'جامعه و آموزش'],
    he: ['חיפוש מזון', 'יומן מזון', 'יומן ראיות', 'לפי מצב', 'מסגרת ושיטות', 'מחקר ומקורות', 'קהילה ולמידה'],
    hi: ['खाद्य खोज', 'भोजन डायरी', 'साक्ष्य रजिस्टर', 'स्थिति के अनुसार', 'ढाँचा और विधियाँ', 'शोध और स्रोत', 'समुदाय और शिक्षा']
  };
  const navigationKeys = ['explorer', 'journal', 'evidence', 'conditions', 'framework', 'research', 'community'];

  function savedLocale() {
    try {
      const saved = localStorage.getItem(preference);
      return locales.has(saved) ? saved : JSON.parse(localStorage.getItem('nourish-atlas.community.v1.language'));
    } catch {
      return null;
    }
  }

  const address = new URL(location.href);
  const requested = address.searchParams.get('lang');
  const saved = savedLocale();
  let selected = locales.has(requested) ? requested : locales.has(saved) ? saved : 'en';
  const base = () => selected === 'es' ? 'es' : 'en';
  const translate = (key, fallback) => navigation[selected]?.[navigationKeys.indexOf(key)] ?? copy[key]?.[locales.get(selected).column] ?? fallback;
  const originals = new WeakMap();
  const selectors = [];
  const main = document.querySelector('main');
  const pickers = document.querySelectorAll('[data-atlas-language]');
  let notice;

  function paintCopy() {
    for (const element of document.querySelectorAll('[data-atlas-copy]')) {
      const replacement = translate(element.dataset.atlasCopy);
      let previous = originals.get(element);
      if (!replacement) {
        if (previous && element.firstChild === previous.node) element.replaceChildren(...previous.children);
        originals.delete(element);
        continue;
      }
      if (!previous || element.firstChild !== previous.node) {
        previous = {children: [...element.childNodes], node: document.createElement('span')};
        originals.set(element, previous);
        element.replaceChildren(previous.node);
      }
      previous.node.lang = selected;
      previous.node.dir = ['ar', 'fa', 'he'].includes(selected) ? 'rtl' : 'auto';
      previous.node.textContent = replacement;
    }
  }

  function refreshLinks() {
    for (const link of document.querySelectorAll('[data-lang-link],[data-addon-link],[data-guest-entry],[data-guest-link],[data-community-section],[data-atlas-diary-link]')) {
      if (!link.matches('a[href]')) continue;
      const url = new URL(link.href);
      if (url.origin !== location.origin || url.pathname === location.pathname && url.hash && !link.dataset.atlasDiaryLink) continue;
      url.searchParams.set('lang', selected);
      const dateSelector = link.dataset.atlasDiaryLink;
      if (dateSelector) {
        const day = document.querySelector(dateSelector);
        if (day?.value) url.searchParams.set('day', day.value);
      }
      link.href = url.pathname + url.search + url.hash;
    }
  }

  function refresh() {
    paintCopy();
    const language = base();
    for (const element of document.querySelectorAll('main [lang="en"], main [lang="es"], #depth-overlay [lang="en"], #depth-overlay [lang="es"]')) {
      if (!element.closest('[data-atlas-language]')) element.hidden = element.lang !== language;
    }
    const locale = locales.get(selected);
    for (const select of selectors) {
      select.value = selected;
      select.setAttribute('aria-label', selected === 'en' ? 'Language' : locale.label + ' / Language');
    }
    if (notice) {
      notice.hidden = !locale.note;
      notice.lang = locale.column !== undefined ? selected : 'en';
      notice.textContent = locale.note || '';
    }
    refreshLinks();
  }

  function change(locale) {
    if (!locales.has(locale)) return;
    selected = locale;
    document.documentElement.lang = base();
    try { localStorage.setItem(preference, selected); } catch {}
    const url = new URL(location.href);
    if (url.searchParams.has('lang')) {
      url.searchParams.set('lang', selected);
      history.replaceState(history.state, '', url);
    }
    document.dispatchEvent(new Event('atlas-language-change'));
    refresh();
    document.dispatchEvent(new Event('atlas-addon-language'));
  }

  window.atlasLanguage = {numberLocale: () => selected === 'und-IN' || selected === 'nah' ? 'en' : selected === 'yue-Hant' ? 'zh-Hant-HK' : selected, base, current: () => selected, text: translate, refresh, refreshLinks};
  document.documentElement.lang = base();
  if (locales.has(requested)) {
    try { localStorage.setItem(preference, selected); } catch {}
  }
  for (const picker of pickers) {
    const select = document.createElement('select');
    select.className = 'atlas-language-select';
    for (const [code, locale] of locales) {
      const option = document.createElement('option');
      option.value = code;
      option.lang = ['nah', 'sa', 'und-IN'].includes(code) ? 'en' : code;
      option.dir = 'auto';
      option.textContent = locale.name;
      select.append(option);
    }
    select.addEventListener('change', () => change(select.value));
    picker.append(select);
    selectors.push(select);
  }
  if (main && selectors.length) {
    notice = document.createElement('p');
    notice.className = 'atlas-language-note';
    notice.setAttribute('role', 'status');
    if (main.firstElementChild?.matches('header')) main.firstElementChild.after(notice);
    else main.prepend(notice);
  }

  document.addEventListener('DOMContentLoaded', refresh, {once: true});
  document.addEventListener('change', event => {
    if (event.target.matches('input[type="date"]')) refreshLinks();
  });
  document.addEventListener('focusin', event => {
    if (event.target.matches('[data-atlas-diary-link]')) refreshLinks();
  });
  refresh();
})();
