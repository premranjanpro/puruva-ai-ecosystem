import { playTone, playSuccessChime } from './audio.js';
import { buildCartoonExplorer, buildPuruvaBuddy } from './characters.js';
import { buildJungleWorld } from './world_jungle.js';
import { buildLearningCity } from './world_city.js';

const THREE = window.THREE;
let currentWorldId = new URLSearchParams(window.location.search).get('world') || 'jungle_mystery_01';

function emitToFlutter(payload) {
  const msg = Object.assign({ ts: Date.now(), adventure_id: currentWorldId }, payload);
  try {
    if (window.Puruva3DBridge && typeof window.Puruva3DBridge.postMessage === 'function') {
      window.Puruva3DBridge.postMessage(JSON.stringify(msg));
    }
  } catch (_) {}
  try {
    if (window.parent && window.parent !== window) {
      window.parent.postMessage({ source: 'puruva_3d', payload: msg }, '*');
    }
  } catch (_) {}
}

// ── Scene & Camera (with 360° Touch/Mouse Orbit!) ────────────────────────────
const container = document.getElementById('canvas-container');
const scene = new THREE.Scene();
const skyMorning = new THREE.Color(0x67d4ff);
const skyNoon = new THREE.Color(0x38bdf8);
const skySunset = new THREE.Color(0xfb923c);
const skyTwilight = new THREE.Color(0x1e1b4b);
let targetSkyColor = skyMorning.clone();
scene.background = skyMorning.clone();
scene.fog = new THREE.Fog(0x87e0ff, 26, 78);

const camera = new THREE.PerspectiveCamera(58, window.innerWidth / window.innerHeight, 0.1, 150);
const renderer = new THREE.WebGLRenderer({ antialias: true });
renderer.setSize(window.innerWidth, window.innerHeight);
renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
renderer.shadowMap.enabled = true;
container.insertBefore(renderer.domElement, container.firstChild);

scene.add(new THREE.HemisphereLight(0xfffbeb, 0x166534, 0.95));
const sun = new THREE.DirectionalLight(0xfff7ed, 1.15);
sun.position.set(16, 26, 14);
sun.castShadow = true;
sun.shadow.mapSize.width = 1024;
sun.shadow.mapSize.height = 1024;
scene.add(sun);

const starGroup = new THREE.Group();
for (let i = 0; i < 55; i++) {
  const st = new THREE.Mesh(new THREE.SphereGeometry(0.14, 6, 6), new THREE.MeshBasicMaterial({ color: 0xfef08a }));
  st.position.set((Math.random() - 0.5) * 75, 16 + Math.random() * 14, -10 - Math.random() * 45);
  starGroup.add(st);
}
starGroup.visible = false;
scene.add(starGroup);

// 360° Camera Orbit on Canvas Drag
let camYaw = 0;
let camPitch = 0.52;
let camDragging = false;
let lastPointerX = 0, lastPointerY = 0;
renderer.domElement.addEventListener('pointerdown', (e) => {
  camDragging = true; lastPointerX = e.clientX; lastPointerY = e.clientY;
});
window.addEventListener('pointermove', (e) => {
  if (!camDragging) return;
  const dx = e.clientX - lastPointerX;
  const dy = e.clientY - lastPointerY;
  lastPointerX = e.clientX; lastPointerY = e.clientY;
  camYaw -= dx * 0.008;
  camPitch = Math.max(0.22, Math.min(1.05, camPitch + dy * 0.006));
});
window.addEventListener('pointerup', () => { camDragging = false; });

// ── Worlds & Characters ──────────────────────────────────────────────────────
const jungle = buildJungleWorld(THREE, scene);
const city = buildLearningCity(THREE, scene);

let avatarGender = 'boy';
let player = buildCartoonExplorer(THREE, avatarGender);
player.position.set(0, 0, 2);
scene.add(player);

const puruvaBuddy = buildPuruvaBuddy(THREE);
scene.add(puruvaBuddy);

function setExplorerGender(gender, save = true) {
  avatarGender = gender === 'girl' ? 'girl' : 'boy';
  const oldPos = player.position.clone();
  const oldRot = player.rotation.y;
  scene.remove(player);
  player = buildCartoonExplorer(THREE, avatarGender);
  player.position.copy(oldPos);
  player.rotation.y = oldRot;
  scene.add(player);
  document.getElementById('btn-avatar').textContent = avatarGender === 'girl' ? '👧 Girl' : '👦 Boy';
  if (save) saveProgressToFlutter();
}

const glowRing = new THREE.Mesh(
  new THREE.RingGeometry(1.1, 1.4, 24),
  new THREE.MeshBasicMaterial({ color: 0xfde047, side: THREE.DoubleSide })
);
glowRing.rotation.x = -Math.PI / 2;
scene.add(glowRing);

const wayfinderArrow = new THREE.Mesh(
  new THREE.ConeGeometry(0.24, 0.55, 8),
  new THREE.MeshBasicMaterial({ color: 0xfacc15 })
);
wayfinderArrow.rotation.x = Math.PI / 2;
scene.add(wayfinderArrow);

const confettiParticles = [];
function spawnConfetti(origin) {
  const cols = [0xf43f5e, 0xfacc15, 0x4ade80, 0x38bdf8, 0xa855f7];
  for (let i = 0; i < 42; i++) {
    const p = new THREE.Mesh(new THREE.BoxGeometry(0.16, 0.16, 0.16), new THREE.MeshBasicMaterial({ color: cols[i % cols.length] }));
    p.position.copy(origin); p.position.y += 1.2;
    p.userData = { vx: (Math.random() - 0.5) * 0.22, vy: 0.14 + Math.random() * 0.18, vz: (Math.random() - 0.5) * 0.22 };
    scene.add(p); confettiParticles.push(p);
  }
}

function applyWorldVisibility() {
  const isCity = currentWorldId === 'learning_city_01';
  city.cityGroup.visible = isCity;
  jungle.jungleGroup.visible = !isCity;
  if (isCity) jungle.babyElephant.visible = false;
}
applyWorldVisibility();

// ── State & 12-Sticker Album ─────────────────────────────────────────────────
const STICKER_CATALOG = [
  { id: 'tracker', emoji: '🐾', name: 'Footprint Tracker' },
  { id: 'mango', emoji: '🥭', name: 'Mango Math Star' },
  { id: 'deer', emoji: '🦌', name: 'Deer Buddy' },
  { id: 'coco', emoji: '🐒', name: "Coco's Bestie" },
  { id: 'lotus', emoji: '🪷', name: 'River Counter' },
  { id: 'bridge', emoji: '🌈', name: 'Bridge Builder' },
  { id: 'drum', emoji: '🥁', name: 'Drum Master' },
  { id: 'campfire', emoji: '🔥', name: 'Storyteller' },
  { id: 'chest', emoji: '🔐', name: 'Lock Breaker' },
  { id: 'gem', emoji: '💎', name: 'Gem Hunter' },
  { id: 'butterfly', emoji: '🦋', name: 'Butterfly Catcher' },
  { id: 'hero', emoji: '🏆', name: 'Adventure Hero' },
];
const STAGE_STICKER = { 1: 'tracker', 2: 'mango', 3: 'deer', 4: 'coco', 5: 'lotus', 6: 'bridge', 9: 'chest' };

let unlockedStickers = new Set();
let collectedGems = new Set();
let questStage = 1;
let stars = 0;
let butterfliesCaught = 0;
let modalOpen = false;
let jumpVel = 0, playerJumpY = 0, spinLeft = 0;

const stickerCountEl = document.getElementById('sticker-count');
const gemCountEl = document.getElementById('gem-count');
const radarTempEl = document.getElementById('radar-temp');
const questTitle = document.getElementById('quest-title');
const questSub = document.getElementById('quest-sub');
const bubble = document.getElementById('puruva-bubble');
const btnInteract = document.getElementById('btn-interact');
const btnGem = document.getElementById('btn-gem');
const btnButterfly = document.getElementById('btn-butterfly');
const btnCare = document.getElementById('btn-care');

let bubbleTimer = null;
function showBubble(text, ms = 4200) {
  bubble.textContent = '🤖 Puruva: ' + text;
  bubble.style.display = 'block';
  clearTimeout(bubbleTimer);
  bubbleTimer = setTimeout(() => { bubble.style.display = 'none'; }, ms);
}

function unlockSticker(id) {
  if (unlockedStickers.has(id)) return;
  unlockedStickers.add(id);
  stickerCountEl.textContent = String(unlockedStickers.size);
}

function renderStickerBook() {
  const grid = document.getElementById('sticker-grid');
  grid.innerHTML = '';
  STICKER_CATALOG.forEach((s) => {
    const has = unlockedStickers.has(s.id);
    const div = document.createElement('div');
    div.className = 'sticker-tile' + (has ? ' unlocked' : '');
    div.innerHTML = `<span class="sticker-emoji">${has ? s.emoji : '🔒'}</span>${s.name}`;
    grid.appendChild(div);
  });
}

function saveProgressToFlutter() {
  emitToFlutter({
    event: 'progress_saved',
    quest_stage: questStage,
    stars_earned: stars,
    butterflies_caught: butterfliesCaught,
    avatar_gender: avatarGender,
    gems_collected: Array.from(collectedGems),
    stickers: Array.from(unlockedStickers),
    player_x: Number(player.position.x.toFixed(2)),
    player_z: Number(player.position.z.toFixed(2)),
  });
}

function updateAtmosphere() {
  if (questStage <= 3 || currentWorldId === 'learning_city_01') {
    targetSkyColor.copy(skyMorning); starGroup.visible = false;
    jungle.fireflies.forEach((f) => { f.visible = false; }); sun.intensity = 1.15;
  } else if (questStage <= 6) {
    targetSkyColor.copy(skyNoon); starGroup.visible = false;
    jungle.fireflies.forEach((f) => { f.visible = false; }); sun.intensity = 1.05;
  } else if (questStage <= 8) {
    targetSkyColor.copy(skySunset); starGroup.visible = false;
    jungle.fireflies.forEach((f) => { f.visible = true; }); sun.intensity = 0.8;
  } else {
    targetSkyColor.copy(skyTwilight); starGroup.visible = true;
    jungle.fireflies.forEach((f) => { f.visible = true; }); sun.intensity = 0.55;
  }
}

function updateQuestUI() {
  stickerCountEl.textContent = String(unlockedStickers.size);
  gemCountEl.textContent = String(collectedGems.size);
  updateAtmosphere();
  btnCare.style.display = (currentWorldId === 'jungle_mystery_01' && questStage >= 11) ? 'inline-block' : 'none';

  if (currentWorldId === 'learning_city_01') {
    const cs = city.cityStations;
    const cityMeta = {
      1: ['🏫 Quest 1/6: ABC Learning Park', 'Walk to the Blue ABC Park on the left!', cs[1].position.x, cs[1].position.z + 2.4],
      2: ['🍎 Quest 2/6: Fruit & Veggie Garden', 'Visit the Green Fruit Garden on the right!', cs[2].position.x, cs[2].position.z + 2.4],
      3: ['🔢 Quest 3/6: Maths World Tower', 'Walk to the Orange Maths Tower!', cs[3].position.x, cs[3].position.z + 2.4],
      4: ['🪔 Quest 4/6: Hindi Varnamala Bhavan', 'Visit the Pink Hindi Bhavan!', cs[4].position.x, cs[4].position.z + 2.4],
      5: ['🔬 Quest 5/6: Science Lab Dome', 'Explore the Purple Science Lab!', cs[5].position.x, cs[5].position.z + 2.4],
      6: ['🏥 Quest 6/6: City Helpers & Hospital', 'Visit the Red City Hospital!', cs[6].position.x, cs[6].position.z + 2.4],
    };
    if (cityMeta[questStage]) {
      const [t, s, gx, gz] = cityMeta[questStage];
      questTitle.textContent = t; questSub.textContent = s;
      glowRing.position.set(gx, 0.08, gz); glowRing.visible = true;
    } else {
      questTitle.textContent = '🏆 Learning City Champion!';
      questSub.textContent = 'All 6 City Stations completed! Hunt Gems or Restart!';
      glowRing.visible = false;
    }
    return;
  }

  const meta = {
    1: ['🌳 Quest 1/10: Glowing Footprints', 'Walk to the glowing footprints ahead!', jungle.footprints.position.x, jungle.footprints.position.z - 1],
    2: ['🥭 Quest 2/10: Magic Mango Math', 'Go LEFT to the Magic Mango Tree!', jungle.mangoTree.position.x, jungle.mangoTree.position.z + 1.8],
    3: ['🦌 Quest 3/10: Spotted Deer Quiz', 'Meet Spotted Deer near the river flowers!', jungle.deer.position.x, jungle.deer.position.z],
    4: ['🐒 Quest 4/10: Coco Monkey Riddles', 'Walk RIGHT to talk to Coco Monkey!', jungle.monkey.position.x, jungle.monkey.position.z],
    5: ['🪷 Quest 5/10: Lotus & Fish Count', 'Walk to the Pink River Sign!', jungle.riverSign.position.x, jungle.riverSign.position.z],
    6: ['🌈 Quest 6/10: Rainbow Bridge', 'Fix the missing Rainbow Bridge planks!', jungle.bridgeSign.position.x, jungle.bridgeSign.position.z],
    7: ['🥁 Quest 7/10: Jungle Drum Beats', 'Cross bridge & play the 3D Drums!', jungle.drumsCircle.position.x, jungle.drumsCircle.position.z],
    8: ['🔥 Quest 8/10: Campfire AI Story', 'Sit at the Campfire for an interactive story!', jungle.campfire.position.x, jungle.campfire.position.z],
    9: ['🔐 Quest 9/10: Crystal Cave Lock', 'Unlock the Golden Chest near the Cave!', jungle.chest.position.x, jungle.chest.position.z],
    10: ['🐘 Quest 10/10: Rescue Baby Elephant', 'Walk to Baby Elephant to finish!', jungle.babyElephant.position.x, jungle.babyElephant.position.z],
  };
  if (questStage >= 7) jungle.bridgePlanks.forEach((p) => { p.material.opacity = 1.0; });
  if (questStage >= 10) jungle.babyElephant.visible = true;

  if (meta[questStage]) {
    const [t, s, gx, gz] = meta[questStage];
    questTitle.textContent = t; questSub.textContent = s;
    glowRing.position.set(gx, 0.08, gz); glowRing.visible = true;
  } else {
    questTitle.textContent = '🏆 Jungle Mystery Complete!';
    questSub.textContent = 'Care for Baby Elephant or hunt all 10 Gems!';
    glowRing.visible = false;
  }
}

// ── Modals & Mini-Games ──────────────────────────────────────────────────────
const puzzleModal = document.getElementById('puzzle-modal');
const puzzleTitle = document.getElementById('puzzle-title');
const puzzleQ = document.getElementById('puzzle-q');
const puzzleOpts = document.getElementById('puzzle-options');
const puzzleFb = document.getElementById('puzzle-feedback');

function openMiniPuzzle({ title, question, options, onCorrect }) {
  modalOpen = true;
  puzzleTitle.textContent = title;
  puzzleQ.textContent = question;
  puzzleFb.textContent = '';
  puzzleOpts.innerHTML = '';
  const cls = ['green', 'orange', 'purple'];
  options.forEach((opt, i) => {
    const b = document.createElement('button');
    b.className = 'puz-btn ' + cls[i % cls.length];
    b.textContent = opt.label;
    b.onclick = () => {
      if (opt.correct || opt.branch) {
        playSuccessChime();
        puzzleFb.textContent = opt.fb || '🎉 Shabash Champ! Bilkul Sahi!';
        setTimeout(() => {
          puzzleModal.style.display = 'none'; modalOpen = false; onCorrect(opt);
        }, 600);
      } else {
        playTone(220, 0.18, 'sawtooth');
        puzzleFb.textContent = opt.hint || 'Ek baar aur try karo Champ! 💪';
      }
    };
    puzzleOpts.appendChild(b);
  });
  puzzleModal.style.display = 'flex';
}

function renderApiPuzzleModal(card) {
  if (!card) return;
  let attempts = 0;
  modalOpen = true;
  puzzleTitle.textContent = card.title || '🌟 Study Challenge';
  puzzleQ.textContent = card.question || 'Solve this challenge!';
  puzzleFb.textContent = '';
  puzzleOpts.innerHTML = '';
  const cls = ['green', 'orange', 'purple'];
  (Array.isArray(card.options) ? card.options : []).forEach((optText, i) => {
    const b = document.createElement('button');
    b.className = 'puz-btn ' + cls[i % cls.length];
    b.textContent = String(optText);
    b.onclick = () => {
      attempts += 1;
      const correctIdx = Number(card.correct_index ?? 0);
      const isCorrect = (i === correctIdx) || (String(optText).trim() === String(card.correct || '').trim());
      emitToFlutter({
        event: 'puzzle_answered',
        quest_stage: questStage,
        puzzle_id: card.id || '',
        selected_option: String(optText),
        is_correct: isCorrect,
        attempt_count: attempts,
        clue: card.clue || '',
        fact: card.fact || '',
        correct_answer: card.correct || '',
        reward_stars: Number(card.reward_stars || 3),
      });
      if (!isCorrect) {
        playTone(220, 0.18, 'sawtooth');
        puzzleFb.textContent = 'Puruva clue de rahi hai...';
      } else {
        playSuccessChime();
        puzzleFb.textContent = '🎉 Bilkul Sahi! Agla rasta khul raha hai...';
      }
    };
    puzzleOpts.appendChild(b);
  });
  puzzleModal.style.display = 'flex';
}

// 3D Drums Simon-Says
const drumModal = document.getElementById('drum-modal');
const drumStatus = document.getElementById('drum-status');
const drumPads = Array.from(document.querySelectorAll('.drum-pad'));
const drumFreqs = [261.6, 329.6, 392.0, 523.2];
let drumSeq = [], drumPlayerIdx = 0, drumRound = 1, drumLocked = true;

function flashPad(idx) {
  const pad = drumPads[idx];
  if (!pad) return;
  pad.classList.add('lit');
  playTone(drumFreqs[idx], 0.22, 'triangle');
  setTimeout(() => pad.classList.remove('lit'), 320);
}
function playDrumSequence() {
  drumLocked = true; drumPlayerIdx = 0;
  drumStatus.textContent = `Round ${drumRound}/3: Watch carefully...`;
  drumSeq.forEach((padIdx, step) => setTimeout(() => flashPad(padIdx), 550 * (step + 1)));
  setTimeout(() => { drumLocked = false; drumStatus.textContent = `Round ${drumRound}/3: Your turn! Tap ${drumSeq.length} drums!`; }, 550 * (drumSeq.length + 1));
}
function startDrumGame() {
  modalOpen = true; drumRound = 1;
  drumSeq = [Math.floor(Math.random() * 4), Math.floor(Math.random() * 4)];
  drumModal.style.display = 'flex'; playDrumSequence();
}
document.getElementById('btn-drum-replay').addEventListener('click', () => { if (!drumLocked) playDrumSequence(); });
drumPads.forEach((pad) => {
  pad.addEventListener('click', () => {
    if (drumLocked) return;
    const idx = Number(pad.dataset.idx); flashPad(idx);
    if (idx === drumSeq[drumPlayerIdx]) {
      drumPlayerIdx++;
      if (drumPlayerIdx >= drumSeq.length) {
        drumLocked = true;
        if (drumRound >= 3) {
          drumStatus.textContent = '🎉 Drum Master! Cave Spirit woke up!';
          setTimeout(() => {
            drumModal.style.display = 'none'; modalOpen = false;
            stars += 6; questStage = 8; unlockSticker('drum');
            spawnConfetti(jungle.drumsCircle.position);
            showBubble('Drum Master Sticker mila! Ab Campfire Story par chalo!');
            emitToFlutter({ event: 'puzzle_completed', puzzle_id: 'jungle_drums', reward_stars: 6 });
            updateQuestUI(); saveProgressToFlutter();
          }, 750);
        } else {
          drumRound++; drumSeq.push(Math.floor(Math.random() * 4));
          drumStatus.textContent = 'Shabash! Next round!'; setTimeout(playDrumSequence, 800);
        }
      }
    } else {
      playTone(180, 0.25, 'sawtooth');
      drumStatus.textContent = 'Oops! Let us watch the beats again!'; setTimeout(playDrumSequence, 900);
    }
  });
});

function startCampfireStory(step = 1) {
  if (step === 1) {
    openMiniPuzzle({
      title: '🔥 Campfire Story — Chapter 1/3',
      question: 'Raat ho rahi hai aur Campfire chamak raha hai! Story mein hum pehle kahan chalein?',
      options: [
        { label: '🦉 Wise Owl se secret poochhein', branch: true, fb: 'Owl ne bataya!' },
        { label: '🌟 Glowing River ke paas dekhein', branch: true, fb: 'River mein magic dikha!' },
      ],
      onCorrect: (opt) => { emitToFlutter({ event: 'story_choice', chapter: 1, choice: opt.label }); startCampfireStory(2); },
    });
  } else if (step === 2) {
    openMiniPuzzle({
      title: '🔥 Campfire Story — Chapter 2/3',
      question: 'Raste mein ek Golden Key ped par latki hai! Tum kya karoge?',
      options: [
        { label: '🦘 Jump karke Golden Key pakdein', branch: true, fb: 'Awesome jump!' },
        { label: '🐒 Coco Monkey ki madad maangein', branch: true, fb: 'Teamwork rocks!' },
      ],
      onCorrect: (opt) => { emitToFlutter({ event: 'story_choice', chapter: 2, choice: opt.label }); startCampfireStory(3); },
    });
  } else {
    openMiniPuzzle({
      title: '🔥 Campfire Story — Finale!',
      question: 'Baby Elephant cave ke andar hai! Campfire song gakar usko bulayein?',
      options: [
        { label: '🎶 "Haathi Raja Kahan Chale!"', branch: true, fb: 'Baby Elephant ne sun liya!' },
        { label: '🪄 Magic Spell: "Chamko Jugnu!"', branch: true, fb: 'Fireflies ne rasta dikhaya!' },
      ],
      onCorrect: (opt) => {
        stars += 6; questStage = 9; unlockSticker('campfire');
        spawnConfetti(jungle.campfire.position);
        showBubble('Storyteller Sticker mila! Ab Cave ke Golden Chest par chalo!');
        emitToFlutter({ event: 'puzzle_completed', puzzle_id: 'campfire_story', reward_stars: 6, choice: opt.label });
        updateQuestUI(); saveProgressToFlutter();
      },
    });
  }
}

btnCare.addEventListener('click', () => {
  openMiniPuzzle({
    title: '🐘 Baby Elephant Care & Play!',
    question: 'Baby Elephant bahut khush hai! Uske saath kya karna chahte ho?',
    options: [
      { label: '🥭 Feed Sweet Mangoes (+1 ⭐)', branch: true, fb: 'Yum yum!' },
      { label: '💦 Splash River Water (+1 ⭐)', branch: true, fb: 'Splash!' },
      { label: '💃 Dance Together! (+1 ⭐)', branch: true, fb: 'Hurray!' },
    ],
    onCorrect: () => {
      stars += 1; jumpVel = 8.0; spinLeft = Math.PI * 2;
      spawnConfetti(jungle.babyElephant.position);
      showBubble('Baby Elephant: "Thank you dost!" +1 Star! 🐘💕');
      emitToFlutter({ event: 'object_interacted', object_id: 'elephant_care', reward_stars: 1 });
      updateQuestUI(); saveProgressToFlutter();
    },
  });
});

function triggerCurrentQuestInteraction() {
  if (modalOpen) return;
  if (currentWorldId === 'learning_city_01') {
    if (questStage <= 6) {
      showBubble('Puruva Study Material se Learning City challenge laa rahi hai...', 2500);
      emitToFlutter({ event: 'quest_puzzle_requested', quest_stage: questStage });
    }
    return;
  }
  if ([1, 2, 3, 4, 5, 6, 9].includes(questStage)) {
    showBubble('Puruva Study Material se naya challenge laa rahi hai...', 2500);
    emitToFlutter({ event: 'quest_puzzle_requested', quest_stage: questStage });
  } else if (questStage === 7) startDrumGame();
  else if (questStage === 8) startCampfireStory(1);
  else if (questStage === 10) {
    stars += 10; questStage = 11; unlockSticker('hero');
    playSuccessChime(); spawnConfetti(jungle.babyElephant.position);
    showBubble('🎉 Jungle Hero Sticker unlocked! Baby Elephant bach gaya! +10 Stars!', 6000);
    emitToFlutter({ event: 'adventure_completed', badge: 'Jungle Hero', reward_stars: 10 });
    updateQuestUI(); saveProgressToFlutter();
  }
}

// ── UI Button Bindings ───────────────────────────────────────────────────────
btnInteract.addEventListener('click', triggerCurrentQuestInteraction);
document.getElementById('btn-jump').addEventListener('click', () => {
  if (playerJumpY <= 0.02) { jumpVel = 8.5; spinLeft = Math.PI * 2; playTone(440, 0.12, 'sine'); }
});
document.getElementById('btn-avatar').addEventListener('click', () => { document.getElementById('avatar-modal').style.display = 'flex'; });
document.getElementById('pick-boy').addEventListener('click', () => { setExplorerGender('boy'); document.getElementById('avatar-modal').style.display = 'none'; showBubble('Awesome Boy Explorer!'); });
document.getElementById('pick-girl').addEventListener('click', () => { setExplorerGender('girl'); document.getElementById('avatar-modal').style.display = 'none'; showBubble('Awesome Girl Explorer!'); });
document.getElementById('btn-stickers').addEventListener('click', () => { renderStickerBook(); document.getElementById('sticker-modal').style.display = 'flex'; });
document.getElementById('btn-close-stickers').addEventListener('click', () => { document.getElementById('sticker-modal').style.display = 'none'; });
document.getElementById('btn-hint').addEventListener('click', () => {
  emitToFlutter({ event: 'child_stuck', stage: questStage });
  showBubble('Yellow glowing circle ki taraf chalo — wahan agla mission hai!');
});
document.getElementById('btn-reset').addEventListener('click', () => {
  player.position.set(0, 0, 2);
  questStage = 1; stars = 0; butterfliesCaught = 0;
  unlockedStickers.clear(); collectedGems.clear();
  jungle.babyElephant.visible = false;
  jungle.bridgePlanks.forEach((p) => { p.material.opacity = 0.25; });
  jungle.butterflies.forEach((bf) => { bf.userData.caught = false; bf.visible = true; });
  jungle.gems.forEach((gm) => { gm.userData.collected = false; gm.visible = true; });
  updateQuestUI(); saveProgressToFlutter();
  showBubble('Naya Adventure shuru!');
});

// ── Joystick & Keyboard ──────────────────────────────────────────────────────
const keys = {};
window.addEventListener('keydown', (e) => {
  keys[e.key.toLowerCase()] = true;
  if (e.key === ' ' && playerJumpY <= 0.02) { jumpVel = 8.5; spinLeft = Math.PI * 2; playTone(440, 0.12, 'sine'); }
});
window.addEventListener('keyup', (e) => { keys[e.key.toLowerCase()] = false; });

let joyX = 0, joyY = 0, joyActive = false;
const joyBase = document.getElementById('joystick-base');
const joyKnob = document.getElementById('joystick-knob');
function updateJoystick(cx, cy) {
  const rect = joyBase.getBoundingClientRect();
  const centerX = rect.left + rect.width / 2, centerY = rect.top + rect.height / 2;
  let dx = cx - centerX, dy = cy - centerY;
  const maxR = 34, dist = Math.hypot(dx, dy);
  if (dist > maxR) { dx = (dx / dist) * maxR; dy = (dy / dist) * maxR; }
  joyKnob.style.left = (31 + dx) + 'px'; joyKnob.style.top = (31 + dy) + 'px';
  joyX = dx / maxR; joyY = dy / maxR;
}
joyBase.addEventListener('pointerdown', (e) => { e.stopPropagation(); joyActive = true; joyBase.setPointerCapture(e.pointerId); updateJoystick(e.clientX, e.clientY); });
joyBase.addEventListener('pointermove', (e) => { if (joyActive) updateJoystick(e.clientX, e.clientY); });
const resetJoy = () => { joyActive = false; joyX = 0; joyY = 0; joyKnob.style.left = '31px'; joyKnob.style.top = '31px'; };
joyBase.addEventListener('pointerup', resetJoy);
joyBase.addEventListener('pointercancel', resetJoy);

// ── Flutter -> 3D Actions ────────────────────────────────────────────────────
window.handleFlutterAction = function (action) {
  if (!action || typeof action !== 'object') return;
  const t = action.type || action.action || '';
  if (t === 'set_world' && typeof action.adventure_id === 'string') {
    currentWorldId = action.adventure_id; applyWorldVisibility(); updateQuestUI(); return;
  }
  if (t === 'restore_progress') {
    const s = Number(action.quest_stage || 1);
    if (s >= 1 && s <= 11) questStage = s;
    stars = Number(action.stars_earned || 0);
    butterfliesCaught = Number(action.butterflies_caught || 0);
    if (Array.isArray(action.stickers)) unlockedStickers = new Set(action.stickers);
    if (Array.isArray(action.gems_collected)) {
      collectedGems = new Set(action.gems_collected);
      jungle.gems.forEach((gm) => { if (collectedGems.has(gm.userData.id)) { gm.userData.collected = true; gm.visible = false; } });
    }
    if (typeof action.avatar_gender === 'string') setExplorerGender(action.avatar_gender, false);
    else if (!action.quest_stage || Number(action.quest_stage) <= 1) document.getElementById('avatar-modal').style.display = 'flex';
    if (typeof action.player_x === 'number' && typeof action.player_z === 'number') player.position.set(action.player_x, 0, action.player_z);
    updateQuestUI();
    if (questStage > 1 && questStage <= 10) showBubble('Welcome back Champ! Quest ' + questStage + ' se continue karte hain!', 4200);
    return;
  }
  if (t === 'show_api_puzzle') { renderApiPuzzleModal(action.puzzle_card); return; }
  if (t === 'puzzle_unlock_next') {
    puzzleModal.style.display = 'none'; modalOpen = false;
    stars += Number(action.reward_stars || 3);
    const stickerId = STAGE_STICKER[questStage];
    if (stickerId) unlockSticker(stickerId);
    questStage += 1;
    if (currentWorldId === 'jungle_mystery_01' && questStage >= 10) jungle.babyElephant.visible = true;
    if (currentWorldId === 'learning_city_01' && questStage > 6) {
      unlockSticker('hero');
      emitToFlutter({ event: 'adventure_completed', badge: 'City Champion', reward_stars: 10 });
    }
    spawnConfetti(player.position);
    showBubble(action.speech || 'Shabash! Agla mission unlock ho gaya!', 4800);
    updateQuestUI(); saveProgressToFlutter();
    return;
  }
  if (t === 'show_hint' || t === 'puruva_speak') {
    if (modalOpen && action.text) puzzleFb.textContent = action.text;
    showBubble(action.text || 'Chalo aage dekhte hain!', 5000);
  } else if (t === 'puruva_celebrate' || t === 'puruva_spell') {
    playSuccessChime(); spawnConfetti(player.position);
    jumpVel = 8.5; spinLeft = Math.PI * 2;
    showBubble(action.text || '🪄 Magic Sparkles! Shabash Champion! 🎉', 4500);
  } else if (t === 'puruva_sequence' && Array.isArray(action.actions)) {
    action.actions.forEach((a) => window.handleFlutterAction(a));
  }
};
window.addEventListener('message', (e) => {
  if (e.data && e.data.source === 'flutter_to_3d') window.handleFlutterAction(e.data.action);
});

// ── Collectibles & Main Loop ─────────────────────────────────────────────────
let lastTime = performance.now();
let nearestButterfly = null, nearestGem = null;

btnButterfly.addEventListener('click', () => {
  if (!nearestButterfly || nearestButterfly.userData.caught) return;
  nearestButterfly.userData.caught = true; nearestButterfly.visible = false;
  stars += 1; butterfliesCaught += 1; unlockSticker('butterfly');
  playSuccessChime(); spawnConfetti(nearestButterfly.position);
  showBubble('Glowing Butterfly pakad li! +1 Bonus Star! 🦋⭐');
  emitToFlutter({ event: 'object_interacted', object_id: 'butterfly', reward_stars: 1 });
  updateQuestUI(); saveProgressToFlutter();
});

btnGem.addEventListener('click', () => {
  if (!nearestGem || nearestGem.userData.collected) return;
  nearestGem.userData.collected = true; nearestGem.visible = false;
  collectedGems.add(nearestGem.userData.id);
  stars += 2; if (collectedGems.size >= 5) unlockSticker('gem');
  playSuccessChime(); spawnConfetti(nearestGem.position);
  showBubble(`💎 Hidden Gem mila (${collectedGems.size}/10)! +2 Stars!`);
  emitToFlutter({ event: 'object_interacted', object_id: 'hidden_gem', reward_stars: 2 });
  updateQuestUI(); saveProgressToFlutter();
});

function animate(now) {
  requestAnimationFrame(animate);
  const dt = Math.min((now - lastTime) / 1000, 0.05);
  lastTime = now;

  scene.background.lerp(targetSkyColor, 0.02);
  scene.fog.color.lerp(targetSkyColor, 0.02);

  jungle.waterfallDrops.forEach((dr) => { dr.position.y -= dr.userData.speed * dt; if (dr.position.y < 0.15) dr.position.y = 8.4; });
  jungle.birds.forEach((b) => {
    b.userData.angle += dt * 0.45;
    b.position.set(Math.cos(b.userData.angle) * b.userData.radius, b.userData.height + Math.sin(now * 0.004 + b.userData.angle) * 0.45, -14 + Math.sin(b.userData.angle) * b.userData.radius);
    b.rotation.y = -b.userData.angle;
  });
  if (glowRing.visible) {
    wayfinderArrow.visible = true;
    wayfinderArrow.position.set(player.position.x, player.position.y + 2.35 + Math.sin(now * 0.006) * 0.08, player.position.z);
    wayfinderArrow.lookAt(glowRing.position.x, wayfinderArrow.position.y, glowRing.position.z);
    wayfinderArrow.rotateX(Math.PI / 2);
  } else {
    wayfinderArrow.visible = false;
  }

  let mx = joyX, mz = joyY;
  if (keys['w'] || keys['arrowup']) mz -= 1;
  if (keys['s'] || keys['arrowdown']) mz += 1;
  if (keys['a'] || keys['arrowleft']) mx -= 1;
  if (keys['d'] || keys['arrowright']) mx += 1;

  const len = Math.hypot(mx, mz);
  let walkBob = 0;
  if (len > 0.05 && !modalOpen) {
    // Move relative to camera yaw so 360° orbit feels natural!
    mx /= Math.max(len, 1); mz /= Math.max(len, 1);
    const cosY = Math.cos(camYaw), sinY = Math.sin(camYaw);
    const wx = mx * cosY + mz * sinY;
    const wz = -mx * sinY + mz * cosY;
    const nextX = Math.max(-28, Math.min(28, player.position.x + wx * 6.5 * dt));
    const nextZ = Math.max(-34, Math.min(18, player.position.z + wz * 6.5 * dt));
    const tryingRiver = currentWorldId === 'jungle_mystery_01' && nextZ < -15.8 && nextZ > -20.2 && (nextX < 5.6 || nextX > 10.4);
    const bridgeLocked = currentWorldId === 'jungle_mystery_01' && questStage < 7 && nextZ < -16.2;
    if (!tryingRiver && !bridgeLocked) { player.position.x = nextX; player.position.z = nextZ; }
    player.rotation.y = Math.atan2(wx, wz);
    walkBob = Math.abs(Math.sin(now * 0.014)) * 0.14;
  }

  if (playerJumpY > 0 || jumpVel > 0) {
    playerJumpY += jumpVel * dt; jumpVel -= 24 * dt;
    if (playerJumpY <= 0) { playerJumpY = 0; jumpVel = 0; }
  }
  if (spinLeft > 0) {
    const step = Math.min(spinLeft, dt * 12);
    player.rotation.y += step; spinLeft -= step;
  }
  player.position.y = playerJumpY + walkBob;

  const limbs = player.userData || {};
  if (limbs.leftLeg && limbs.rightLeg && limbs.leftArm && limbs.rightArm) {
    if (playerJumpY > 0.1) {
      limbs.leftArm.rotation.x = -2.4; limbs.rightArm.rotation.x = -2.4;
      limbs.leftLeg.rotation.x = 0.4; limbs.rightLeg.rotation.x = -0.4;
    } else if (len > 0.05 && !modalOpen) {
      const swing = Math.sin(now * 0.014) * 0.7;
      limbs.leftLeg.rotation.x = swing; limbs.rightLeg.rotation.x = -swing;
      limbs.leftArm.rotation.x = -swing * 0.8; limbs.rightArm.rotation.x = swing * 0.8;
    } else {
      limbs.leftLeg.rotation.x = 0; limbs.rightLeg.rotation.x = 0;
      limbs.leftArm.rotation.x = 0; limbs.rightArm.rotation.x = 0;
    }
  }

  puruvaBuddy.position.lerp(new THREE.Vector3(player.position.x + 1.25, 0.75 + Math.sin(now * 0.004) * 0.16 + playerJumpY * 0.6, player.position.z + 0.6), 0.08);
  if (bubble.style.display === 'block') {
    puruvaBuddy.lookAt(player.position.x, puruvaBuddy.position.y + 0.9, player.position.z);
    if (puruvaBuddy.userData.rightArm) puruvaBuddy.userData.rightArm.rotation.z = -0.8 + Math.sin(now * 0.015) * 0.45;
  } else {
    puruvaBuddy.lookAt(glowRing.position.x, puruvaBuddy.position.y + 0.8, glowRing.position.z);
    if (puruvaBuddy.userData.rightArm) puruvaBuddy.userData.rightArm.rotation.z = -0.35;
  }
  puruvaBuddy.userData.halo.rotation.z += dt * 1.8;

  jungle.swayTrees.forEach((t, i) => { t.rotation.z = Math.sin(now * 0.0015 + i) * 0.025; });
  jungle.clouds.forEach((c) => { c.position.x += dt * 0.4; if (c.position.x > 28) c.position.x = -28; });
  jungle.monkey.position.y = Math.abs(Math.sin(now * 0.005)) * 0.35;
  jungle.deer.rotation.y = Math.sin(now * 0.0015) * 0.3;
  jungle.flame.scale.y = 0.9 + Math.sin(now * 0.015) * 0.2;
  glowRing.scale.setScalar(1 + Math.sin(now * 0.006) * 0.12);

  if (questStage >= 7) {
    jungle.fireflies.forEach((ff) => {
      ff.position.y = ff.userData.base.y + Math.sin(now * 0.003 + ff.userData.phase) * 0.5;
      ff.position.x = ff.userData.base.x + Math.cos(now * 0.002 + ff.userData.phase) * 0.8;
    });
  }

  nearestGem = null; let minGemDist = 999;
  jungle.gems.forEach((gm) => {
    if (gm.userData.collected) return;
    gm.rotation.y += dt * 2.4;
    const d = Math.hypot(player.position.x - gm.position.x, player.position.z - gm.position.z);
    if (d < minGemDist) { minGemDist = d; if (d < 2.8) nearestGem = gm; }
  });
  btnGem.style.display = nearestGem ? 'inline-block' : 'none';
  if (collectedGems.size >= 10) radarTempEl.textContent = '🎉 All Found!';
  else if (minGemDist < 4) radarTempEl.textContent = '🔥 Very Hot!';
  else if (minGemDist < 10) radarTempEl.textContent = '🌤️ Warm';
  else radarTempEl.textContent = '❄️ Cold';

  nearestButterfly = null; let minBfDist = 99;
  jungle.butterflies.forEach((bf) => {
    if (bf.userData.caught) return;
    bf.position.y = bf.userData.basePos.y + Math.sin(now * 0.004 + bf.userData.phase) * 0.45;
    bf.position.x = bf.userData.basePos.x + Math.cos(now * 0.002 + bf.userData.phase) * 0.9;
    bf.rotation.y += dt * 3;
    const d = Math.hypot(player.position.x - bf.position.x, player.position.z - bf.position.z);
    if (d < 3.0 && d < minBfDist) { minBfDist = d; nearestButterfly = bf; }
  });
  btnButterfly.style.display = nearestButterfly ? 'inline-block' : 'none';

  const cs = city.cityStations;
  const targets = currentWorldId === 'learning_city_01'
    ? {
        1: [cs[1].position, '🏫 Enter ABC Park!'],
        2: [cs[2].position, '🍎 Enter Fruit Garden!'],
        3: [cs[3].position, '🔢 Enter Maths Tower!'],
        4: [cs[4].position, '🪔 Enter Hindi Bhavan!'],
        5: [cs[5].position, '🔬 Enter Science Lab!'],
        6: [cs[6].position, '🏥 Enter City Hospital!'],
      }
    : {
        1: [jungle.footprints.position, '🔍 Inspect Footprints'],
        2: [jungle.mangoTree.position, '🥭 Count Mangoes!'],
        3: [jungle.deer.position, '🦌 Talk to Deer'],
        4: [jungle.monkey.position, '🐒 Talk to Coco'],
        5: [jungle.riverSign.position, '🪷 Count Lotuses!'],
        6: [jungle.bridgeSign.position, '🌈 Fix Bridge!'],
        7: [jungle.drumsCircle.position, '🥁 Play 3D Drums!'],
        8: [jungle.campfire.position, '🔥 Campfire Story!'],
        9: [jungle.chest.position, '🔐 Unlock Chest!'],
        10: [jungle.babyElephant.position, '🐘 Rescue Baby Elephant!'],
      };
  const cur = targets[questStage];
  if (cur && Math.hypot(player.position.x - cur[0].x, player.position.z - cur[0].z) < 4.2) {
    btnInteract.textContent = cur[1]; btnInteract.style.display = 'inline-block';
  } else {
    btnInteract.style.display = 'none';
  }

  for (let i = confettiParticles.length - 1; i >= 0; i--) {
    const p = confettiParticles[i];
    p.position.x += p.userData.vx; p.position.y += p.userData.vy; p.position.z += p.userData.vz;
    p.userData.vy -= 0.006; p.rotation.x += 0.1; p.rotation.y += 0.12;
    if (p.position.y < 0) { scene.remove(p); confettiParticles.splice(i, 1); }
  }

  // 360° Orbit Camera Follow
  const camDist = 8.4;
  const camTarget = new THREE.Vector3(
    player.position.x + Math.sin(camYaw) * Math.cos(camPitch) * camDist,
    player.position.y + 1.5 + Math.sin(camPitch) * camDist,
    player.position.z + Math.cos(camYaw) * Math.cos(camPitch) * camDist
  );
  camera.position.lerp(camTarget, 0.12);
  camera.lookAt(player.position.x, player.position.y + 1.1, player.position.z);
  renderer.render(scene, camera);
}

window.addEventListener('resize', () => {
  camera.aspect = window.innerWidth / window.innerHeight;
  camera.updateProjectionMatrix();
  renderer.setSize(window.innerWidth, window.innerHeight);
});

updateQuestUI();
requestAnimationFrame(animate);
emitToFlutter({ event: 'adventure_ready', world: currentWorldId });
showBubble('Namaste Champ! Drag screen to rotate 360° & explore!', 4500);
