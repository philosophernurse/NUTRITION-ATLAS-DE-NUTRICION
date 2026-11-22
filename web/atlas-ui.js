'use strict';
(() => {
const navLabels={foods:{en:'Food Explorer',es:'Explorar alimentos'},journal:{en:'Food Journal',es:'Diario de alimentos'},evidence:{en:'Evidence Ledger',es:'Registro de evidencia'},conditions:{en:'By condition',es:'Por condición'},governance:{en:'Research & Sources',es:'Investigación y fuentes'}};
navLabels.herbs = {en: 'Herbs and evidence', es: 'Hierbas y evidencia'};
navLabels['diagnostic-labs'] = {en: 'Diagnostic and lab references', es: 'Referencias diagnósticas y de laboratorio'};
const guides = {
  herbs: {tab: 'foods', id: 'herbEvidenceGuide'},
  'diagnostic-labs': {tab: 'conditions', id: 'diagnosticLabGuide'}
};
navLabels.framework = {en: 'Framework & Methods', es: 'Marco y métodos'};
const communityLinks = document.querySelectorAll('[data-community-section]');

function updateCommunityLinks(lang) {
  for (const link of communityLinks) {
    const section = link.dataset.communitySection;
    link.href = '/static/community.html?lang=' + (window.atlasLanguage?.current() ?? lang) + (section ? '#' + section : '');
  }
}
navLabels.community = {en: 'Community & Teaching', es: 'Comunidad y enseñanza'};
const allowed=Object.keys(navLabels);
const sidebar=document.getElementById('atlasSidebar');
const menu=document.getElementById('mobileMenu');
const allButtons=[...document.querySelectorAll('[data-route]')];
let current=allowed.includes(location.hash.slice(1))?location.hash.slice(1):'foods';
function language(){return document.documentElement.lang==='es'?'es':'en';}
function repaint(){const lang=language();updateCommunityLinks(lang);document.querySelectorAll('[data-en][data-es]').forEach(el=>{el.textContent=el.dataset[lang];});allButtons.forEach(b=>{const tab=b.dataset.route;b.classList.toggle('active',tab===current);if(b.classList.contains('nav-item')){if(tab===current)b.setAttribute('aria-current','page');else b.removeAttribute('aria-current');}});const crumb=document.getElementById('crumb');if(crumb){
  crumb.textContent=navLabels[current][lang];
  const key={foods:'explorer',journal:'journal',evidence:'evidence',conditions:'conditions',framework:'framework',governance:'research',community:'community'}[current];
  if(key)crumb.dataset.atlasCopy=key;
  else delete crumb.dataset.atlasCopy;
}window.atlasLanguage?.refresh();}
const workspace = document.getElementById('workspace');
function showCurrentRoute() {
  if (!workspace || workspace.classList.contains('hidden')) return;
  const guide = guides[current];
  const tab = guide?.tab ?? current;
  document.querySelector('.tabs button[data-tab="' + tab + '"]')?.click();
  if (!guide) return;
  const details = document.getElementById(guide.id);
  if (!details) return;
  details.open = true;
  requestAnimationFrame(() => {
    if (guides[current] === guide) details.scrollIntoView({block: 'start'});
  });
}
function navigate(route) {
  if (!allowed.includes(route)) return;
  current = route;
  history.replaceState(null, '', '#' + route);
  repaint();
  showCurrentRoute();
  sidebar?.classList.remove('open');
  menu?.setAttribute('aria-expanded', 'false');
}
allButtons.forEach(b=>b.addEventListener('click',()=>navigate(b.dataset.route)));
menu?.addEventListener('click',()=>{const isOpen=sidebar?.classList.toggle('open');menu.setAttribute('aria-expanded',String(!!isOpen));});
document.addEventListener('keydown',e=>{if(e.key==='Escape'){sidebar?.classList.remove('open');menu?.setAttribute('aria-expanded','false');}});
document.addEventListener('atlas-language-change', repaint);
window.addEventListener('hashchange',()=>navigate(location.hash.slice(1)));
if (workspace) new MutationObserver(showCurrentRoute).observe(workspace, {attributes: true, attributeFilter: ['class']});
repaint();
if (guides[current]) showCurrentRoute();
})();