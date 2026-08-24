<script lang="ts">
  import { onMount } from 'svelte';
  import { Menu, Search, X } from '@lucide/svelte';
  import type { SvedocsPage } from 'svedocs/core';
  import { primaryNavigation } from './site';
  import GithubMark from './GithubMark.svelte';

  export let pages: SvedocsPage[] = [];

  let menuOpen = false;
  let searchOpen = false;
  let query = '';
  let searchInput: HTMLInputElement;

  $: normalizedQuery = query.trim().toLowerCase();
  $: results = normalizedQuery
    ? pages
        .filter((page) => !page.hidden && page.routePath !== '/')
        .map((page) => ({
          page,
          score: [page.title, page.description ?? '', page.plainText]
            .join(' ')
            .toLowerCase()
            .split(normalizedQuery).length - 1
        }))
        .filter((result) => result.score > 0)
        .sort((a, b) => b.score - a.score)
        .slice(0, 7)
    : pages
        .filter((page) => page.kind === 'doc' && !page.hidden)
        .sort((a, b) => (a.order ?? 99) - (b.order ?? 99))
        .slice(0, 5)
        .map((page) => ({ page, score: 0 }));

  function openSearch() {
    menuOpen = false;
    searchOpen = true;
    query = '';
    setTimeout(() => searchInput?.focus());
  }

  function closeSearch() {
    searchOpen = false;
  }

  function handleSearchBackdropClick(event: MouseEvent) {
    if (event.target === event.currentTarget) closeSearch();
  }

  onMount(() => {
    const handleKeydown = (event: KeyboardEvent) => {
      if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === 'k') {
        event.preventDefault();
        searchOpen ? closeSearch() : openSearch();
      } else if (event.key === 'Escape') {
        closeSearch();
        menuOpen = false;
      }
    };

    window.addEventListener('keydown', handleKeydown);
    return () => window.removeEventListener('keydown', handleKeydown);
  });
</script>

<header class="site-header">
  <a class="brand" href="/" aria-label="WiFiBuddy home">
    <img src="/app-icon.png" alt="" width="38" height="38" />
    <span>WiFiBuddy</span>
  </a>

  <nav class:open={menuOpen} aria-label="Primary navigation">
    {#each primaryNavigation as item}
      <a href={item.href} on:click={() => (menuOpen = false)}>{item.label}</a>
    {/each}
  </nav>

  <div class="header-actions">
    <button class="icon-button search-button" type="button" on:click={openSearch} aria-label="Search documentation" title="Search documentation">
      <Search size={18} strokeWidth={2} />
    </button>
    <a class="icon-button github-button" href="https://github.com/backrunner/WiFiBuddy" aria-label="WiFiBuddy on GitHub" title="GitHub" rel="noreferrer">
      <GithubMark size={18} />
    </a>
    <button
      class="icon-button menu-button"
      type="button"
      on:click={() => (menuOpen = !menuOpen)}
      aria-expanded={menuOpen}
      aria-label={menuOpen ? 'Close navigation' : 'Open navigation'}
      title={menuOpen ? 'Close navigation' : 'Open navigation'}
    >
      {#if menuOpen}<X size={19} />{:else}<Menu size={19} />{/if}
    </button>
  </div>
</header>

{#if searchOpen}
  <div class="search-backdrop" role="presentation" on:click={handleSearchBackdropClick}>
    <div class="search-dialog" role="dialog" aria-modal="true" aria-label="Search documentation" tabindex="-1">
      <div class="search-field">
        <Search size={19} aria-hidden="true" />
        <input bind:this={searchInput} bind:value={query} aria-label="Search query" placeholder="Search guides and support" />
        <button class="icon-button" type="button" on:click={closeSearch} aria-label="Close search" title="Close search">
          <X size={18} />
        </button>
      </div>
      <div class="search-results" aria-live="polite">
        {#if results.length > 0}
          {#each results as result}
            <a href={result.page.routePath} on:click={closeSearch}>
              <span>{result.page.kind === 'doc' ? 'Guide' : 'Page'}</span>
              <strong>{result.page.title}</strong>
              {#if result.page.description}<small>{result.page.description}</small>{/if}
            </a>
          {/each}
        {:else}
          <p>No matching pages.</p>
        {/if}
      </div>
    </div>
  </div>
{/if}
