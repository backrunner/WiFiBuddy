<script lang="ts">
  import { ArrowLeft, ArrowRight, ChevronRight, Mail, BookOpen } from '@lucide/svelte';
  import type { SvedocsPage, SvedocsResolvedConfig } from 'svedocs/core';
  import PageMetadata from './PageMetadata.svelte';
  import SiteFooter from './SiteFooter.svelte';
  import SiteHeader from './SiteHeader.svelte';
  import SupportForm from './SupportForm.svelte';

  export let page: SvedocsPage;
  export let pages: SvedocsPage[];
  export let config: SvedocsResolvedConfig;

  $: docs = pages
    .filter((candidate) => candidate.kind === 'doc' && !candidate.hidden)
    .sort((a, b) => (a.order ?? 99) - (b.order ?? 99));
  $: isDoc = page.kind === 'doc';
  $: isSupport = page.routePath === '/support';
</script>

<PageMetadata {page} {pages} {config} />
<SiteHeader {pages} />

<main id="content" class:standalone={!isDoc} class="content-layout">
  {#if isDoc}
    <aside class="docs-sidebar" aria-label="Documentation navigation">
      <p>WiFiBuddy guide</p>
      <nav>
        {#each docs as item}
          <a href={item.routePath} aria-current={item.id === page.id ? 'page' : undefined}>
            <span>{item.title}</span>
            {#if item.id === page.id}<ChevronRight size={15} aria-hidden="true" />{/if}
          </a>
        {/each}
      </nav>
      <div class="sidebar-support">
        <strong>Need a hand?</strong>
        <a href="/support">Contact support <ArrowRight size={14} /></a>
      </div>
    </aside>
  {/if}

  <article class="docs-article" class:support-page={isSupport}>
    {#if isSupport}
      <section class="support-surface" aria-labelledby="support-heading">
        <header class="support-heading">
          <span>Support</span>
          <h1 id="support-heading">How can we help?</h1>
          <p>{page.description}</p>
        </header>
        <SupportForm />
      </section>
      <nav class="support-alternatives" aria-label="More ways to get help">
        <a href="mailto:support@alkinum.io?subject=WiFiBuddy%20Support"><Mail size={16} aria-hidden="true" /> Prefer email? <strong>support@alkinum.io</strong></a>
        <a href="/docs"><BookOpen size={16} aria-hidden="true" /> Browse the guide <ArrowRight size={14} aria-hidden="true" /></a>
      </nav>
    {:else}
    <header class="article-header">
      <span>{isDoc ? 'Documentation' : 'WiFiBuddy'}</span>
      <h1>{page.title}</h1>
      {#if page.description}<p>{page.description}</p>{/if}
    </header>
    {/if}
    <div class="article-body sd-prose" class:support-guide={isSupport}>
      {@html page.html}
    </div>
    {#if isDoc && (page.prev || page.next)}
      <nav class="article-pagination" aria-label="Documentation pagination">
        {#if page.prev}
          <a href={page.prev.path}><ArrowLeft size={17} /><span><small>Previous</small>{page.prev.title}</span></a>
        {:else}<span></span>{/if}
        {#if page.next}
          <a class="next" href={page.next.path}><span><small>Next</small>{page.next.title}</span><ArrowRight size={17} /></a>
        {/if}
      </nav>
    {/if}
  </article>

  {#if isDoc && page.headings.length > 0}
    <aside class="page-outline" aria-label="On this page">
      <p>On this page</p>
      <nav>
        {#each page.headings.filter((heading) => heading.depth === 2) as heading}
          <a href={`#${heading.id}`}>{heading.text}</a>
        {/each}
      </nav>
    </aside>
  {/if}
</main>

<SiteFooter />

<style>
  .support-page { --support-inset: 32px; }
  .support-surface { overflow: hidden; border: 1px solid var(--line); border-radius: 20px; background: var(--surface); box-shadow: 0 8px 32px rgb(20 55 50 / 5%); }
  .support-heading { padding: var(--support-inset); }
  .support-heading > span { color: var(--green); font-size: .75rem; font-weight: 700; }
  .support-heading h1 { margin: 10px 0 12px; color: var(--ink); font-size: clamp(1.8rem, 4vw, 2.5rem); font-weight: 750; line-height: 1.15; }
  .support-heading p { max-width: 580px; margin: 0; color: var(--ink-soft); font-size: .95rem; line-height: 1.6; }
  .support-alternatives { display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 16px; width: 100%; padding: 24px var(--support-inset); }
  .support-alternatives a { display: inline-flex; flex-wrap: wrap; align-items: center; gap: 6px; color: var(--ink-soft); font-size: .8rem; line-height: 1.5; text-decoration: none; text-underline-offset: 4px; }
  .support-alternatives a:hover { color: var(--green); text-decoration: underline; }
  .support-alternatives a :global(svg) { flex: 0 0 auto; color: var(--muted); }
  .support-alternatives strong { font-weight: 600; }
  .article-body.support-guide { width: 100%; padding: 20px var(--support-inset) 0; border-top: 1px solid var(--line); }
  .support-guide :global(h2) { margin: 0 0 20px; font-size: 1.25rem; }
  .support-guide :global(details) { border-bottom: 1px solid var(--line); }
  .support-guide :global(summary) { min-height: 48px; padding: 18px 0; cursor: pointer; color: var(--ink); font-size: .9rem; font-weight: 600; line-height: 1.6; }
  .support-guide :global(summary:focus-visible) { outline: 2px solid var(--green); outline-offset: 6px; border-radius: 2px; }
  .support-guide :global(details p) { margin: 0 0 18px; font-size: .875rem; line-height: 1.7; }
  @media (max-width: 600px) {
    .support-page { --support-inset: 20px; }
    .support-surface { border-radius: 16px; }
    .support-heading { padding-top: 24px; }
    .support-alternatives { gap: 14px; }
    .support-alternatives a { font-size: .78rem; }
  }
</style>
