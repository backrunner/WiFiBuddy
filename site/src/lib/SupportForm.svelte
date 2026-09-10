<script lang="ts">
  import { onMount, tick } from 'svelte';
  import { CheckCircle2, ArrowUpRight, RotateCcw, Bug, MessageCircle, Lightbulb, ShieldCheck, ChevronDown } from '@lucide/svelte';
  import { supportSiteKey, supportTopics } from './support';

  type Turnstile = {
    render(container: HTMLElement, options: Record<string, unknown>): string;
    reset(id: string): void;
    remove(id: string): void;
  };
  let email = '';
  let topic = 'bug';
  const topicIcons = [Bug, MessageCircle, Lightbulb, ShieldCheck];
  const topicLabels = ['Problem', 'Question', 'Feature', 'Privacy'];
  const detailPrompts: Record<string, string> = {
    bug: 'Tell us what happened, what you expected, and any steps to reproduce the issue.',
    help: 'What would you like help with? Tell us what you have tried so far.',
    feature: 'What would you like to do, and how would this improvement help?',
    privacy: 'Tell us about your privacy question or the request you would like us to handle.'
  };
  let subject = '';
  let content = '';
  let appVersion = '';
  let macosVersion = '';
  let macModel = '';
  let token = '';
  let busy = false;
  let errorMessage = '';
  let verificationError = '';
  let ticketId = '';
  let successHeading: HTMLHeadingElement;
  let widget: HTMLDivElement;
  let widgetId: string | undefined;
  let turnstile: Turnstile | undefined;
  let syncVerificationSize = () => false;

  onMount(() => {
    let disposed = false;
    let renderedSize: 'compact' | 'flexible' | undefined;
    let generation = 0;
    const syncWidget = () => {
      // Defer replacing a challenge while its token is being submitted.
      if (disposed || busy || ticketId || !turnstile || !widget.clientWidth) return false;
      const size = widget.clientWidth < 300 ? 'compact' : 'flexible';
      if (widgetId && renderedSize === size) return false;
      const currentGeneration = ++generation;
      const isCurrent = () => !disposed && currentGeneration === generation;
      token = '';
      verificationError = '';
      try {
        if (widgetId) turnstile.remove(widgetId);
        widgetId = undefined;
        renderedSize = size;
        widgetId = turnstile.render(widget, {
          sitekey: supportSiteKey, theme: 'auto', size, action: 'wifibuddy_support',
          callback: (value: string) => { if (isCurrent()) { token = value; verificationError = ''; } },
          'expired-callback': () => { if (isCurrent()) token = ''; },
          'error-callback': () => { if (isCurrent()) { token = ''; verificationError = 'Verification could not load. Please retry or email support@alkinum.io.'; } },
          'timeout-callback': () => { if (isCurrent()) { token = ''; verificationError = 'Verification timed out. Please retry.'; } }
        });
      } catch { verificationError = 'Verification is unavailable. Please reload this page or email support@alkinum.io.'; }
      return true;
    };
    syncVerificationSize = syncWidget;
    let resizeFrame = 0;
    const resizeObserver = new ResizeObserver(() => {
      // Rendering changes the widget's height; update outside the observer cycle.
      cancelAnimationFrame(resizeFrame);
      resizeFrame = requestAnimationFrame(syncWidget);
    });
    resizeObserver.observe(widget);
    const script = document.createElement('script');
    script.src = 'https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit';
    script.async = true;
    script.defer = true;
    script.onload = () => {
      if (disposed) return;
      turnstile = (window as unknown as { turnstile: Turnstile }).turnstile;
      syncWidget();
    };
    script.onerror = () => { if (!disposed) verificationError = 'Verification could not load. Please reload this page or email support@alkinum.io.'; };
    document.head.appendChild(script);
    return () => {
      disposed = true;
      resizeObserver.disconnect();
      cancelAnimationFrame(resizeFrame);
      syncVerificationSize = () => false;
      if (widgetId) turnstile?.remove(widgetId);
      script.remove();
    };
  });

  function resetVerification() {
    token = '';
    if (syncVerificationSize()) return;
    if (widgetId) { verificationError = ''; turnstile?.reset(widgetId); }
    else location.reload();
  }

  async function submit() {
    if (busy || !token) return;
    busy = true;
    errorMessage = '';
    const turnstileToken = token;
    token = '';
    try {
      const response = await fetch('/api/support', {
        method: 'POST', headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ email, topic, subject, content, appVersion, macosVersion, macModel, turnstileToken }),
        signal: AbortSignal.timeout(95000)
      });
      const result = await response.json();
      if (!response.ok || typeof result.ticketId !== 'string') {
        errorMessage = typeof result.error === 'string' ? result.error : 'The support form is temporarily unavailable. Please email support@alkinum.io.';
      } else {
        ticketId = result.ticketId;
        email = subject = content = appVersion = macosVersion = macModel = '';
        await tick();
        successHeading?.focus({ preventScroll: true });
        successHeading?.scrollIntoView({ block: 'center', behavior: 'instant' });
      }
    } catch {
      errorMessage = 'We could not confirm your submission. Please contact support@alkinum.io before submitting again.';
    } finally {
      busy = false;
      if (!ticketId) resetVerification();
    }
  }
</script>

<section class="support-panel" aria-label="Contact WiFiBuddy support">
  {#if ticketId}
    <div class="support-success" role="status">
      <CheckCircle2 size={28} aria-hidden="true" />
      <h2 bind:this={successHeading} tabindex="-1">Request received</h2>
      <p>Your request is with the WiFiBuddy support team. Keep this reference if you contact us again.</p>
      <code>{ticketId}</code>
      <a href="/docs">Browse the guide <ArrowUpRight size={16} aria-hidden="true" /></a>
    </div>
  {/if}
  <form on:submit|preventDefault={submit} hidden={Boolean(ticketId)} aria-busy={busy}>
    <fieldset class="support-fields" disabled={busy}>
      <fieldset class="support-topics">
        <legend>What do you need help with?</legend>
        <div class="support-topic-grid">
          {#each supportTopics as item, index}
            <label class="support-topic" class:selected={topic === item.value}>
              <input type="radio" name="topic" value={item.value} bind:group={topic} aria-label={item.label} />
              <svelte:component this={topicIcons[index]} size={18} strokeWidth={1.7} aria-hidden="true" />
              <span>{topicLabels[index]}</span>
            </label>
          {/each}
        </div>
      </fieldset>
      <div class="support-grid support-contact">
        <label>Your email<input name="email" type="email" autocomplete="email" bind:value={email} required maxlength="254" placeholder="you@example.com" /></label>
        <label>Subject<input name="subject" bind:value={subject} required maxlength="200" placeholder="A short summary" /></label>
      </div>
      <label>Details<textarea name="content" bind:value={content} required maxlength="10000" rows="5" placeholder={detailPrompts[topic]} aria-describedby="support-privacy-hint"></textarea></label>
      <p class="support-hint" id="support-privacy-hint">Please leave out Wi-Fi passwords, network names, MAC addresses, and other private network details.</p>
      <details class="support-device">
        <summary><span class="support-device-title">App and device details <span>Optional</span></span><ChevronDown size={16} aria-hidden="true" /></summary>
        <div class="support-grid support-device-fields">
          <label>App version<input name="appVersion" bind:value={appVersion} maxlength="80" placeholder="e.g. 0.3.0" /></label>
          <label>macOS version<input name="macosVersion" bind:value={macosVersion} maxlength="80" placeholder="e.g. macOS 26" /></label>
          <label>Mac model<input name="macModel" bind:value={macModel} maxlength="120" placeholder="e.g. MacBook Air M4" /></label>
        </div>
      </details>
    </fieldset>
    <div class="support-verification-row">
      <div class="support-verification" bind:this={widget}></div>
      <p class="support-verification-hint" aria-live="polite">{token ? "Security check complete." : busy ? "Sending your request…" : "Complete the security check to send your request."}</p>
    </div>
    {#if verificationError}
      <div class="support-error" role="alert"><p>{verificationError}</p><button type="button" class="support-retry" on:click={resetVerification} disabled={busy}><RotateCcw size={14} aria-hidden="true" /> Retry verification</button></div>
    {/if}
    {#if errorMessage}<p class="support-error" role="alert">{errorMessage}</p>{/if}
    <div class="support-submit">
      <p>Your email and message will be used to handle this request. <a href="/privacy">Privacy policy</a></p>
      <button class="button primary support-send" type="submit" disabled={busy || !token}>{busy ? 'Sending…' : 'Send request'}<ArrowUpRight size={17} aria-hidden="true" /></button>
    </div>
    <noscript><p>JavaScript is required for security verification. You can also email <a href="mailto:support@alkinum.io">support@alkinum.io</a>.</p></noscript>
  </form>
</section>

<style>
  .support-panel { width: 100%; padding: 0 var(--support-inset, 32px) var(--support-inset, 32px); }
  fieldset { min-width: 0; margin: 0; padding: 0; border: 0; }
  .support-fields { display: grid; gap: 22px; }
  .support-grid { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 16px; }
  .support-contact { grid-template-columns: minmax(0, .9fr) minmax(0, 1.1fr); }
  label, legend { color: var(--ink); font-size: .875rem; font-weight: 600; }
  label { display: grid; min-width: 0; gap: 8px; }
  legend { padding: 0; margin-bottom: 10px; }
  .support-topic-grid { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 10px; }
  .support-topic { position: relative; display: flex; flex-wrap: wrap; align-items: center; justify-content: center; gap: 8px; min-height: 48px; padding: 10px 8px; border: 1px solid var(--line); border-radius: 10px; background: var(--surface); color: var(--ink-soft); cursor: pointer; transition: background 120ms, border-color 120ms; }
  .support-topic:hover { background: var(--paper); border-color: var(--line-strong); }
  .support-topic.selected { background: color-mix(in srgb, var(--green) 8%, var(--surface)); border-color: var(--green); color: var(--green); box-shadow: inset 0 0 0 1px var(--green); }
  .support-topic:focus-within { outline: 3px solid color-mix(in srgb, var(--green) 30%, transparent); outline-offset: 3px; }
  .support-topic input { position: absolute; opacity: 0; width: 1px; height: 1px; padding: 0; }
  .support-topic :global(svg) { flex: 0 0 auto; }
  input, textarea { width: 100%; min-width: 0; border: 1px solid var(--line-strong); border-radius: 8px; background: var(--surface); color: var(--ink); font: inherit; font-size: 1rem; font-weight: 400; padding: 12px; scroll-margin-block: 100px 24px; transition: border-color 120ms, box-shadow 120ms; }
  input:hover, textarea:hover { border-color: var(--muted); }
  input:focus-visible, textarea:focus-visible { outline: 2px solid color-mix(in srgb, var(--green) 40%, transparent); outline-offset: 2px; border-color: var(--green); }
  textarea { line-height: 1.6; resize: vertical; }
  input::placeholder, textarea::placeholder { color: var(--muted); opacity: 1; }
  .support-hint { margin: -12px 0 0; color: var(--muted); font-size: .78rem; line-height: 1.6; }
  .support-device { border-top: 1px solid var(--line); border-bottom: 1px solid var(--line); padding: 8px 0; }
  summary { display: flex; align-items: center; justify-content: space-between; gap: 12px; min-height: 44px; padding: 8px 0; list-style: none; cursor: pointer; color: var(--ink-soft); font-size: .875rem; font-weight: 600; }
  summary::-webkit-details-marker { display: none; }
  summary:focus-visible { outline: 2px solid var(--green); outline-offset: 5px; border-radius: 2px; }
  .support-device-title { display: flex; flex-wrap: wrap; gap: 8px; }
  .support-device-title > span { color: var(--muted); font-weight: 400; font-size: .78rem; }
  summary :global(svg) { flex: 0 0 auto; color: var(--muted); transition: transform 120ms; }
  details[open] summary :global(svg) { transform: rotate(180deg); }
  .support-device-fields { grid-template-columns: repeat(3, minmax(0, 1fr)); margin-top: 18px; }
  .support-verification-row { display: flex; align-items: center; gap: 24px; margin-top: 20px; }
  .support-verification { flex: 1 0 300px; min-height: 65px; }
  .support-verification-hint { flex: 1; color: var(--muted); font-size: .78rem; line-height: 1.6; margin: 0; }
  .support-submit { display: flex; align-items: center; gap: 24px; margin-top: 20px; }
  .support-submit p { flex: 1; max-width: 440px; margin: 0; color: var(--muted); font-size: .78rem; line-height: 1.6; }
  .support-submit a { color: var(--ink-soft); text-underline-offset: 3px; }
  .support-send { flex: 0 0 auto; margin-left: auto; min-height: 46px; border: 0; border-radius: 10px; padding: 0 20px; box-shadow: none; cursor: pointer; }
  .support-send:disabled { opacity: .5; cursor: not-allowed; }
  .support-error { margin: 14px 0 0; padding: 12px; border: 1px solid color-mix(in srgb, var(--orange) 50%, transparent); border-radius: 8px; background: color-mix(in srgb, var(--orange) 7%, transparent); color: var(--ink); font-size: .875rem; line-height: 1.6; }
  .support-error p { margin: 0; }
  .support-retry { display: flex; align-items: center; gap: 6px; min-height: 44px; border: 0; margin-top: 4px; padding: 8px 0; background: transparent; color: var(--ink); text-decoration: underline; cursor: pointer; }
  .support-success { display: grid; justify-items: start; gap: 12px; padding-top: 8px; }
  .support-success :global(svg) { color: var(--green); }
  .support-success h2 { margin: 0; color: var(--ink); font-size: 1.25rem; }
  .support-success p { margin: 0; color: var(--ink-soft); line-height: 1.6; }
  .support-success code { max-width: 100%; overflow-wrap: anywhere; color: var(--ink); }
  .support-success a { display: inline-flex; align-items: center; gap: 5px; margin-top: 8px; font-size: .9rem; }
  @media (max-width: 600px) {
    .support-fields { gap: 20px; }
    .support-grid, .support-device-fields { grid-template-columns: 1fr; }
    .support-topic-grid { grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 8px; }
    .support-topic { min-height: 46px; }
    .support-verification-row { display: block; }
    .support-verification { width: 100%; min-width: 0; }
    .support-verification-hint { margin-top: 8px; }
    .support-submit { flex-direction: column; align-items: stretch; gap: 16px; }
    .support-send { width: 100%; margin: 0; justify-content: center; }
  }
</style>
