// Both lists are static; filtering also hides title/year groups with no matches.
(() => {
  const filters = document.getElementById("talk-filters");
  if (!filters) return;
  const search = document.getElementById("talk-search");
  const results = document.getElementById("talk-results");
  const empty = document.getElementById("talk-empty");
  const topics = [...filters.querySelectorAll(".talk-topic")];
  const badges = [...document.querySelectorAll("#talks-list .entry-topic-badge")];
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

  function selectTopic(topic) {
    selected = topic === selected ? "" : topic;
    [...topics, ...badges].forEach(button =>
      button.setAttribute("aria-pressed", String(button.dataset.topic === selected)));
    update();
  }

  topics.forEach(button => button.addEventListener("click", () => selectTopic(button.dataset.topic)));
  badges.forEach(button => {
    button.disabled = false;
    button.addEventListener("click", () => {
      selectTopic(button.dataset.topic);
      // Reveal the active filter and give focus a stable home when entries disappear.
      topics.find(topic => topic.dataset.topic === selected)?.focus();
    });
  });
  buttons.forEach(button => button.addEventListener("click", () => {
    mode = button.dataset.view;
    buttons.forEach(item => item.setAttribute("aria-pressed", String(item.dataset.view === mode)));
    update();
  }));
  search.addEventListener("input", update);
  filters.hidden = false;
  update();
})();
