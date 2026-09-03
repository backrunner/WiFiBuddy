<script lang="ts">
  import type { SvedocsPage, SvedocsResolvedConfig } from 'svedocs/core';
  import { createJsonLdScript, createPageMetadata } from 'svedocs/og';

  export let page: SvedocsPage;
  export let pages: SvedocsPage[];
  export let config: SvedocsResolvedConfig;

  $: metadata = createPageMetadata(config, page, pages);
  $: jsonLdScript = createJsonLdScript(metadata.jsonLd);
</script>

<svelte:head>
  <title>{metadata.title}</title>
  <meta name="description" content={metadata.description} />
  {#if metadata.canonical}<link rel="canonical" href={metadata.canonical} />{/if}
  <meta property="og:title" content={metadata.openGraph.title} />
  <meta property="og:description" content={metadata.openGraph.description} />
  <meta property="og:type" content={metadata.openGraph.type} />
  <meta property="og:site_name" content={metadata.openGraph.siteName} />
  {#if metadata.openGraph.url}<meta property="og:url" content={metadata.openGraph.url} />{/if}
  <meta name="twitter:card" content={metadata.twitter.card} />
  <meta name="twitter:title" content={metadata.twitter.title} />
  <meta name="twitter:description" content={metadata.twitter.description} />
  {@html jsonLdScript}
</svelte:head>
