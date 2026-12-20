// Filter the statically rendered list; all entries are visible without JavaScript.
(() => {
  const filters = document.getElementById("publication-filters");
  if (!filters) return;
  const search = document.getElementById("publication-search");
  const results = document.getElementById("publication-results");
  const empty = document.getElementById("publication-empty");
  const topics = [...filters.querySelectorAll(".publication-topic")];
  const entries = [...document.querySelectorAll("#publications-list .publication-entry")];
  const normalize = value => value.toLocaleLowerCase().normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "").replace(/ß/g, "ss");
  const searchable = entries.map(entry => normalize(entry.dataset.search));
  let selected = "";

  function update() {
    const words = normalize(search.value.trim()).split(/\s+/).filter(Boolean);
    let count = 0;
    entries.forEach((entry, i) => {
      const match = (!selected || entry.dataset.topics.split("|").includes(selected))
        && words.every(word => searchable[i].includes(word));
      entry.hidden = !match;
      if (match) count++;
    });
    const filtered = Boolean(words.length || selected);
    results.hidden = !filtered;
    results.textContent = filtered ? `${count} matching publication${count === 1 ? "" : "s"}` : "";
    empty.hidden = count !== 0;
  }

  topics.forEach(button => button.addEventListener("click", () => {
    selected = button.dataset.topic === selected ? "" : button.dataset.topic;
    topics.forEach(topic => topic.setAttribute("aria-pressed", String(topic.dataset.topic === selected)));
    update();
  }));
  search.addEventListener("input", update);
  filters.hidden = false;
  update();
})();
