-- Generate both views from the same data. The year view works without JavaScript.
local text = pandoc.utils.stringify
local months = {"January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"}

local function escape_html(value)
  return (value:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
    :gsub('"', "&quot;"):gsub("'", "&#39;"))
end

local function paragraph(class, inlines)
  return pandoc.Div({pandoc.Para(inlines)}, pandoc.Attr("", {class}))
end

local function filters(topics)
  local html = {[[<div id="talk-filters" hidden>
    <div class="talk-search-row">
      <label for="talk-search" class="visually-hidden">Search talks</label>
      <input id="talk-search" class="form-control" type="search" placeholder="Search talks…">
      <div class="talk-view-switch" role="group" aria-label="Group talks by">
        <button type="button" class="talk-view-button" data-view="year" aria-pressed="true">By year</button>
        <button type="button" class="talk-view-button" data-view="title" aria-pressed="false">By title</button>
      </div>
    </div>
    <div class="talk-topics" role="group" aria-label="Filter by topic">
      <button type="button" class="talk-topic" data-topic="" aria-pressed="true">All topics</button>]]}
  for _, topic in ipairs(topics) do
    local escaped = escape_html(topic)
    html[#html + 1] = '<button type="button" class="talk-topic" data-topic="' ..
      escaped .. '" aria-pressed="false">' .. escaped .. '</button>'
  end
  html[#html + 1] = [[</div>
    <p id="talk-results" role="status" aria-live="polite" hidden></p>
  </div>]]
  return pandoc.RawBlock("html", table.concat(html, "\n"))
end

local function presentation(row, include_year)
  local item = row.item
  local blocks = pandoc.List()
  local venue = pandoc.Inlines({})
  if item.event then venue:extend(item.event) end
  if item.institution then
    if #venue > 0 then venue:extend({pandoc.Str(","), pandoc.Space()}) end
    venue:extend(item.institution)
  end
  if #venue > 0 then
    blocks:insert(paragraph("talk-venue", {pandoc.Emph(venue)}))
  end

  local day = row.day
  local date_label = day and (day .. (include_year and (", " .. row.year) or ""))
    or (include_year and row.year or nil)
  if date_label then
    blocks:insert(paragraph("talk-date", {pandoc.Str(date_label)}))
  end

  local links = pandoc.Inlines({})
  local function add_link(label, url)
    local inlines = pandoc.Inlines({})
    if #links > 0 then
      inlines:insert(pandoc.Span({pandoc.Str("•")},
        pandoc.Attr("", {"talk-link-separator"}, {["aria-hidden"] = "true"})))
    end
    inlines:insert(pandoc.Link(label, text(url)))
    links:insert(pandoc.Span(inlines, pandoc.Attr("", {"talk-link-item"})))
  end
  if item.slides then add_link("Slides", item.slides) end
  if item.video then add_link("Video", item.video) end
  for _, link in ipairs(item.links or {}) do add_link(link.label, link.url) end
  if #links > 0 then blocks:insert(paragraph("talk-links", links)) end

  local search = {text(row.talk.title), row.year, row.date, row.day or "", table.concat(row.tags, " ")}
  for _, field in ipairs({"event", "institution"}) do
    if item[field] then search[#search + 1] = text(item[field]) end
  end
  return pandoc.Div(blocks, pandoc.Attr("", {"talk-presentation"}, {
    ["data-search"] = table.concat(search, " "),
    ["data-topics"] = table.concat(row.tags, "|")
  }))
end

local function entry(rows, include_year)
  local title_line = pandoc.Inlines({pandoc.Strong(rows[1].talk.title)})
  local seen_tags = {}
  for _, row in ipairs(rows) do
    for _, topic in ipairs(row.tags) do
      if not seen_tags[topic] then
        seen_tags[topic] = true
        local escaped = escape_html(topic)
        title_line:extend({pandoc.Space(), pandoc.RawInline("html",
          '<button type="button" class="entry-topic-badge" data-topic="' ..
          escaped .. '" aria-pressed="false" disabled>' .. escaped .. '</button>')})
      end
    end
  end
  local blocks = pandoc.List({paragraph("talk-title", title_line)})
  for _, row in ipairs(rows) do blocks:insert(presentation(row, include_year)) end
  return pandoc.Div(blocks, pandoc.Attr("", {"talk-entry"}))
end

-- Group already-sorted rows by title, preserving the first (latest) occurrence.
local function group_titles(rows, include_year)
  local groups, by_title = {}, {}
  for _, row in ipairs(rows) do
    local key = text(row.talk.title)
    if not by_title[key] then
      by_title[key] = {}
      groups[#groups + 1] = by_title[key]
    end
    table.insert(by_title[key], row)
  end
  local blocks = pandoc.List()
  for _, group in ipairs(groups) do blocks:insert(entry(group, include_year)) end
  return blocks
end

function Pandoc(doc)
  local talks = assert(doc.meta.talks, "Missing talks.yml data")
  local topics, topic_set, rows = {}, {}, {}
  for _, talk in ipairs(talks) do
    assert(talk.title, "Talk missing title")
    assert(talk.presentations and #talk.presentations > 0, "Talk missing presentations: " .. text(talk.title))
    local tags = {}
    for _, tag in ipairs(talk.tags or {}) do
      local name = text(tag)
      tags[#tags + 1] = name
      if not topic_set[name] then
        topics[#topics + 1] = name
        topic_set[name] = true
      end
    end
    for _, item in ipairs(talk.presentations) do
      local date = text(assert(item.date, "Talk presentation missing date"))
      local year, month, day = date:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
      local display_day
      if year then
        assert(months[tonumber(month)] and tonumber(day) >= 1 and tonumber(day) <= 31,
          "Invalid talk date: " .. date)
        display_day = months[tonumber(month)] .. " " .. tonumber(day)
      else
        year = assert(date:match("^(%d%d%d%d)$"), "Use YYYY or YYYY-MM-DD: " .. date)
      end
      rows[#rows + 1] = {talk = talk, item = item, tags = tags, year = year,
        date = date, day = display_day, order = #rows + 1,
        -- Undated presentations come first in their year, in source order.
        sort_date = display_day and date or (year .. "-99-99")}
    end
  end
  table.sort(topics)
  table.sort(rows, function(a, b)
    if a.sort_date ~= b.sort_date then return a.sort_date > b.sort_date end
    return a.order < b.order
  end)

  local years, by_year = {}, {}
  for _, row in ipairs(rows) do
    if not by_year[row.year] then
      by_year[row.year] = {}
      years[#years + 1] = row.year
    end
    table.insert(by_year[row.year], row)
  end
  local year_blocks = pandoc.List()
  for _, year in ipairs(years) do
    local blocks = pandoc.List({pandoc.Header(2, year, pandoc.Attr("talk-year-" .. year, {"talk-year-heading"}))})
    blocks:extend(group_titles(by_year[year], false))
    year_blocks:insert(pandoc.Div(blocks, pandoc.Attr("", {"talk-year"})))
  end

  return doc:walk({Div = function(div)
    if div.identifier == "talks-list" then
      div.content = pandoc.List({filters(topics),
        pandoc.Div(year_blocks, pandoc.Attr("talks-by-year", {"talk-view"})),
        pandoc.Div(group_titles(rows, true), pandoc.Attr("talks-by-title", {"talk-view"}, {hidden = "hidden"})),
        pandoc.RawBlock("html", '<p id="talk-empty" hidden>No talks match your search.</p>')})
      return div
    end
  end})
end
