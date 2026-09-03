import adapterCloudflare from '@sveltejs/adapter-cloudflare';
import adapterStatic from '@sveltejs/adapter-static';
import { vitePreprocess } from '@sveltejs/vite-plugin-svelte';
import { svedocsPreprocess, svedocsSvelteExtensions } from 'svedocs/svelte';

const mode = process.env.WIFIBUDDY_SITE_BUILD_MODE ?? 'edge';
const adapter = mode === 'static'
  ? adapterStatic({ strict: false })
  : adapterCloudflare({ platformProxy: { remoteBindings: false, persist: false } });

export default {
  extensions: svedocsSvelteExtensions,
  preprocess: [vitePreprocess(), svedocsPreprocess()],
  kit: {
    adapter
  }
};
