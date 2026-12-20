// Both lists are static; filtering also hides title/year groups with no matches.
(() => {
  const filters = document.getElementById("talk-filters");
  if (!filters) return;
  const search = document.getElementById("talk-search");
  const results = document.getElementById("talk-results");
  const empty = document.getElementById("talk-empty");
  const topics = [...filters.querySelectorAll(".talk-topic")];
  const buttons = [...filters.querySelectorAll(".talk-view-button")];
  const views = {
    year: document.getElementById("talks-by-year"),
    title: document.getElementById("talks-by-title")
  };
  const normalize = value => value.toLocaleLowerCase().normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "").replace(/ß/g, "ss");
  const presentations = Object.fromEntries(Object.entries(views).map(([key, view]) => [key,
    [...view.querySelectorAll(".talk-presentation")].map(row => ({
      row, searchable: normalize(row.dataset.search), tags: row.dataset.topics.split("|")
    }))
  ]));
  let selected = "";
  let mode = "year";

  function update() {
    const words = normalize(search.value.trim()).split(/\s+/).filter(Boolean);
    Object.entries(views).forEach(([key, view]) => { view.hidden = key !== mode; });
    const view = views[mode];
    let count = 0;
    presentations[mode].forEach(({row, searchable, tags}) => {
      const match = (!selected || tags.includes(selected)) && words.every(word => searchable.includes(word));
      row.hidden = !match;
      if (match) count++;
    });
    view.querySelectorAll(".talk-entry, .talk-year").forEach(group => {
      group.hidden = !group.querySelector(".talk-presentation:not([hidden])");
    });
    const filtered = Boolean(words.length || selected);
    results.hidden = !filtered;
    results.textContent = filtered ? `${count} matching presentation${count === 1 ? "" : "s"}` : "";
    empty.hidden = count !== 0;
  }

  topics.forEach(button => button.addEventListener("click", () => {
    selected = button.dataset.topic === selected ? "" : button.dataset.topic;
    topics.forEach(topic => topic.setAttribute("aria-pressed", String(topic.dataset.topic === selected)));
    update();
  }));
  buttons.forEach(button => button.addEventListener("click", () => {
    mode = button.dataset.view;
    buttons.forEach(item => item.setAttribute("aria-pressed", String(item.dataset.view === mode)));
    update();
  }));
  search.addEventListener("input", update);
  filters.hidden = false;
  update();
})();
