<script lang="ts">
  import LandingPage from '$lib/LandingPage.svelte';
  export let data;
</script>

<LandingPage pages={data.pages} />
