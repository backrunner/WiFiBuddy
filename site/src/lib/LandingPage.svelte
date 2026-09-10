<script lang="ts">
  import {
    Activity,
    ArrowRight,
    ChartNoAxesCombined,
    MapPinned,
    Radio,
    ScanSearch,
    ShieldCheck,
  } from '@lucide/svelte';
  import type { SvedocsPage } from 'svedocs/core';
  import SiteFooter from './SiteFooter.svelte';
  import SiteHeader from './SiteHeader.svelte';
  import WifiAnalyzerMock from './WifiAnalyzerMock.svelte';
  import GithubMark from './GithubMark.svelte';
  import MacAppStoreMark from './MacAppStoreMark.svelte';

  export let pages: SvedocsPage[] = [];

  const bands = [
    { label: '2.4 GHz', value: '01–14', tone: 'orange' },
    { label: '5 GHz', value: '36–177', tone: 'cyan' },
    { label: '6 GHz', value: '01–233', tone: 'magenta' }
  ];
</script>

<svelte:head>
  <title>WiFiBuddy · Wi-Fi clarity for macOS</title>
  <meta name="description" content="See nearby access points, read channel congestion, inspect signal quality, and choose a cleaner Wi-Fi channel with a native macOS analyzer." />
  <link rel="canonical" href="https://wifibuddy.alkinum.com/" />
  <meta property="og:title" content="WiFiBuddy" />
  <meta property="og:description" content="Understand the air around your Mac." />
  <meta property="og:url" content="https://wifibuddy.alkinum.com/" />
</svelte:head>

<SiteHeader {pages} />

<main>
  <section class="product-hero" aria-labelledby="hero-title">
    <div class="hero-copy">
      <div class="hero-label"><Radio size={16} /> Native Wi-Fi analyzer for macOS</div>
      <h1 id="hero-title">WiFiBuddy</h1>
      <p>See the spectrum. Read the signal. Pick a cleaner channel.</p>
      <div class="hero-actions">
        <a class="app-store-link" href="https://apps.apple.com/us/app/wifibuddy/id6784754796?mt=12" rel="noreferrer" aria-label="Get WiFiBuddy on the Mac App Store">
          <MacAppStoreMark size={22} />
          <span><small>Get it on the</small><strong>Mac App Store</strong></span>
        </a>
        <a class="button primary" href="/docs/getting-started">Get started <ArrowRight size={17} /></a>
        <a class="button secondary" href="https://github.com/backrunner/WiFiBuddy" rel="noreferrer"><GithubMark size={17} /> View source</a>
      </div>
      <div class="hero-note">Local processing · No account required</div>
    </div>
    <div class="hero-product"><WifiAnalyzerMock /></div>
  </section>

  <section id="overview" class="intro-band">
    <p class="section-kicker">The useful view of Wi-Fi</p>
    <h2>From a crowded spectrum to a decision you can act on.</h2>
    <p class="section-lede">WiFiBuddy turns CoreWLAN data into a channel map of signal overlap, channel pressure, and connection quality without sending your scan results anywhere.</p>
  </section>

  <section class="feature-grid" aria-label="Core features">
    <article>
      <ScanSearch size={25} />
      <span>01</span>
      <h3>Scan the room</h3>
      <p>Track nearby access points across 2.4, 5, and 6 GHz with RSSI, security, width, and PHY details.</p>
    </article>
    <article>
      <ChartNoAxesCombined size={25} />
      <span>02</span>
      <h3>See the overlap</h3>
      <p>Signal envelopes show which networks compete for airtime and where cleaner channels are available.</p>
    </article>
    <article>
      <MapPinned size={25} />
      <span>03</span>
      <h3>Respect the region</h3>
      <p>Channel guidance follows built-in regulatory policies for 18 regions, including DFS and 6 GHz availability.</p>
    </article>
    <article>
      <Activity size={25} />
      <span>04</span>
      <h3>Test stability</h3>
      <p>Measure latency, jitter, and packet loss against your router or DNS server without a cloud account.</p>
    </article>
  </section>

  <section class="product-section signal-section">
    <div class="product-copy">
      <p class="section-kicker">Signal map</p>
      <h2>Networks become shapes, not rows.</h2>
      <p>Each curve shows the channel footprint and received signal strength of one access point. Hover to compare. Select to inspect. Filter by band when the room gets busy.</p>
      <a class="text-link" href="/docs/read-the-signal-map">Learn to read the map <ArrowRight size={16} /></a>
    </div>
    <WifiAnalyzerMock compact />
  </section>

  <section class="band-section" aria-labelledby="band-title">
    <div>
      <p class="section-kicker">Every modern band</p>
      <h2 id="band-title">One map for the whole spectrum.</h2>
    </div>
    <div class="band-readout">
      {#each bands as band}
        <div data-tone={band.tone}>
          <span>{band.label}</span>
          <strong>{band.value}</strong>
          <small>channel range</small>
        </div>
      {/each}
    </div>
  </section>

  <section class="product-section inspector-section">
    <WifiAnalyzerMock mode="inspector" compact />
    <div class="product-copy">
      <p class="section-kicker">Network inspector</p>
      <h2>The details behind the bars.</h2>
      <p>Inspect RSSI, noise, SNR, center frequency, channel width, security, PHY modes, rates, and information elements in one focused view.</p>
      <a class="text-link" href="/docs/read-the-signal-map">Read the signal details <ArrowRight size={16} /></a>
    </div>
  </section>

  <section class="privacy-section">
    <div class="privacy-mark"><ShieldCheck size={34} /></div>
    <div class="privacy-copy">
      <p class="section-kicker">Private by construction</p>
      <h2>Your nearby networks stay nearby.</h2>
      <p>Scanning, analysis, favorites, and signal history are processed locally. WiFiBuddy has no account, advertising SDK, or analytics pipeline.</p>
      <a class="button light" href="/docs/permissions-and-privacy">How permissions work <ArrowRight size={17} /></a>
    </div>
  </section>

  <section class="docs-cta">
    <div>
      <p class="section-kicker">WiFiBuddy guide</p>
      <h2>Turn signal data into better Wi-Fi.</h2>
      <p>Start with a scan, understand the curves, then use region-aware guidance to make a channel change with confidence.</p>
    </div>
    <div class="docs-links">
      <a href="/docs/getting-started"><span>Start here</span><strong>Run your first useful scan</strong><ArrowRight size={18} /></a>
      <a href="/docs/channel-selection"><span>Practical guide</span><strong>Choose a cleaner channel</strong><ArrowRight size={18} /></a>
      <a href="/support"><span>Support</span><strong>Get help with WiFiBuddy</strong><ArrowRight size={18} /></a>
    </div>
  </section>
</main>

<SiteFooter />
