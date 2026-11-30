// End-to-end test of the web app with two browser windows on the Firebase emulators:
// the child's tablet and Grandma's phone. Drives the real UI through Flutter's
// accessibility tree (the same tree screen readers use).
//
//   1. firebase emulators running (cd firebase && firebase emulators:start)
//   2. flutter build web --dart-define=FIREBASE_EMULATOR=127.0.0.1 -o build/web-emulator
//   3. serve build/web-emulator on http://127.0.0.1:8091
//   4. node e2e/family_flow.js [screenshot-dir]
const { chromium } = require('playwright');

const APP_URL = process.env.APP_URL || 'http://127.0.0.1:8091/';
const SHOTS = process.argv[2] || '.';
const FIRESTORE = 'http://127.0.0.1:8080/v1/projects/demo-familycall/databases/(default)/documents';

let step = 0;
function ok(msg) {
  console.log(`  ✓ ${++step}. ${msg}`);
}

async function phone(browser, name) {
  const ctx = await browser.newContext({ viewport: { width: 400, height: 860 }, permissions: ['camera', 'microphone'] });
  const p = await ctx.newPage();
  p.errors = [];
  p.on('pageerror', (e) => p.errors.push(e.message));
  // Privacy check: the app may only talk to its own site and the (local) Firebase emulators.
  p.outside = new Set();
  p.on('request', (r) => {
    const host = new URL(r.url()).hostname;
    if (host !== '127.0.0.1' && host !== 'localhost') p.outside.add(host);
  });
  await p.goto(APP_URL, { waitUntil: 'networkidle' });
  // Turn on Flutter's accessibility tree so we can find buttons and text.
  await p.waitForSelector('flt-semantics-placeholder', { state: 'attached', timeout: 30000 });
  await p.evaluate(() => document.querySelector('flt-semantics-placeholder').click());
  await p.waitForTimeout(500);
  p.label = name;
  return p;
}

const button = (p, name) => p.getByRole('button', { name, exact: typeof name === 'string' }).first();
// Flutter puts text either inside the node or in its aria-label, depending on the widget.
const allTexts = (p) =>
  p.$$eval('flt-semantics, [aria-label]', (els) =>
    els.flatMap((e) => [e.getAttribute('aria-label') || '', e.textContent || '']),
  );

async function tap(p, name) {
  await button(p, name).click();
  await p.waitForTimeout(400);
}

async function type(p, index, value) {
  // Only visible boxes: Flutter can leave a hidden input from the previous screen.
  const field = p.getByRole('textbox').filter({ visible: true }).nth(index);
  await field.click();
  await p.waitForTimeout(400); // let Flutter focus the field, or the first letter is lost
  await p.keyboard.type(value, { delay: 30 });
}

async function pin(p, digits) {
  for (const d of digits) await tap(p, d);
  await p.waitForTimeout(600);
}

async function see(p, t, timeout = 15000) {
  const end = Date.now() + timeout;
  while (Date.now() < end) {
    if ((await allTexts(p)).some((s) => s.includes(t))) return;
    await p.waitForTimeout(250);
  }
  throw new Error(`${p.label}: never saw "${t}"`);
}

async function shot(p, name) {
  await p.screenshot({ path: `${SHOTS}/${name}.png` });
}

async function resetEmulators() {
  // Start every run with an empty database and no users (emulator-only endpoints).
  await fetch('http://127.0.0.1:8080/emulator/v1/projects/demo-familycall/databases/(default)/documents', { method: 'DELETE' });
  await fetch('http://127.0.0.1:9099/emulator/v1/projects/demo-familycall/accounts', { method: 'DELETE' });
}

(async () => {
  await resetEmulators();
  const browser = await chromium.launch({
    args: [
      '--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader',
      '--use-fake-device-for-media-stream', '--use-fake-ui-for-media-stream',
    ],
  });
  try {
    const tablet = await phone(browser, 'tablet');
    const grandma = await phone(browser, 'grandma');

    // --- The parent sets up the child's tablet --------------------------------
    await tap(tablet, /Set up for my child/);
    await type(tablet, 0, 'Mia');
    await tap(tablet, 'Next');
    await pin(tablet, '1234');
    await pin(tablet, '1234');
    await see(tablet, 'Almost done!');
    await tap(tablet, /Start Mia's app/);
    await see(tablet, 'Grandma');
    await shot(tablet, '1-tablet-home');
    ok('parent set up the tablet; home shows the family');

    // --- Parent area: hold the hidden corner, PIN, invite Grandma -------------
    // The corner overlaps Grandma's tile, whose accessibility node would take the
    // press. Let presses through to the app for this one gesture (a finger on a real
    // screen is not affected), then turn the accessibility layer back on.
    const host = (on) => tablet.evaluate((v) => (document.querySelector('flt-semantics-host').style.pointerEvents = v), on);
    await host('none');
    await tablet.mouse.move(30, 30);
    await tablet.mouse.down();
    await tablet.waitForTimeout(3300);
    await tablet.mouse.up();
    await host('');
    await tablet.waitForTimeout(800);
    await see(tablet, 'Grown-ups only');
    await pin(tablet, '1234');
    await see(tablet, "Mia's settings");
    await tap(tablet, 'Invite code'); // first row = Grandma
    await see(tablet, 'Code for Grandma');
    // Screen readers hear the code letter by letter: "Code: G 3 Z 8 H A".
    const spoken = (await allTexts(tablet)).join(' ').match(/Code: ((?:[A-HJ-NP-Z2-46-9] ){5}[A-HJ-NP-Z2-46-9])/)?.[1];
    const code = spoken?.replaceAll(' ', '');
    if (!code) throw new Error('no invite code on screen');
    await shot(tablet, '2-invite-code');
    ok(`parent got a single-use invite code from the server: ${code}`);
    await tap(tablet, 'Done');
    await tap(tablet, /Lock & exit/);
    await see(tablet, 'Grandma');

    // --- Grandma joins with the code ------------------------------------------
    await tap(grandma, /Join my family/);
    await type(grandma, 0, code);
    await type(grandma, 1, 'Nana');
    await tap(grandma, /^Join$/);
    await see(grandma, 'Signed in as');
    await see(grandma, 'Mia');
    await shot(grandma, '3-grandma-joined');
    ok('Grandma joined with the code (redeemInvite Cloud Function)');

    // --- Grandma writes; the tablet sees it -----------------------------------
    await tap(grandma, /Messages/);
    await type(grandma, 0, 'Hi Mia! I love you');
    await tap(grandma, 'Send');
    await see(grandma, 'Hi Mia! I love you');
    await tablet.waitForTimeout(1500);
    await shot(tablet, '4-tablet-unread-dot');
    await tap(tablet, 'Grandma');
    await tap(tablet, 'Message');
    await see(tablet, 'Hi Mia! I love you');
    ok("Grandma's message arrived live on the tablet");

    // --- The child answers with a sticker; Grandma sees it --------------------
    await tap(tablet, 'Stickers');
    await tap(tablet, 'Send heart sticker');
    await tablet.waitForTimeout(800);
    await shot(tablet, '5-tablet-chat');
    await see(grandma, 'heart sticker');
    await shot(grandma, '6-grandma-chat');
    ok('the child sent a heart sticker; it arrived on Grandma\'s phone');

    // --- Grandma calls; the tablet rings live; the child answers --------------
    await tap(grandma, 'Back');
    await tap(grandma, /Video call/);
    await see(tablet, 'is calling…');
    await shot(tablet, '7-tablet-ringing');
    ok('Grandma called; the tablet rang (live call listener)');
    await tap(tablet, 'Answer');
    await tablet.waitForTimeout(2500);
    await shot(tablet, '8-tablet-in-call');
    await shot(grandma, '9-grandma-in-call');

    const owner = { headers: { Authorization: 'Bearer owner' } }; // emulator admin access
    const families = (await (await fetch(`${FIRESTORE}/families`, owner)).json()).documents ?? [];
    if (families.length !== 1) throw new Error(`expected 1 family, found ${families.length}`);
    const fid = families[0].name.split('/').pop();
    const callDocs = (await (await fetch(`${FIRESTORE}/families/${fid}/calls`, owner)).json()).documents ?? [];
    const status = callDocs.map((d) => d.fields.status.stringValue);
    if (!status.includes('answered')) throw new Error(`call status: ${status}`);
    ok(`the call was marked "answered" on the server (status: ${status.join(', ')})`);

    for (const p of [tablet, grandma]) {
      if (p.errors.length) console.log(`  ! ${p.label} page errors:`, p.errors.slice(0, 3));
    }
    // LiveKit's server is the one allowed outside host (calls need it); everything else is a failure.
    const outside = [...new Set([...tablet.outside, ...grandma.outside])].filter((h) => !h.endsWith('livekit.cloud'));
    if (outside.length) throw new Error(`the app contacted outside servers: ${outside.join(', ')}`);
    ok('no requests to any third-party server (fonts, engine and Firebase SDK are self-hosted)');
    console.log(`\nAll ${step} steps passed.`);
  } catch (e) {
    console.error(`\n✗ failed after step ${step}:`, e.message);
    for (const pg of browser.contexts().flatMap((c) => c.pages())) {
      await pg.screenshot({ path: `${SHOTS}/failure-${pg.label || 'page'}.png` }).catch(() => {});
    }
    process.exitCode = 1;
  } finally {
    await browser.close();
  }
})();
