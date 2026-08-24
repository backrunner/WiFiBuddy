<script lang="ts">
  import ContentPage from '$lib/ContentPage.svelte';
  export let data;
</script>

  <ContentPage page={data.page} pages={data.pages} config={data.config} />
