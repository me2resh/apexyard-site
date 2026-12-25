// Astro + Starlight config for the /docs sub-build.
//
// The content and the sidebar come from src/generated/nav.json, which
// scripts/sync-content.mjs writes from the pinned framework tag.
//
// Output shape: build.format 'file' writes /docs/a/b as dist/a/b.html. The
// CloudFront function maps an extensionless path to `<path>.html`, so the
// pages resolve without a trailing slash. The docs home is dist/index.html.
// The deploy step publishes it as /docs.html, which serves /docs.

import fs from 'node:fs';
import { defineConfig } from 'astro/config';
import starlight from '@astrojs/starlight';
import { unified } from '@astrojs/markdown-remark';
import rehypeTableLabels from './scripts/table-labels.mjs';

const nav = JSON.parse(fs.readFileSync(new URL('./src/generated/nav.json', import.meta.url), 'utf8'));

const pageItem = (page) => ({
  label: page.title,
  slug: page.slug,
  ...(page.coming ? { badge: { text: 'Coming', class: 'sl-coming' } } : {}),
});

const sidebar = nav.sections.map((section) => ({
  label: section.title,
  items: section.groups.flatMap((group) => {
    // #327: a flat group puts its pages directly under the section label.
    if (group.flat) return group.pages.map(pageItem);
    // #327: a job group links the skill pages in Reference. The pages are not
    // copied. Starlight marks only the first sidebar link to a page as the
    // current entry, so on a skill page the Skills section entry is current.
    const items = group.job ? group.links.map(pageItem) : group.pages.map(pageItem);
    if (group.id === 'changelog') {
      items.push({
        label: 'All releases',
        link: 'https://github.com/me2resh/apexyard/releases',
        attrs: { rel: 'noopener' },
      });
    }
    // #307: an overview page ("All skills") is not counted. The badge counts the items.
    const count = group.job ? group.links.length : group.pages.filter((page) => !page.overview).length;
    return [{
      label: group.title,
      collapsed: group.collapsed,
      badge: { text: String(count), class: 'sl-count' },
      items,
    }];
  }),
}));

export default defineConfig({
  site: 'https://apexyard.ai',
  base: '/docs',
  trailingSlash: 'never',
  build: { format: 'file' },
  // Astro 7 defaults to 'jsx', which drops the whitespace between inline
  // elements. Keep the Astro 5 behaviour so link text keeps its spaces.
  compressHTML: true,
  // Astro 7 defaults to the Satteri processor, which renders "--" as an en
  // dash. The unified (remark) processor keeps the Astro 5 typography.
  markdown: { processor: unified(), rehypePlugins: [rehypeTableLabels] },
  integrations: [
    starlight({
      title: 'ApexYard docs',
      description: 'Learn the ApexYard workflow, then look up each skill, hook, rule and setting.',
      favicon: '/favicon.svg',
      customCss: ['./src/styles/tokens.css', './src/styles/docs.css'],
      pagefind: true,
      // Starlight writes a sitemap when `site` is set. postbuild.mjs also
      // writes dist/sitemap.xml from the built pages (#252). robots.txt
      // points at https://apexyard.ai/docs/sitemap.xml.
      lastUpdated: false,
      pagination: true,
      disable404Route: true,
      sidebar,
      tableOfContents: { minHeadingLevel: 2, maxHeadingLevel: 3 },
      components: {
        Header: './src/components/Header.astro',
        PageTitle: './src/components/PageTitle.astro',
        Footer: './src/components/Footer.astro',
        MobileMenuFooter: './src/components/MobileMenuFooter.astro',
      },
      head: [
        // #341: consent and Google Analytics, only after Accept. The file is at the site root.
        { tag: 'script', attrs: { src: '/docs-consent.js', defer: true } },
        { tag: 'script', attrs: { src: '/copy-for-ai.js', defer: true } },
        // #318: click to zoom for the diagram images. The plain link is the fallback.
        { tag: 'script', attrs: { src: '/docs/diagram-zoom.js', defer: true } },
        { tag: 'meta', attrs: { name: 'theme-color', content: '#0D1B2A' } },
        // #238: Starlight writes og:title and twitter:card but no image. Use the site card.
        { tag: 'meta', attrs: { property: 'og:image', content: 'https://apexyard.ai/og/index.png?v=6c1e29d7b86b' } },
        { tag: 'meta', attrs: { property: 'og:image:width', content: '1200' } },
        { tag: 'meta', attrs: { property: 'og:image:height', content: '630' } },
        { tag: 'meta', attrs: { name: 'twitter:image', content: 'https://apexyard.ai/og/index.png?v=6c1e29d7b86b' } },
      ],
      expressiveCode: {
        themes: ['github-dark-default', 'github-light-default'],
        styleOverrides: {
          borderRadius: '10px',
          borderColor: 'var(--ay-rule)',
          codeFontFamily: 'var(--ay-font-mono)',
          uiFontFamily: 'var(--ay-font-text)',
          codeFontSize: '0.875rem',
        },
      },
    }),
  ],
});
