import { defineConfig } from 'svedocs/config';

export default defineConfig({
  site: {
    name: 'WiFiBuddy',
    title: 'WiFiBuddy',
    description: 'A native Wi-Fi analyzer for macOS.',
    url: 'https://wifibuddy.alkinum.com'
  },
  content: {
    root: 'content',
    docs: 'content/docs',
    pages: 'content/pages'
  },
  build: {
    mode: 'edge'
  },
  theme: {
    defaultMode: 'system',
    brand: {
      label: 'WiFiBuddy',
      href: '/',
      logo: '/app-icon.png'
    },
    nav: [
      { label: 'Overview', href: '/#overview' },
      { label: 'Docs', href: '/docs' },
      { label: 'Support', href: '/support' }
    ],
    footer: {
      text: '© 2026 Alkinum',
      links: [
        { label: 'Documentation', href: '/docs' },
        { label: 'Privacy', href: '/privacy' },
        { label: 'Terms', href: '/terms' },
        { label: 'Support', href: '/support' },
        { label: 'GitHub', href: 'https://github.com/backrunner/WiFiBuddy', external: true }
      ]
    }
  },
  search: {
    enabled: true,
    provider: 'local',
    scope: 'current'
  },
  ai: false,
  agent: {
    enabled: false
  },
  i18n: {
    defaultLocale: 'en',
    locales: [
      { code: 'en', label: 'English', hreflang: 'en', dir: 'ltr' }
    ],
    messages: {
      en: {
        'heading.anchor': 'Link to this section'
      }
    }
  },
  source: {
    editBaseUrl: 'https://github.com/backrunner/WiFiBuddy/edit/release/site'
  },
  seo: {
    sitemap: true,
    robots: true,
    defaultAuthor: 'Alkinum',
    ogImage: false
  }
});
