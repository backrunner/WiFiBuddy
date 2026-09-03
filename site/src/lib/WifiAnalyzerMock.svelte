<script lang="ts">
  import { Activity, ArrowDownUp, LockKeyhole, Radio, Wifi } from '@lucide/svelte';

  export let mode: 'map' | 'inspector' = 'map';
  export let compact = false;

  const networks = [
    { name: 'Home-5G', channel: '44', width: '80 MHz', rssi: '-42', color: '#20b486', selected: true },
    { name: 'Studio Mesh', channel: '36', width: '40 MHz', rssi: '-57', color: '#4d8fe5', selected: false },
    { name: 'Cafe Guest', channel: '48', width: '20 MHz', rssi: '-68', color: '#d89032', selected: false },
    { name: 'Neighbor', channel: '149', width: '80 MHz', rssi: '-74', color: '#b36bd4', selected: false }
  ];
</script>

<div class:compact class:inspector={mode === 'inspector'} class="analyzer-window" aria-label="WiFiBuddy analyzer preview">
  <div class="analyzer-toolbar">
    <div class="window-dots" aria-hidden="true"><i></i><i></i><i></i></div>
    <div class="toolbar-title"><Radio size={14} /> WiFiBuddy</div>
    <div class="toolbar-actions"><button aria-label="Sort networks"><ArrowDownUp size={15} /></button></div>
  </div>

  <div class="analyzer-body">
    <aside class="analyzer-sidebar">
      <div class="sidebar-heading"><strong>Nearby Wi-Fi</strong><small>7 visible</small></div>
      <div class="band-switch"><span class="active">All bands</span><span>2.4</span><span>5</span><span>6</span></div>
      <div class="network-list">
        {#each networks as network}
          <div class:selected={network.selected} class="network-row">
            <span class="network-signal" style={`--signal:${network.color}`}><Wifi size={15} /></span>
            <span class="network-name"><strong>{network.name}</strong><small>CH {network.channel} · {network.width}</small></span>
            <span class="network-rssi">{network.rssi}<small>dBm</small></span>
          </div>
        {/each}
      </div>
      <div class="sidebar-foot">WiFi interface · en1</div>
    </aside>

    <section class="analyzer-canvas">
      {#if mode === 'map'}
        <div class="canvas-heading"><div><h3>Signal Map</h3><small>7 visible networks <b>·</b> All Bands</small></div></div>
        <div class="chart-wrap">
          <div class="chart-ylabels"><span>-30</span><span>-50</span><span>-70</span><span>-90</span></div>
          <svg class="signal-chart" viewBox="0 0 720 300" role="img" aria-label="Overlapping Wi-Fi signal curves across 5 GHz channels">
            <rect class="band-fill band-fill-orange" x="0" y="18" width="285" height="264" rx="16" />
            <rect class="band-fill band-fill-blue" x="360" y="18" width="330" height="264" rx="16" />
            <g class="chart-grid"><path d="M0 30H720M0 100H720M0 170H720M0 240H720" /><path d="M80 0V300M200 0V300M320 0V300M440 0V300M560 0V300M680 0V300" /></g>
            <path class="curve curve-blue" d="M20 278 C80 256 112 108 184 106 C258 105 278 270 338 278" />
            <path class="curve curve-green" d="M130 278 C194 244 230 36 314 34 C397 32 418 247 478 278" />
            <path class="curve curve-orange" d="M332 278 C382 262 410 142 474 142 C544 142 557 265 618 278" />
            <path class="curve curve-purple" d="M496 278 C548 258 572 188 632 188 C684 188 700 254 720 272" />
            <path class="curve selected-curve" d="M130 278 C194 244 230 36 314 34 C397 32 418 247 478 278" />
          </svg>
          <div class="chart-xlabels"><span>1</span><span>2</span><span>3</span><span>4</span><span>5</span><span>6</span><span>7</span><span>8</span><span>9</span><span>10</span><span>11</span><span>36</span><span>40</span><span>44</span><span>48</span><span>149</span><span>153</span><span>157</span><span>161</span><span>165</span></div>
        </div>
        <div class="canvas-footer">Hover to preview a network, or click a curve to inspect it.</div>
        <div class="map-network-details" aria-label="Selected network details">
          <div class="map-network-heading">
            <div><h4>Lab Network</h4><small>Selected network</small></div>
            <span><i></i> 5 GHz</span>
          </div>
          <h5>Live Snapshot</h5>
          <div class="map-metric-grid">
            <div><span>RSSI</span><strong>-45 dBm</strong></div>
            <div><span>Noise</span><strong>-92 dBm</strong></div>
            <div><span>SNR</span><strong>47</strong></div>
            <div><span>Channel</span><strong>40</strong></div>
          </div>
          <h5>Network Details</h5>
          <div class="map-detail-grid">
            <div><span>SSID</span><strong>Lab Network</strong></div>
            <div><span>MAC / BSSID</span><strong>02:00:00:00:00:40</strong></div>
            <div><span>Width</span><strong>160 MHz</strong></div>
            <div><span>Security</span><strong>WPA3</strong></div>
          </div>
        </div>
      {:else}
        <div class="canvas-heading"><div><h3>Live Snapshot</h3></div></div>
        <div class="metric-grid"><div><span class="metric-icon mint"><Activity size={16} /></span><span><small>RSSI</small><strong>-45 dBm</strong></span></div><div><span class="metric-icon orange"><Activity size={16} /></span><span><small>Noise</small><strong>-92 dBm</strong></span></div><div><span class="metric-icon green"><Activity size={16} /></span><span><small>SNR</small><strong>47</strong></span></div><div><span class="metric-icon blue"><Radio size={16} /></span><span><small>Channel</small><strong>40</strong></span></div><div><span class="metric-icon blue"><Activity size={16} /></span><span><small>Center</small><strong>5200 MHz</strong></span></div><div><span class="metric-icon indigo"><Activity size={16} /></span><span><small>Width</small><strong>160 MHz</strong></span></div><div><span class="metric-icon orange"><LockKeyhole size={16} /></span><span><small>Security</small><strong>WPA3</strong></span></div><div><span class="metric-icon teal"><Radio size={16} /></span><span><small>PHY</small><strong>802.11ax</strong></span></div></div>
        <h4 class="details-heading">Network Details</h4>
        <div class="inspector-detail-list">
          <div><span>SSID</span><strong>Home-5G</strong></div>
          <div><span>MAC / BSSID</span><strong>8C:85:90:2A:4E:10</strong></div>
          <div><span>Band</span><strong>5 GHz</strong></div>
          <div><span>Channel</span><strong>40</strong></div>
          <div><span>Center Frequency</span><strong>5200 MHz</strong></div>
          <div><span>Channel Width</span><strong>160 MHz</strong></div>
          <div><span>Security</span><strong>WPA3</strong></div>
          <div><span>PHY Modes</span><strong>802.11ax, 802.11ac</strong></div>
          <div><span>Beacon Interval</span><strong>100 TU · ≈102 ms</strong></div>
          <div><span>Channel Utilization</span><strong>18%</strong></div>
        </div>
      {/if}
    </section>
  </div>
</div>
