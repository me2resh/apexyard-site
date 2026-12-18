// Human-facing content for the skill and role pages (#319, AgDR-0026).
//
// A SKILL.md or a role file is a set of instructions for an agent. A reader
// of the docs needs a smaller part: what the skill or role does, when to use
// it, how to run it and what it gives. This module keeps that part.
//
// The rules use an allowlist. The sync keeps only the sections that this
// file names. A new section in a framework release does not show until a
// person adds its name here. So the rules fail closed.
//
// Inside a kept section the sync also removes:
//   - shell code blocks (the agent runs them; a usage block has no language)
//   - sub-sections with an agent heading, for example "### Step 2"
//   - lines that give an instruction to the agent (AGENT_LINES)
//   - links to internal agent files (the link text stays)
//
// A fenced block that a figure in content-map.mjs FIGURES targets is kept,
// even when its section is removed. It moves to an "Example output" (skill)
// or "Examples" (role) section, so each figure still has its target.
//
// agentTextProblems() is the regression check. scripts/check-human-pages.mjs
// runs it on each synced skill and role page.

// ---------------------------------------------------------------- rules

// Skill sections to keep. Each pattern matches the plain heading text:
// lower case, no backticks, no text in parentheses.
export const SKILL_SECTIONS = [
  /^usage$/,
  /^options$/,
  /^flags$/,
  /^filters$/,
  /^status values$/,
  /^what it shows$/,
  /^output$/,
  /^output (format|location|shape)$/,
  /^portfolio output$/,
  /^examples?$/,
  /^(end-to-end )?worked example$/,
  /^when (not )?to (use|invoke)( this| it| this skill)?$/,
  /^when this runs$/,
  /^related( skills)?$/,
  /^see also$/,
  /^out of scope$/,
  /^what this skill does not do$/,
  /^glossary$/,
  /^escape hatch$/,
  /^subcommands$/,
  /^briefing mode$/,
  /^verbose mode$/,
  /^verdict logic$/,
  /^deep-dive companions$/,
];

// Sections to keep for one skill only. A generic "Modes" section is agent
// routing in most skills, so it is not in SKILL_SECTIONS.
export const SKILL_SECTIONS_FOR = {
  'split-portfolio': [/^modes$/],
};

// Role sections to keep. The sync adds "When it starts" from the activation
// table in .claude/rules/role-triggers.md.
export const ROLE_SECTIONS = [/^responsibilities$/, /^interfaces$/, /^handoffs$/];

// Code block languages that hold commands for the agent.
export const SHELL_LANGS = ['bash', 'sh', 'shell', 'zsh', 'console', 'shellsession', 'powershell', 'ps1'];

// Sub-section headings inside a kept section that hold agent steps.
export const AGENT_HEADINGS = [
  /^step\b/i,
  /^\d+[a-z]?[.):]\s/i,
  /^process\b/i,
  /^rules?\b/i,
  /^path resolution\b/i,
  /^implementation\b/i,
  /^(can|cannot) do\b/i,
  /^capabilities\b/i,
  /^identity\b/i,
  /^activation mode\b/i,
];

// Lines that give an instruction to the agent, or name the hook and marker
// plumbing. The sync removes each matching line from a kept section. The
// check fails when one comes back.
export const AGENT_LINES = [
  { name: 'writing standard reference', re: /\.claude\/rules\/writing-standard\.md|controlled technical writing profile/i },
  { name: 'writing rule instruction', re: /^\s*(?:[-*]\s+)?Writing: read\b/ },
  { name: 'agent question tool', re: /\bAskUserQuestion\b/ },
  { name: 'hook event name', re: /\b(?:PreToolUse|PostToolUse|UserPromptSubmit)\b/ },
  { name: 'session marker path', re: /\.claude\/session\// },
  { name: 'skill argument variable', re: /\$ARGUMENTS\b/ },
  { name: 'marker rule', re: /\b(?:write|writes|clear|clears|refresh|refreshes|copy|move|touch)\s+(?:the\s+|an?\s+|its\s+|this\s+)?(?:[\w-]+\s+){0,2}marker\b/i },
  { name: 'prompt to the agent', re: /^\s*(?:[-*]\s+)?You are (?:a|an|the)\b/ },
  { name: 'rule for the agent', re: /^\s*(?:[-*]\s+|\d+\.\s+)?(?:\*\*)?(?:Do not|Do NOT(?! use\b)|Don't|Never|Always|Stop)\b/ },
  { name: 'agent reference', re: /^\s*(?:[-*]\s+)?The agent\b|\bthe agent's\b/ },
  { name: 'operator reference', re: /\b(?:ask|tell|prompt|show|confirm with|wait for) the (?:operator|user)\b/i },
  { name: 'approval file write', re: /\bwrites?\s+`[^`]*\.approved`/ },
  { name: 'output instruction', re: /^(?:Capture|Render|Treat|Give each|Keep (?:it|all)|Run the (?:helper|script)|Run sections|Include section|Mark an?|Surface anything)\b/ },
];

// Sentences that give an instruction to the agent. The sync removes each
// matching sentence from a prose line and keeps the rest of the line. The
// check fails when one comes back. A sentence starts after ". ", "! " or
// "? " before a capital letter, a backtick or "**".
const AGENT_VERBS = '(?:skip|show|ask|print|convert|run|use|stop|write|create|call|tell|offer|refuse|confirm|emit|report|shell out|fall back|proceed|exit|abort|return|prompt|read|spawn|invoke)';
export const AGENT_SENTENCES = [
  // "If the argument uses another form, convert it ...", "After exit 2, show ..."
  { name: 'conditional instruction', re: new RegExp(`^(?:If|When|After|On|Once|Before)\\b[^.]*?,\\s+(?:then\\s+)?${AGENT_VERBS}\\b`) },
  // "Also run it once for the ops repo.", "Use the helper from ...", "Create either directory ..."
  { name: 'helper detail', re: /^The (?:helper|script) (?:prints|omits|measures|detects|has|reads|writes|returns|exits)\b/ },
  { name: 'helper instruction', re: /^(?:Also (?:run|use|call|show|print|seed|create|add|write)\b|(?:Use|Run|Call|Invoke) the (?:helper|script|library|lib)\b|Create (?:either|each|the|any) (?:missing )?(?:directory|directories|folder|folders)\b)/ },
];

export function sentencesOf(line) {
  return line.split(/(?<=[.!?])\s+(?=[A-Z`*])/);
}

// The first rule that a line breaks, or null. A table row, a heading and an
// HTML line count as one unit; prose is read one sentence at a time.
export function agentRule(line) {
  const hit = AGENT_LINES.find((r) => r.re.test(line));
  if (hit) return hit;
  if (/^\s*(\||#|<)/.test(line)) return null;
  const body = line.replace(/^\s*(?:[-*+]\s+|\d+[.)]\s+)/, '');
  for (const sentence of sentencesOf(body)) {
    const s = agentSentence(sentence);
    if (s) return s;
  }
  return null;
}

// A sentence breaks a sentence rule, or a line rule read from its start.
function agentSentence(sentence) {
  const x = sentence.replace(/^\*\*/, '');
  return AGENT_SENTENCES.find((r) => r.re.test(x)) || AGENT_LINES.find((r) => r.re.test(sentence)) || null;
}

// Remove the agent sentences from one prose line. Returns '' when no
// sentence is left.
export function stripAgentSentences(line) {
  if (/^\s*(\||#|<)/.test(line)) return line;
  const lead = (line.match(/^\s*(?:[-*+]\s+|\d+[.)]\s+)?/) || [''])[0];
  const kept = sentencesOf(line.slice(lead.length)).filter((x) => !agentSentence(x));
  return kept.length ? lead + kept.join(' ') : '';
}

// Headings that the check fails on. They mark an agent procedure or a
// prompt list.
export const AGENT_PAGE_HEADINGS = [
  { name: 'step heading', re: /^step\s+\d/i },
  { name: 'numbered step heading', re: /^\d+[a-z]?[.):]\s/i },
  { name: 'process heading', re: /^process$/i },
  { name: 'rules heading', re: /^rules$/i },
  { name: 'path resolution heading', re: /^path resolution$/i },
  { name: 'CAN list heading', re: /^can do$/i },
  { name: 'CANNOT list heading', re: /^cannot do$/i },
  { name: 'capabilities heading', re: /^capabilities$/i },
  { name: 'identity heading', re: /^identity$/i },
  { name: 'activation mode heading', re: /^activation mode$/i },
];

// Link targets that make no sense to a reader. The link text stays.
export const INTERNAL_LINK = /(?:^|\/)(?:\.claude\/hooks\/|\.claude\/session\/|docs\/skills\/|_lib-)/;

// Generated text. Keep it in ASD-STE100 style. The unit test lints it.
export const TEXT = {
  skillExamples: 'Example output',
  howItWorks: 'How it works',
  roleExamples: 'Examples',
  noGuide: 'This skill has no reader guide yet. The source file holds the steps that the agent follows.',
  whenStarts: 'When it starts',
  whenStartsLead: 'The role starts when the work matches one of these signals:',
  whenStartsPrompt: (title) => `You can also start the role with a prompt, for example "act as the ${title}".`,
  roleNote: (n) => `This page shows what the role does. The source file also holds the instructions that the agent follows. The framework keeps ${n} agent files in \`.claude/agents/\` and the role files in \`roles/\`.`,
  sourceLink: 'Source file on GitHub',
};

// ---------------------------------------------------------------- markdown

const FENCE = /^(\s{0,3})(`{3,}|~{3,})\s*([^\s`]*)/;

export function fenceMask(lines) {
  const mask = new Array(lines.length).fill(false);
  let open = null;
  lines.forEach((line, i) => {
    if (open) {
      mask[i] = true;
      const close = line.match(/^\s{0,3}(`{3,}|~{3,})\s*$/);
      if (close && close[1][0] === open[0] && close[1].length >= open.length) open = null;
      return;
    }
    const m = line.match(FENCE);
    if (m) {
      mask[i] = true;
      open = m[2];
    }
  });
  return mask;
}

export function headingsOf(lines) {
  const mask = fenceMask(lines);
  const out = [];
  lines.forEach((line, i) => {
    if (mask[i]) return;
    const m = line.match(/^(#{1,6})\s+(.*?)\s*#*\s*$/);
    if (m) out.push({ level: m[1].length, text: m[2].trim(), line: i });
  });
  return out;
}

// Fenced blocks with their line range and language.
export function blocksOf(lines) {
  const out = [];
  for (let i = 0; i < lines.length; i++) {
    const m = lines[i].match(FENCE);
    if (!m) continue;
    const fence = m[2];
    const close = new RegExp(`^\\s{0,3}${fence[0] === '`' ? '`' : '~'}{${fence.length},}\\s*$`);
    let j = i + 1;
    while (j < lines.length && !close.test(lines[j])) j++;
    out.push({ start: i, end: Math.min(j, lines.length - 1), lang: (m[3] || '').toLowerCase(), text: lines.slice(i + 1, j).join('\n') });
    i = j;
  }
  return out;
}

// Plain heading text for the allowlist: no backticks, no parentheses, no
// trailing colon text, lower case.
export function plainHeading(text) {
  return text
    .replace(/`/g, '')
    .replace(/\s*\([^)]*\)/g, '')
    .replace(/\s*[:—–]\s.*$/, '')
    .replace(/\s+/g, ' ')
    .trim()
    .toLowerCase();
}

const matches = (list, text) => list.some((re) => re.test(text));

// Split a body into sections at the top heading level after the title.
function sections(lines) {
  const hs = headingsOf(lines);
  const h1 = hs.find((h) => h.level === 1);
  const rest = hs.filter((h) => h !== h1 && (!h1 || h.line > h1.line));
  if (!rest.length) return { h1, intro: [h1 ? h1.line + 1 : 0, lines.length], list: [] };
  const top = Math.min(...rest.map((h) => h.level));
  const tops = rest.filter((h) => h.level === top);
  const list = tops.map((h, i) => {
    const next = hs.find((x) => x.line > h.line && x.level <= top);
    return { heading: h, start: h.line, end: next ? next.line : lines.length };
  });
  return { h1, top, intro: [h1 ? h1.line + 1 : 0, tops[0].line], list };
}

// Remove sub-sections whose heading matches AGENT_HEADINGS.
function dropAgentSubsections(chunk) {
  let lines = chunk;
  for (;;) {
    const hs = headingsOf(lines);
    const first = hs[0];
    const hit = hs.find((h) => h !== first && matches(AGENT_HEADINGS, plainHeading(h.text)));
    if (!hit) return lines;
    const next = hs.find((x) => x.line > hit.line && x.level <= hit.level);
    lines = [...lines.slice(0, hit.line), ...lines.slice(next ? next.line : lines.length)];
  }
}

function dropShellBlocks(lines) {
  const drop = new Set();
  for (const b of blocksOf(lines)) if (SHELL_LANGS.includes(b.lang)) for (let i = b.start; i <= b.end; i++) drop.add(i);
  return lines.filter((_, i) => !drop.has(i));
}

export function isAgentLine(line) {
  return agentRule(line) !== null;
}

// Drop each agent line. In other prose lines, drop each agent sentence.
// A removed line that ends with a colon introduces the next block, for
// example "If the operator supplies no slug, ask:". That block goes too.
function dropAgentLines(lines) {
  const mask = fenceMask(lines);
  const blocks = new Map(blocksOf(lines).map((b) => [b.start, b]));
  const out = [];
  let dropBlock = false;
  for (let i = 0; i < lines.length; i++) {
    const l = lines[i];
    const b = blocks.get(i);
    if (b && dropBlock) {
      i = b.end;
      dropBlock = false;
      continue;
    }
    if (mask[i]) {
      out.push(l);
      continue;
    }
    if (l.trim()) dropBlock = false;
    const kept = AGENT_LINES.some((r) => r.re.test(l)) ? '' : stripAgentSentences(l);
    if (l.trim() && kept !== l && /:\s*$/.test(l) && !/:\s*$/.test(kept)) dropBlock = true;
    if (kept || !l.trim()) out.push(kept);
  }
  return out;
}

export function unwrapInternalLinks(lines) {
  const mask = fenceMask(lines);
  return lines.map((l, i) => (mask[i] ? l : l.replace(/\[([^\]]*)\]\(\s*<?([^)\s>]+)>?(?:\s+"[^"]*")?\s*\)/g, (all, text, target) => (INTERNAL_LINK.test(target) ? text : all))));
}

// Remove a heading that has no content before the next heading of the same
// or a higher level.
function dropEmptyHeadings(lines) {
  let out = lines;
  for (;;) {
    const hs = headingsOf(out);
    const empty = hs.find((h, i) => {
      const next = hs[i + 1];
      const end = next ? next.line : out.length;
      const body = out.slice(h.line + 1, end).some((l) => l.trim() && !/^---+\s*$/.test(l.trim()));
      return !body && (!next || next.level <= h.level);
    });
    if (!empty) return out;
    out = [...out.slice(0, empty.line), ...out.slice(empty.line + 1)];
  }
}

// Remove the framework footer ("Part of ApexYard ...") and trailing rules.
function dropFooter(lines) {
  const out = lines.filter((l) => !/^\*Part of \[ApexYard\]/.test(l.trim()));
  while (out.length && (!out[out.length - 1].trim() || /^---+$/.test(out[out.length - 1].trim()))) out.pop();
  return out;
}

// A prose paragraph that tells the agent how to write (it names the writing
// standard or its writing profile) goes as a whole. Such a sentence often
// wraps across lines, so the line and sentence rules cannot remove it.
export const WRITING_RULE = /\.claude\/rules\/writing-standard\.md|controlled technical writing profile/i;
function dropWritingParagraphs(lines) {
  const mask = fenceMask(lines);
  const drop = new Set();
  let start = -1;
  const close = (end) => {
    if (start < 0) return;
    if (WRITING_RULE.test(lines.slice(start, end).join(' '))) for (let k = start; k < end; k++) drop.add(k);
    start = -1;
  };
  for (let i = 0; i < lines.length; i++) {
    const prose = !mask[i] && lines[i].trim() && !/^\s*(\||#|<)/.test(lines[i]);
    if (prose && start < 0) start = i;
    if (!prose) close(i);
  }
  close(lines.length);
  return lines.filter((_, i) => !drop.has(i));
}

function cleanChunk(chunk) {
  return dropEmptyHeadings(dropFooter(unwrapInternalLinks(dropAgentLines(dropWritingParagraphs(dropShellBlocks(dropAgentSubsections(chunk)))))));
}

// Intro paragraphs: plain prose only. A list, a table, a code block, a
// quote, HTML or a line that ends with a colon belongs to the procedure.
function introParagraphs(lines) {
  const mask = fenceMask(lines);
  const paras = [];
  let cur = [];
  const flush = () => {
    if (cur.length) paras.push(cur);
    cur = [];
  };
  lines.forEach((l, i) => {
    if (mask[i] || !l.trim()) return flush();
    cur.push(l);
  });
  flush();
  return paras
    .filter((p) => !p.some((l) => /^\s*([-*+]\s|\d+[.)]\s|\||>|<|#|\*\*[^*]+\*\*:)/.test(l)))
    .filter((p) => !p.some((l) => AGENT_LINES.some((r) => r.re.test(l))))
    .map((p) => p.map(stripAgentSentences).filter((l) => l.trim()))
    .filter((p) => p.length)
    .filter((p) => !/:\s*$/.test(p[p.length - 1]))
    .filter((p) => !/^\s*(Read|Run|Use|Follow|Load|Call|Invoke|Do not|Never|Always)\b/.test(p[0]));
}

// ---------------------------------------------------------------- references

// A reference such as 'See "Trend-only mode" below' or '(step 3 below)'
// points at text on the page. When the filter removed that text, the
// reference goes too. A named reference stays when the page still has a
// heading with that name.
const NAMED_REF = /(?:§\s*)?["\u201c]([^"\u201d]+)["\u201d]/;
const PAREN_REF = /\s*\((?:[^()]*?\.\s+)?(?:see\s+)?(?:§\s*)?(?:"[^"]*"\s*|step [\w.]+\s+|the [^()]*?\s+)?(?:below|above)\)/gi;
const SEE_SENTENCE = /^See\b[^.]*?(?:\b(?:below|above)\b|^See step\b)/i;
const SEE_CLAUSE = /;\s*see\s+[^;.]*?\b(?:below|above)\b/gi;

function refKept(text, names) {
  const m = text.match(NAMED_REF);
  return !!m && names.has(plainHeading(m[1]));
}

export function danglingRefs(line, names) {
  const out = [];
  for (const m of line.matchAll(PAREN_REF)) if (!refKept(m[0], names)) out.push(m[0].trim());
  for (const m of line.matchAll(SEE_CLAUSE)) if (!refKept(m[0], names)) out.push(m[0].trim());
  for (const x of sentencesOf(line.replace(/^\s*(?:[-*+]\s+|\d+[.)]\s+)/, ''))) if ((SEE_SENTENCE.test(x) || /^See step\b/.test(x)) && !refKept(x, names)) out.push(x);
  return out;
}

function headingNames(lines) {
  return new Set(headingsOf(lines).map((h) => plainHeading(h.text)));
}

function dropDanglingRefs(lines) {
  const names = headingNames(lines);
  const mask = fenceMask(lines);
  const out = [];
  lines.forEach((l, i) => {
    if (mask[i] || /^\s*(#|<)/.test(l)) return out.push(l);
    let x = l.replace(PAREN_REF, (m) => (refKept(m, names) ? m : '')).replace(SEE_CLAUSE, (m) => (refKept(m, names) ? m : ''));
    if (!/^\s*\|/.test(x)) {
      const lead = (x.match(/^\s*(?:[-*+]\s+|\d+[.)]\s+)?/) || [''])[0];
      const kept = sentencesOf(x.slice(lead.length)).filter((sn) => !((SEE_SENTENCE.test(sn) || /^See step\b/.test(sn)) && !refKept(sn, names)));
      x = kept.length ? lead + kept.join(' ') : '';
    }
    if (x.trim() || !l.trim()) out.push(x);
  });
  return out;
}

// ---------------------------------------------------------------- harvest

const targetHit = (b, t) => (t.lang === undefined || b.lang === t.lang) && (t.contains === undefined || b.text.includes(t.contains));

// Each figure target that the kept text lost comes back from the source.
function harvest(source, kept, targets) {
  const have = blocksOf(kept);
  const all = blocksOf(source);
  const picked = new Set();
  for (const t of targets) {
    if (have.some((b) => targetHit(b, t))) continue;
    for (const b of all) if (targetHit(b, t)) picked.add(b);
  }
  return [...picked].sort((a, b) => a.start - b.start).flatMap((b) => [...source.slice(b.start, b.end + 1), '']);
}

// Shift headings so the top level of the chunk is h2.
function toH2(lines, top) {
  if (!top || top === 2) return lines;
  const delta = 2 - top;
  const at = new Map(headingsOf(lines).map((h) => [h.line, h]));
  return lines.map((l, i) => {
    const h = at.get(i);
    return h ? `${'#'.repeat(Math.max(2, Math.min(6, h.level + delta)))} ${h.text}` : l;
  });
}

export function sourceLinkHtml(url, rel, tag) {
  return `<p class="provenance"><a href="${url}">${TEXT.sourceLink}</a>: <code>${rel}</code> at ${tag}.</p>`;
}

// ---------------------------------------------------------------- skills

// content: the SKILL.md text without front matter.
// opts: { name, argumentHint, targets, site }
// Returns { lines, keptSections, human } where human is false when the
// skill has no kept section and no site block.
// opts.site (#335): the site-owned block from content-map.mjs HOW_IT_WORKS,
// as { how: lines, sections: lines }. The "How it works" lines go after the
// intro and before the first section. The extra sections go directly after
// the Usage section. A page with a site block is a reader page, so it shows
// no "no reader guide" note. The filter does not change site lines; the
// check reads them like all other page text.
export function humanSkill(content, opts = {}) {
  const lines = content.split('\n');
  const s = sections(lines);
  const allow = [...SKILL_SECTIONS, ...(SKILL_SECTIONS_FOR[opts.name] || [])];
  const kept = s.list.filter((x) => matches(allow, plainHeading(x.heading.text)));
  const site = opts.site || null;
  const siteSections = site && site.sections && site.sections.length ? [...site.sections, ''] : [];
  const out = [];
  if (kept.length) out.push(...introParagraphs(dropWritingParagraphs(lines.slice(...s.intro))).flatMap((p) => [...p, '']));
  if (site) out.push(...site.how, '');
  const hasUsage = kept.some((x) => plainHeading(x.heading.text) === 'usage');
  if (!hasUsage && opts.argumentHint !== undefined && opts.name) {
    out.push('## Usage', '', '```', `/${opts.name}${opts.argumentHint ? ' ' + opts.argumentHint : ''}`, '```', '');
  }
  if (!hasUsage) out.push(...siteSections);
  if (!kept.length && !site) out.push(TEXT.noGuide, '');
  for (const x of kept) {
    out.push(...cleanChunk(toH2(lines.slice(x.start, x.end), s.top)), '');
    if (plainHeading(x.heading.text) === 'usage') out.push(...siteSections);
  }
  const extra = harvest(lines, out, opts.targets || []);
  if (extra.length) out.push(`## ${TEXT.skillExamples}`, '', ...extra);
  return { lines: trimBlank(dropDanglingRefs(out)), keptSections: kept.map((x) => x.heading.text), human: kept.length > 0 || !!site };
}

// ---------------------------------------------------------------- roles

// The activation-table row of one role file in role-triggers.md.
export function triggerSignals(roleTriggers, rel) {
  const row = roleTriggers.split('\n').find((l) => l.startsWith('|') && l.includes(`\`${rel}\``));
  if (!row) return [];
  const cells = row.split('|').map((c) => c.trim());
  const when = cells[3] || '';
  return when
    .split(/\s+·\s+/)
    .map((x) => x.trim())
    .filter(Boolean);
}

// content: the role file text. opts: { title, signals, agentCount, targets }
export function humanRole(content, opts = {}) {
  const lines = content.split('\n');
  const s = sections(lines);
  const out = [];
  if (/\(moved\)/i.test(opts.title || '') || !s.list.length) {
    const intro = lines.slice(...s.intro).filter((l) => !/^\s*\*\*[^*]+\*\*:/.test(l));
    const first = introParagraphs(dropWritingParagraphs(intro))[0];
    if (first) out.push(...cleanChunk(first), '');
    return { lines: trimBlank(out), keptSections: [], moved: true };
  }
  const kept = s.list.filter((x) => matches(ROLE_SECTIONS, plainHeading(x.heading.text)));
  const when = [];
  if (opts.signals && opts.signals.length) {
    when.push(`## ${TEXT.whenStarts}`, '', TEXT.whenStartsLead, '', ...opts.signals.map((x) => `- ${x}`), '', TEXT.whenStartsPrompt(opts.title), '');
  }
  let placed = false;
  for (const x of kept) {
    out.push(...cleanChunk(toH2(lines.slice(x.start, x.end), s.top)), '');
    if (!placed && plainHeading(x.heading.text) === 'responsibilities') {
      out.push(...when);
      placed = true;
    }
  }
  if (!placed) out.push(...when);
  const extra = harvest(lines, out, opts.targets || []);
  if (extra.length) out.push(`## ${TEXT.roleExamples}`, '', ...extra);
  if (opts.agentCount) out.push(TEXT.roleNote(opts.agentCount), '');
  return { lines: trimBlank(dropDanglingRefs(out)), keptSections: kept.map((x) => x.heading.text), moved: false };
}

function trimBlank(lines) {
  const out = [];
  for (const l of lines) {
    if (!l.trim() && (!out.length || !out[out.length - 1].trim())) continue;
    out.push(l);
  }
  while (out.length && !out[out.length - 1].trim()) out.pop();
  return out;
}

// ---------------------------------------------------------------- check

// Agent text on a synced skill or role page. Returns one problem for each
// match: { line, rule, text }. Code blocks inside a figure details block are
// figure sources, so the check reads only shell blocks there.
export function agentTextProblems(body) {
  const lines = body.split('\n');
  const mask = fenceMask(lines);
  const problems = [];
  const names = headingNames(lines);
  for (const b of blocksOf(lines)) {
    if (SHELL_LANGS.includes(b.lang)) problems.push({ line: b.start + 1, rule: 'shell code block', text: lines[b.start].trim() });
  }
  lines.forEach((l, i) => {
    if (mask[i]) return;
    const h = l.match(/^#{1,6}\s+(.*?)\s*#*\s*$/);
    if (h) {
      const hit = AGENT_PAGE_HEADINGS.find((r) => r.re.test(plainHeading(h[1])));
      if (hit) problems.push({ line: i + 1, rule: hit.name, text: l.trim() });
      return;
    }
    const hit = agentRule(l);
    if (hit) problems.push({ line: i + 1, rule: hit.name, text: l.trim() });
    else if (!/^\s*</.test(l)) for (const ref of danglingRefs(l, names)) problems.push({ line: i + 1, rule: 'reference to removed text', text: ref });
  });
  return problems;
}
