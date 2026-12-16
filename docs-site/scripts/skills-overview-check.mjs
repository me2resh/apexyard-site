// #307: checks the "All skills" overview page.
// The page sidebar also links every skill, so the check reads only the links
// inside the page's tables. A link in the sidebar does not count.

// Return the hrefs of the links inside the <table> elements of the HTML.
export function tableLinks(html) {
  const links = new Set();
  for (const table of html.match(/<table[\s\S]*?<\/table>/g) || []) {
    for (const m of table.matchAll(/<a\s[^>]*href="([^"]+)"/g)) links.add(m[1]);
  }
  return links;
}

// Return one problem for each skill slug that the overview table does not link.
export function overviewProblems(html, slugs) {
  const links = tableLinks(html);
  return slugs.filter((slug) => !links.has(`/docs/${slug}`)).map((slug) => `the overview table does not link ${slug}.`);
}
