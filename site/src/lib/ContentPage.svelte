<script lang="ts">
  import { ArrowLeft, ArrowRight, ChevronRight } from '@lucide/svelte';
  import type { SvedocsPage, SvedocsResolvedConfig } from 'svedocs/core';
  import PageMetadata from './PageMetadata.svelte';
  import SiteFooter from './SiteFooter.svelte';
  import SiteHeader from './SiteHeader.svelte';

  export let page: SvedocsPage;
  export let pages: SvedocsPage[];
  export let config: SvedocsResolvedConfig;

  $: docs = pages
    .filter((candidate) => candidate.kind === 'doc' && !candidate.hidden)
    .sort((a, b) => (a.order ?? 99) - (b.order ?? 99));
  $: isDoc = page.kind === 'doc';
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

  <article class="docs-article">
    <header class="article-header">
      <span>{isDoc ? 'Documentation' : 'WiFiBuddy'}</span>
      <h1>{page.title}</h1>
      {#if page.description}<p>{page.description}</p>{/if}
    </header>
    <div class="article-body sd-prose">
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
