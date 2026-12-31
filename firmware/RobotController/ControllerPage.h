#pragma once
const char index_html[] PROGMEM = R"rawliteral(
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no, viewport-fit=cover" />
  <title>Remote Controller | ESP32 Robot</title>
  <style>
    :root {
      --bg: #080c14;
      --card: #111827;
      --card-border: #1e293b;
      --cyan: #00e5ff;
      --cyan-glow: rgba(0, 229, 255, 0.25);
      --amber: #ff9f1c;
      --amber-glow: rgba(255, 159, 28, 0.25);
      --emerald: #10b981;
      --danger: #ef4444;
      --text: #f1f5f9;
      --muted: #94a3b8;
    }

    * {
      box-sizing: border-box;
      margin: 0;
      padding: 0;
      user-select: none;
      -webkit-user-select: none;
      -webkit-touch-callout: none;
    }

    html, body {
      width: 100%;
      height: 100%;
      background: var(--bg);
      color: var(--text);
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
      overflow-x: hidden;
    }

    body {
      display: flex;
      flex-direction: column;
      padding: 8px 12px;
      gap: 8px;
    }

    /* Header Bar */
    .header {
      background: var(--card);
      border: 1px solid var(--card-border);
      border-radius: 12px;
      padding: 6px 12px;
      display: flex;
      justify-content: space-between;
      align-items: center;
      flex-shrink: 0;
    }

    .brand {
      display: flex;
      align-items: baseline;
      gap: 8px;
    }

    .brand h1 {
      font-size: 1rem;
      font-weight: 800;
      letter-spacing: 1.5px;
      color: var(--cyan);
      text-shadow: 0 0 10px var(--cyan-glow);
    }

    .brand span {
      font-size: 0.65rem;
      color: var(--muted);
      letter-spacing: 0.8px;
    }

    .header-actions {
      display: flex;
      align-items: center;
      gap: 8px;
    }

    .hdr-btn {
      background: #172033;
      color: var(--text);
      border: 1px solid #2c3b59;
      padding: 5px 10px;
      border-radius: 8px;
      font-size: 0.68rem;
      font-weight: 700;
      cursor: pointer;
      display: flex;
      align-items: center;
      gap: 4px;
    }

    .hdr-btn:active {
      border-color: var(--cyan);
      color: var(--cyan);
    }

    .hdr-btn.danger {
      background: rgba(239, 68, 68, 0.14);
      border-color: rgba(239, 68, 68, 0.4);
      color: #fca5a5;
    }

    .status-pill {
      display: flex;
      align-items: center;
      gap: 5px;
      background: #0b101b;
      padding: 5px 9px;
      border-radius: 20px;
      border: 1px solid var(--card-border);
      font-size: 0.68rem;
      font-weight: 700;
    }

    .dot {
      width: 7px;
      height: 7px;
      border-radius: 50%;
      background: var(--danger);
      box-shadow: 0 0 6px var(--danger);
    }

    .dot.online {
      background: var(--emerald);
      box-shadow: 0 0 6px var(--emerald);
    }

    /* Main Workspace */
    .workspace {
      display: flex;
      flex-direction: column;
      gap: 10px;
      flex: 1;
      min-height: 0;
    }

    .col-left, .col-right {
      display: flex;
      flex-direction: column;
      gap: 10px;
    }

    /* Landscape Mode: Fit everything onto 1 screen without scrolling */
    @media (orientation: landscape) {
      body {
        height: 100dvh;
        overflow: hidden;
        padding: 6px 10px;
        gap: 6px;
      }
      .workspace {
        flex-direction: row;
        gap: 8px;
      }
      .col-left {
        width: 40%;
        height: 100%;
      }
      .col-right {
        width: 60%;
        height: 100%;
        gap: 8px;
      }
      .card {
        padding: 10px 12px !important;
      }
      .card-drive {
        height: 100%;
        justify-content: space-between;
      }
      .card-wedge {
        flex-shrink: 0;
      }
      .card-arm {
        flex: 1;
        justify-content: space-between;
      }
      .dpad {
        grid-template-columns: repeat(3, 52px) !important;
        grid-template-rows: repeat(3, 52px) !important;
        gap: 6px !important;
      }
      .pad-btn {
        font-size: 1.2rem !important;
        border-radius: 12px !important;
      }
    }

    /* Cards */
    .card {
      background: var(--card);
      border: 1px solid var(--card-border);
      border-radius: 14px;
      padding: 12px 14px;
      display: flex;
      flex-direction: column;
      box-shadow: 0 4px 18px rgba(0,0,0,0.35);
    }

    .card-title {
      display: flex;
      justify-content: space-between;
      align-items: center;
      margin-bottom: 8px;
      padding-bottom: 5px;
      border-bottom: 1px solid rgba(255,255,255,0.06);
    }

    .card-title h2 {
      font-size: 0.76rem;
      text-transform: uppercase;
      letter-spacing: 1px;
      color: var(--muted);
    }

    .badge {
      font-size: 0.65rem;
      padding: 2px 7px;
      border-radius: 5px;
      font-weight: 700;
    }

    .badge-cyan { background: rgba(0,229,255,0.12); color: var(--cyan); }
    .badge-amber { background: rgba(255,159,28,0.15); color: var(--amber); }
    .badge-green { background: rgba(16,185,129,0.15); color: var(--emerald); }

    /* D-Pad */
    .dpad-area {
      display: flex;
      justify-content: center;
      align-items: center;
      flex: 1;
      margin: 4px 0;
    }

    .dpad {
      display: grid;
      grid-template-columns: repeat(3, 64px);
      grid-template-rows: repeat(3, 64px);
      gap: 8px;
    }

    .pad-btn {
      background: linear-gradient(145deg, #182238, #101726);
      border: 1px solid #283655;
      border-radius: 14px;
      color: var(--text);
      font-size: 1.4rem;
      display: flex;
      align-items: center;
      justify-content: center;
      cursor: pointer;
      touch-action: none;
    }

    .pad-btn.active, .pad-btn:active {
      transform: scale(0.93);
      border-color: var(--cyan);
      color: var(--cyan);
      box-shadow: 0 0 14px var(--cyan-glow), inset 0 0 8px var(--cyan-glow);
    }

    .pad-stop {
      background: rgba(239, 68, 68, 0.12);
      border-color: rgba(239, 68, 68, 0.35);
      color: var(--danger);
      font-size: 0.7rem;
      font-weight: 800;
    }

    /* 3-Level Speed Control */
    .speed-box {
      width: 100%;
    }

    .slider-head {
      display: flex;
      justify-content: space-between;
      align-items: center;
      margin-bottom: 5px;
      font-size: 0.78rem;
      font-weight: 600;
    }

    .val-tag {
      font-family: monospace;
      font-size: 0.78rem;
      font-weight: 700;
      padding: 1px 7px;
      border-radius: 5px;
      background: #0a0f1a;
      border: 1px solid var(--card-border);
    }

    input[type="range"] {
      -webkit-appearance: none;
      width: 100%;
      height: 10px;
      border-radius: 6px;
      background: #0a0f1a;
      border: 1px solid #23304d;
      outline: none;
      touch-action: none;
    }

    input[type="range"]::-webkit-slider-thumb {
      -webkit-appearance: none;
      width: 24px;
      height: 24px;
      border-radius: 50%;
      cursor: pointer;
      border: 2px solid #fff;
    }

    .slider-cyan::-webkit-slider-thumb { background: var(--cyan); box-shadow: 0 0 10px var(--cyan-glow); }
    .slider-amber::-webkit-slider-thumb { background: var(--amber); box-shadow: 0 0 10px var(--amber-glow); }
    .slider-green::-webkit-slider-thumb { background: var(--emerald); }

    .speed-ticks {
      display: grid;
      grid-template-columns: repeat(3, 1fr);
      gap: 6px;
      margin-top: 6px;
    }

    .lvl-btn {
      padding: 5px 4px;
      border-radius: 7px;
      background: #0d1424;
      border: 1px solid #23304d;
      color: var(--muted);
      font-size: 0.68rem;
      font-weight: 800;
      letter-spacing: 0.5px;
      cursor: pointer;
      text-align: center;
    }

    .lvl-btn.active {
      background: rgba(0, 229, 255, 0.16);
      border-color: var(--cyan);
      color: var(--cyan);
      box-shadow: 0 0 10px var(--cyan-glow);
    }

    /* Servo Rows */
    .servo-row {
      margin-bottom: 8px;
    }
    .servo-row:last-child {
      margin-bottom: 0;
    }

    .inline-presets {
      display: flex;
      gap: 6px;
      margin-top: 6px;
    }

    .preset-btn {
      flex: 1;
      padding: 5px;
      border-radius: 7px;
      background: #162035;
      border: 1px solid #283655;
      color: var(--text);
      font-size: 0.68rem;
      font-weight: 700;
      cursor: pointer;
    }

    .preset-btn:active {
      border-color: var(--emerald);
      color: var(--emerald);
    }

    .arm-grid {
      display: flex;
      flex-direction: column;
      gap: 8px;
      justify-content: space-around;
      flex: 1;
    }
  </style>
</head>
<body>

  <!-- Header -->
  <div class="header">
    <div class="brand">
      <h1>REMOTE CONTROLLER</h1>
      <span>CONSOLE</span>
    </div>
    <div class="header-actions">
      <button class="hdr-btn" id="fsBtn" onclick="toggleFullScreen()">&#x26F6; FULL SCREEN</button>
      <button class="hdr-btn danger" onclick="resetAll()">CENTER</button>
      <div class="status-pill">
        <div id="wsDot" class="dot"></div>
        <span id="wsText">OFFLINE</span>
      </div>
    </div>
  </div>

  <!-- Main Workspace -->
  <div class="workspace">

    <!-- LEFT COLUMN: DRIVE + 3-LEVEL SPEED -->
    <div class="col-left">
      <div class="card card-drive">
        <div class="card-title">
          <h2>Chassis Drive</h2>
          <span class="badge badge-cyan">L298N</span>
        </div>

        <div class="dpad-area">
          <div class="dpad">
            <div></div>
            <button class="pad-btn" data-dir="F">&#9650;</button>
            <div></div>

            <button class="pad-btn" data-dir="L">&#9664;</button>
            <button class="pad-btn pad-stop" data-dir="S">STOP</button>
            <button class="pad-btn" data-dir="R">&#9654;</button>

            <div></div>
            <button class="pad-btn" data-dir="B">&#9660;</button>
            <div></div>
          </div>
        </div>

        <div class="speed-box">
          <div class="slider-head">
            <span>Drive Speed</span>
            <span class="val-tag" style="color:var(--cyan)" id="val-speed">HIGH</span>
          </div>
          <input type="range" id="slider-speed" class="slider-cyan" min="1" max="3" step="1" value="3" />
          <div class="speed-ticks">
            <button class="lvl-btn" id="lvl-1" onclick="setSpeedLevel(1)">LOW</button>
            <button class="lvl-btn" id="lvl-2" onclick="setSpeedLevel(2)">MEDIUM</button>
            <button class="lvl-btn active" id="lvl-3" onclick="setSpeedLevel(3)">HIGH</button>
          </div>
        </div>
      </div>
    </div>

    <!-- RIGHT COLUMN: WEDGE + 3-DOF ARM -->
    <div class="col-right">

      <!-- Front Wedge / Forklift (Standard Slider without Angle Labels) -->
      <div class="card card-wedge">
        <div class="card-title">
          <h2>Front Wedge / Forklift</h2>
          <span class="badge badge-amber">LIFT</span>
        </div>
        <div class="servo-row">
          <div class="slider-head">
            <span>Wedge Control</span>
          </div>
          <input type="range" id="slider-s0" class="slider-amber" step="0.01" min="0" max="180" value="90" />
        </div>
      </div>

      <!-- 3-DOF Robotic Arm -->
      <div class="card card-arm">
        <div class="card-title">
          <h2>3-DOF Robotic Arm</h2>
          <span class="badge badge-green">ARM</span>
        </div>

        <div class="arm-grid">
          <!-- Shoulder: 0 to 90 degrees max -->
          <div class="servo-row">
            <div class="slider-head">
              <span>1. Shoulder (Max 90&deg;)</span>
              <span class="val-tag" style="color:var(--emerald)" id="val-s1">45&deg;</span>
            </div>
            <input type="range" id="slider-s1" class="slider-green" step="0.01" min="0" max="90" value="45" />
          </div>

          <!-- Elbow: 0 to 90 degrees -->
          <div class="servo-row">
            <div class="slider-head">
              <span>2. Elbow</span>
              <span class="val-tag" style="color:var(--emerald)" id="val-s2">45&deg;</span>
            </div>
            <input type="range" id="slider-s2" class="slider-green" step="0.01" min="0" max="90" value="45" />
          </div>

          <!-- Gripper: 0 to 90 degrees -->
          <div class="servo-row">
            <div class="slider-head">
              <span>3. Gripper</span>
              <span class="val-tag" style="color:var(--emerald)" id="val-s3">45&deg;</span>
            </div>
            <input type="range" id="slider-s3" class="slider-green" step="0.01" min="0" max="90" value="45" />

          </div>
        </div>
      </div>

    </div>
  </div>

  <script>
    let ws;
    let lastSend = 0;
    const levelNames = { 1: 'LOW', 2: 'MEDIUM', 3: 'HIGH' };

    function connectWS() {
      ws = new WebSocket(`ws://${window.location.hostname}/ws`);

      ws.onopen = () => {
        document.getElementById('wsDot').classList.add('online');
        document.getElementById('wsText').innerText = 'ONLINE';
      };

      ws.onclose = () => {
        stopDrive();
        document.getElementById('wsDot').classList.remove('online');
        document.getElementById('wsText').innerText = 'OFFLINE';
        setTimeout(connectWS, 1500);
      };

      ws.onmessage = (event) => {
        if (event.data.startsWith('SYNC:')) {
          const parts = event.data.substring(5).split(',');
          if (parts.length === 5) {
            updateSpeedUI(parseInt(parts[0]));
            updateServoUI(0, parts[1]);
            updateServoUI(1, 90 - Number(parts[2]));
            updateServoUI(2, parts[3]);
            updateServoUI(3, parts[4]);
          }
        }
      };
    }

    function sendCmd(cmd, force = false) {
      const now = Date.now();
      if (!force && now - lastSend < 25) return;
      lastSend = now;
      if (ws && ws.readyState === WebSocket.OPEN) {
        ws.send(cmd);
      }
    }

    // Full Screen + Landscape Lock Helper
    function toggleFullScreen() {
      const docEl = document.documentElement;
      const isFS = document.fullscreenElement || document.webkitFullscreenElement;

      if (!isFS) {
        const req = docEl.requestFullscreen || docEl.webkitRequestFullscreen;
        if (req) {
          req.call(docEl).then(() => {
            if (screen.orientation && screen.orientation.lock) {
              screen.orientation.lock('landscape').catch(() => {});
            }
          }).catch(() => {});
        }
      } else {
        const exit = document.exitFullscreen || document.webkitExitFullscreen;
        if (exit) exit.call(document);
      }
    }

    function updateFSButton() {
      const isFS = document.fullscreenElement || document.webkitFullscreenElement;
      document.getElementById('fsBtn').innerHTML = isFS ? '&#x2715; EXIT FULL' : '&#x26F6; FULL SCREEN';
    }
    document.addEventListener('fullscreenchange', updateFSButton);
    document.addEventListener('webkitfullscreenchange', updateFSButton);

    const held={drive:null,steer:null};
    let refresh;
    function publish(){
      clearInterval(refresh);
      if(!held.drive&&!held.steer){sendCmd('D:S',true);return;}
      const frame='D:'+(held.drive?.btn.dataset.dir??'')+(held.steer?.btn.dataset.dir??'');
      sendCmd(frame,true);
      refresh=setInterval(()=>sendCmd(frame,true),180);
    }
    function stopDrive(){
      for(const axis of ['drive','steer']){
        held[axis]?.btn.classList.remove('active');
        held[axis]=null;
      }
      publish();
    }
    document.querySelectorAll('.pad-btn').forEach(btn=>{
      const axis='LR'.includes(btn.dataset.dir)?'steer':'drive';
      btn.onpointerdown=e=>{
        e.preventDefault();
        if(btn.dataset.dir==='S'){stopDrive();sendCmd('HOLD',true);return;}
        if(held[axis]||ws.readyState!==WebSocket.OPEN)return;
        btn.setPointerCapture(e.pointerId);
        held[axis]={btn,id:e.pointerId};btn.classList.add('active');
        publish();
      };
      const release=e=>{
        if(held[axis]?.id!==e.pointerId||held[axis].btn!==btn)return;
        held[axis]=null;btn.classList.remove('active');publish();
      };
      btn.onlostpointercapture=btn.onpointercancel=btn.onpointerup=release;
      btn.onpointermove=e=>{
        const r=btn.getBoundingClientRect();
        if(e.clientX<r.left||e.clientX>r.right||e.clientY<r.top||e.clientY>r.bottom)release(e);
      };
    });
    window.addEventListener('blur',stopDrive);
    document.addEventListener('visibilitychange',()=>{if(document.hidden)stopDrive();});

    // 3-Level Speed Control
    const speedSlider = document.getElementById('slider-speed');
    function updateSpeedUI(lvl) {
      if (lvl < 1 || lvl > 3) lvl = 3;
      speedSlider.value = lvl;
      document.getElementById('val-speed').innerText = levelNames[lvl];
      [1, 2, 3].forEach(i => {
        document.getElementById(`lvl-${i}`).classList.toggle('active', i === lvl);
      });
    }

    function setSpeedLevel(lvl) {
      updateSpeedUI(lvl);
      sendCmd(`L:${lvl}`, true);
    }

    speedSlider.addEventListener('input', (e) => {
      setSpeedLevel(parseInt(e.target.value));
    });

    // Servo Sliders
    function updateServoUI(idx, val) {
      document.getElementById(`slider-s${idx}`).value = val;
      const label = document.getElementById(`val-s${idx}`);
      if (label) {
        label.innerHTML = `${Number(val).toFixed(2)}&deg;`;
      }
    }

    function setServo(idx, val) {
      updateServoUI(idx, val);
      sendCmd(`S${idx}:${(idx === 1 ? 90 - val : val).toFixed(2)}`, true);
    }

    [0, 1, 2, 3].forEach(idx => {
      const el=document.getElementById('slider-s'+idx);
      el.addEventListener('input',()=>setServo(idx,Number(el.value)));
      if(idx!==0)el.addEventListener('pointerdown',e=>{
        const rect=el.getBoundingClientRect();
        const thumb=12+(rect.width-24)*Number(el.value)/Number(el.max);
        if(Math.abs(e.clientX-rect.left-thumb)>15)e.preventDefault();
      });
    });
    function resetAll(){
      stopDrive();
      if(confirm('Slowly center all four servos?'))sendCmd('CENTER',true);
    }
    connectWS();
  </script>
</body>
</html>
)rawliteral";






