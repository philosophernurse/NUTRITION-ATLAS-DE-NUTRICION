'use strict';
(() => {
  const list = document.getElementById('recipe-list');
  const count = document.getElementById('recipe-count');
  const search = document.getElementById('recipe-search');
  const category = document.getElementById('recipe-category');
  let recipes = [];
  let loadFailed = false;
  const language = () => window.atlasLanguage?.base() === 'es' ? 'es' : 'en';
  const text = (es, en) => language() === 'es' ? es : en;
  const normalize = value => String(value).normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase();
  const element = (tag, value, className) => {
    const node = document.createElement(tag);
    if (value !== undefined) node.textContent = value;
    if (className) node.className = className;
    return node;
  };
  const categories = {
    cold: ['Bebida fría', 'Cold beverage'],
    hot: ['Atole / bebida caliente', 'Atole / hot beverage'],
    stew: ['Guisado', 'Stew']
  };

  function render() {
    document.title = text('Recetas tradicionales', 'Traditional recipes') + ' | Nourish Atlas';
    list.replaceChildren();
    if (loadFailed) {
      count.textContent = text('No se pudo cargar el recetario. Recargue la página o descargue el JSON.', 'Could not load recipes. Reload the page or download the JSON.');
      return;
    }
    const query = normalize(search.value.trim());
    const visible = recipes.filter(recipe =>
      (category.value === 'all' || recipe.category === category.value) &&
      normalize([recipe.name.es, recipe.name.en, ...recipe.ingredients.map(i => i.name)].join(' ')).includes(query)
    );
    count.textContent = text(`${visible.length} de ${recipes.length} recetas`, `${visible.length} of ${recipes.length} recipes`);
    if (!visible.length) list.append(element('p', text('No hay recetas que coincidan. Cambie la búsqueda o categoría.', 'No matching recipes. Try another search or category.')));
    for (const recipe of visible) {
      const card = element('article', undefined, 'recipe-card');
      const kind = categories[recipe.category];
      card.id = recipe.id;
      card.append(element('p', `${String(recipe.number).padStart(2, '0')} / ${kind ? text(...kind) : recipe.category}`, 'eyebrow'));
      card.append(element('h2', recipe.name[language()]));
      const alternate = element('p', recipe.name[language() === 'es' ? 'en' : 'es'], 'alternate');
      alternate.lang = language() === 'es' ? 'en' : 'es';
      card.append(alternate, element('p', text('Borrador · Pendiente de confirmar', 'Draft · Pending confirmation'), 'badge'));
      const details = element('details');
      details.append(element('summary', text('Ver ingredientes y preparación', 'View ingredients and preparation')));
      details.append(element('h3', text('Ingredientes indicados (nombres originales en inglés)', 'Listed ingredients (original English names)')));
      const ingredients = element('ul');
      for (const ingredient of recipe.ingredients) {
        const row = element('li');
        const name = element('span', ingredient.name);
        name.lang = 'en';
        row.append(name, document.createTextNode(' — ' + (ingredient.amount === null ? text('cantidad sin especificar', 'amount unspecified') : String(ingredient.amount))));
        ingredients.append(row);
      }
      details.append(ingredients, element('h3', text('Preparación del borrador', 'Draft preparation')));
      const steps = element('ol');
      for (const step of recipe.preparation[language()]) steps.append(element('li', step));
      details.append(steps);
      if (recipe.notes) {
        details.append(element('h3', text('Notas y precauciones originales (inglés)', 'Original notes and precautions')));
        const notes = element('p', recipe.notes, 'safety');
        notes.lang = 'en';
        details.append(notes);
      }
      details.append(element('p', text('Porciones: sin especificar. Nutrición: no calculada. Se requieren pesos exactos, rendimiento, colado y tamaño de porción para verificar con USDA FoodData Central.', 'Servings: unspecified. Nutrition: not calculated. Exact weights, yield, straining and portion size are required for USDA FoodData Central verification.'), 'limits'));
      details.append(element('small', recipe.id));
      card.append(details);
      list.append(card);
    }
  }
  search.addEventListener('input', render);
  category.addEventListener('change', render);
  document.addEventListener('atlas-addon-language', render);
  async function load() {
    try {
      const response = await fetch('/static/recipes.json');
      if (!response.ok) throw new Error('Recipe data unavailable');
      const data = await response.json();
      if (!Array.isArray(data.recipes)) throw new Error('Invalid recipe collection');
      recipes = data.recipes;
    } catch {
      loadFailed = true;
    } finally {
      list.setAttribute('aria-busy', 'false');
      render();
    }
  }
  load();
})();
