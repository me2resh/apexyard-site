// #327: put each skill page into one job group for the Skills section.
// sync-content.mjs calls these functions. They read no files, so the tests
// can call them with sample data.

const BASE = '/docs';

// The skill folder name of a skill page slug: reference/skills/c4 -> c4.
const nameOf = (slug) => slug.split('/').pop();

// Group the skill pages by job.
//   pages   the kept skill pages: { slug, title, description }. No overview page.
//   jobs    SKILL_JOBS from content-map.mjs.
//   other   OTHER_SKILLS from content-map.mjs.
//   all     every skill name at the tag, also the names that a filter removed.
// Returns { groups, warnings, errors }. Each group is a job with `links`.
// The "Other skills" group is in the list only when it holds a skill.
export function groupByJob(pages, jobs, other, all = pages.map((p) => nameOf(p.slug))) {
  const byName = new Map(pages.map((p) => [nameOf(p.slug), p]));
  const known = new Set(all);
  const placed = new Map();
  const warnings = [];
  const errors = [];
  const groups = jobs.map(({ skills, ...job }) => {
    const links = [];
    for (const [name, gives, when] of skills) {
      if (placed.has(name)) {
        errors.push(`the job map puts ${name} in ${placed.get(name)} and in ${job.title}. Keep it in one job.`);
        continue;
      }
      placed.set(name, job.title);
      const page = byName.get(name);
      if (page) links.push({ slug: page.slug, title: page.title, description: page.description, gives, when });
      else if (!known.has(name)) warnings.push(`the job map lists ${name} in ${job.title}, but the tag has no such skill. Remove it from SKILL_JOBS in content-map.mjs.`);
    }
    return { ...job, links };
  });
  const rest = pages.filter((p) => !placed.has(nameOf(p.slug)));
  for (const p of rest) warnings.push(`the skill ${nameOf(p.slug)} has no job, so it goes into "${other.title}". Add it to SKILL_JOBS in content-map.mjs.`);
  if (rest.length) groups.push({ ...other, links: rest.map((p) => ({ slug: p.slug, title: p.title, description: p.description, gives: p.description, when: 'The job map does not list this skill yet.' })) });
  return { groups: groups.filter((g) => g.links.length), warnings, errors };
}

const cell = (s) => String(s).replace(/\|/g, '\\|').replace(/\s+/g, ' ').trim();

// The Markdown tables of the "Pick a skill for the job" page: one heading
// and one table for each job group.
export function jobTables(groups) {
  const lines = [];
  for (const g of groups) {
    lines.push(`## ${g.title}`, '', g.summary, '', '| Skill | What it gives you | When to use it |', '| --- | --- | --- |');
    for (const l of g.links) lines.push(`| [\`${l.title}\`](${BASE}/${l.slug}) | ${cell(l.gives)} | ${cell(l.when)} |`);
    lines.push('');
  }
  return lines;
}

// Problems with the job links in nav.json: a skill page with no link, a skill
// page with two links, or a link to a page that is not a skill page.
export function jobLinkProblems(skillSlugs, jobGroups) {
  const problems = [];
  const count = new Map(skillSlugs.map((s) => [s, 0]));
  for (const g of jobGroups) {
    for (const l of g.links) {
      if (!count.has(l.slug)) problems.push(`the ${g.title} group links ${l.slug}, which is not a skill page.`);
      else count.set(l.slug, count.get(l.slug) + 1);
    }
  }
  for (const [slug, n] of count) {
    if (n === 0) problems.push(`no job group links ${slug}.`);
    if (n > 1) problems.push(`${n} job groups link ${slug}. Each skill must be in one job.`);
  }
  return problems;
}
