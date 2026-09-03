<script lang="ts">
  import { ArrowUpRight } from '@lucide/svelte';
  import { footerNavigation } from './site';
  import GithubMark from './GithubMark.svelte';
</script>

<footer class="site-footer">
  <div class="footer-brand">
    <img src="/app-icon.png" alt="" width="48" height="48" />
    <div>
      <strong>WiFiBuddy</strong>
      <p>Understand the air around your Mac.</p>
    </div>
  </div>
  <nav aria-label="Footer navigation">
    {#each footerNavigation as item}
      <a href={item.href}>{item.label}</a>
    {/each}
  </nav>
  <div class="footer-meta">
    <span>© 2026 Alkinum</span>
    <a href="https://github.com/backrunner/WiFiBuddy" rel="noreferrer">
      <GithubMark size={15} /> GitHub <ArrowUpRight size={14} aria-hidden="true" />
    </a>
  </div>
</footer>
