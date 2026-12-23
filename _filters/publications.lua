-- Generate publication entries and the coauthor directory from page metadata.
-- No additional runtime or build dependencies beyond Quarto/Pandoc.
local text = pandoc.utils.stringify

local function escape_html(value)
  return (value:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
    :gsub('"', "&quot;"):gsub("'", "&#39;"))
end

local function paragraph(class, inlines)
  return pandoc.Div({pandoc.Para(inlines)}, pandoc.Attr("", {class}))
end

-- Keep accents in the displayed name, but sort Göring before Gortler, etc.
local function sort_key(name)
  local key = pandoc.text.lower(name:match("%S+$") or name) .. " " .. pandoc.text.lower(name)
  for from, to in pairs({["ä"]="a", ["ö"]="o", ["ü"]="u", ["ß"]="ss",
    ["é"]="e", ["è"]="e", ["ç"]="c", ["á"]="a", ["í"]="i", ["ñ"]="n"}) do
    key = key:gsub(from, to)
  end
  return key
end

local function filters(topics)
  local html = {[[<div id="publication-filters" hidden>
    <div class="publication-search-row">
      <label for="publication-search" class="visually-hidden">Search publications</label>
      <input id="publication-search" class="form-control" type="search" placeholder="Search publications…">
    </div>
    <div class="publication-topics" role="group" aria-label="Filter by topic">
      <button type="button" class="publication-topic" data-topic="" aria-pressed="true">All topics</button>]]}
  for _, topic in ipairs(topics) do
    local escaped = escape_html(topic)
    html[#html + 1] = '<button type="button" class="publication-topic" data-topic="' ..
      escaped .. '" aria-pressed="false">' .. escaped .. '</button>'
  end
  html[#html + 1] = [[</div>
    <p id="publication-results" role="status" aria-live="polite" hidden></p>
  </div>]]
  return pandoc.RawBlock("html", table.concat(html, "\n"))
end

function Pandoc(doc)
  local publications = assert(doc.meta.publications, "Missing publications.yml data")
  local directory = assert(doc.meta.coauthors, "Missing coauthors.yml data")
  local author_names, topic_names = {}, {}
  local entries = pandoc.List()

  local function author_link(author)
    local name = text(author)
    local url = directory[name]
    if url and text(url) ~= "" then
      return pandoc.Link(author, text(url))
    end
    return author
  end

  for _, publication in ipairs(publications) do
    local title = assert(publication.title, "Publication missing title")
    local title_line = pandoc.Inlines({pandoc.Strong(title)})
    local tags, search_text = {}, {text(title)}
    for _, tag in ipairs(publication.tags or {}) do
      local topic = text(tag)
      topic_names[topic] = true
      tags[#tags + 1] = topic
      search_text[#search_text + 1] = topic
      local escaped = escape_html(topic)
      title_line:extend({pandoc.Space(), pandoc.RawInline("html",
        '<button type="button" class="entry-topic-badge" data-topic="' ..
        escaped .. '" aria-pressed="false" disabled>' .. escaped .. '</button>')})
    end
    local blocks = pandoc.List({paragraph("publication-title", title_line)})
    if publication.coauthors and #publication.coauthors > 0 then
      local names = pandoc.Inlines({pandoc.Str("with"), pandoc.Space()})
      for i, author in ipairs(publication.coauthors) do
        local name = text(author)
        author_names[name] = author
        search_text[#search_text + 1] = name
        if i > 1 then
          if i == #publication.coauthors then
            names:extend({pandoc.Space(), pandoc.Str("and"), pandoc.Space()})
          else
            names:extend({pandoc.Str(","), pandoc.Space()})
          end
        end
        local link = author_link(author)
        if pandoc.utils.type(link) == "Inlines" then
          names:extend(link)
        else
          names:insert(link)
        end
      end
      blocks:insert(paragraph("publication-authors", names))
    end

    if publication.journal then
      search_text[#search_text + 1] = text(publication.journal)
      blocks:insert(paragraph("publication-journal", {pandoc.Emph(publication.journal)}))
    end
    for _, field in ipairs({"note", "award"}) do
      if publication[field] then
        blocks:insert(paragraph("publication-" .. field, publication[field]))
      end
    end

    local links = pandoc.Inlines({})
    local function add_link(label, url)
      local item = pandoc.Inlines({})
      if #links > 0 then
        item:insert(pandoc.Span({pandoc.Str("•")},
          pandoc.Attr("", {"publication-link-separator"}, {["aria-hidden"] = "true"})))
      end
      item:insert(pandoc.Link(label, url))
      links:insert(pandoc.Span(item, pandoc.Attr("", {"publication-link-item"})))
    end
    if publication.arxiv then
      add_link("arXiv", "https://arxiv.org/abs/" .. text(publication.arxiv))
    end
    for _, link in ipairs(publication.links or {}) do
      add_link(link.label, text(link.url))
    end
    if #links > 0 then
      blocks:insert(paragraph("publication-links", links))
    end

    entries:insert(pandoc.Div(blocks, pandoc.Attr("", {"publication-entry"}, {
      ["data-topics"] = table.concat(tags, "|"),
      ["data-search"] = table.concat(search_text, " ")
    })))
  end

  local topics = {}
  for topic in pairs(topic_names) do topics[#topics + 1] = topic end
  table.sort(topics)
  entries:insert(1, filters(topics))
  entries:insert(pandoc.RawBlock("html", '<p id="publication-empty" hidden>No publications match your search.</p>'))

  local authors = {}
  for name in pairs(author_names) do authors[#authors + 1] = name end
  table.sort(authors, function(a, b) return sort_key(a) < sort_key(b) end)
  local items = pandoc.List()
  for _, name in ipairs(authors) do
    local link = author_link(author_names[name])
    local inlines = pandoc.utils.type(link) == "Inlines" and link or {link}
    items:insert({pandoc.Plain(inlines)})
  end

  -- These are the two placeholders in publications.qmd.
  return doc:walk({
    Div = function(div)
      if div.identifier == "publications-list" then
        div.content = entries
        return div
      elseif div.identifier == "coauthors-list" then
        div.content = {pandoc.BulletList(items)}
        return div
      end
    end
  })
end
