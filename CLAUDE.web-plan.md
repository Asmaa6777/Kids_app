# CLAUDE.md — Family Call (working title)

A safe, kid-friendly communication app for a 6-year-old. She can call, message and play games **only** with approved family members. No ads, no strangers, no way to reach anyone outside the family.

**Phase 1 (current): a web app.** Everything below is built as a website first, installed on the device as a PWA. A native Android wrapper comes later, only to add the full device lock.

## 1. Why this exists

- The child currently uses WhatsApp/Messenger on her mom's phone.
- She sends random messages to random people, sees ads, and the environment isn't controlled.
- Goal: a closed, ad-free, family-only space where she can call, send messages and voice notes, and play together with us.

**The core idea:** the problem was never that she messages people. It's that she can reach *anyone*. So this app keeps the messaging and removes the open world — every person she can reach is one the parent approved.

## 2. Users

| Role | Who | What they do |
|---|---|---|
| Child | 6 years old, cannot read well yet | Taps a family member's photo to call, message or play. |
| Parent (admin) | Her mom | Manages contacts, PIN, time limits. Only one who can exit the lock. |
| Family member | Aunts, uncles, grandparents, cousins | Call, message and play with the child. Use the same website on their own phones. |

## 3. What a website can and cannot do

Be honest about this from the start, because it changes one requirement.

**A website can do almost all of it.** Video and voice calls, voice notes, stickers, drawings, photos, live shared games and face filters all work in a modern mobile browser. None of this needs a native app.

**A website cannot lock her inside itself.** A browser tab can always be closed. There is no web API for kiosk mode, and there never will be — it would be a security hole if a website could take over a phone. So the "she can't leave the app" requirement is the one thing Phase 1 cannot fully deliver.

**What Phase 1 does instead — four layers that together get most of the way:**

1. **Install as a PWA.** Added to the home screen, it opens in `standalone` display mode: no address bar, no tabs, no browser UI. She can't type a URL because there's nowhere to type one. It looks and feels like an app.
2. **Android Screen Pinning.** The parent pins the installed PWA. Exiting needs a two-button gesture plus the device PIN. On iPad, Guided Access is the equivalent and is actually quite strong.
3. **No logout, no exit, no links in the child UI.** Nothing in the interface leads outward.
4. **A dedicated device without WhatsApp or Messenger installed.** This is the strongest protection in the entire project, stronger than any software lock, because the apps simply aren't there to open.

**Phase 2** wraps the same website in a thin native Android shell (Capacitor, or a Flutter/Kotlin WebView) that calls `startLockTask()` for true kiosk mode. The web code is reused unchanged — Phase 1 is not throwaway work.

## 4. Core requirements

### 4.1 Calling
- Home screen = a grid of large photo tiles, one per approved family member. Tap a photo to open that person.
- No search, no dialpad, no typing a number or username. The grid is the only way to reach anyone.
- Video and voice calls, one-to-one only, over WebRTC.
- Incoming call shows full screen with the caller's photo and one big "Answer" button.
- Only whitelisted contacts can call her or be called by her.

### 4.2 Messaging and voice notes
She can send and receive messages, but in formats a 6-year-old actually uses:

- **Voice notes** (the main one): hold a big microphone button to record, release to send. No reading or writing needed. Waveform animation while recording so she can see it working.
- **Stickers and emoji**: a grid of big, friendly stickers, one tap to send.
- **Drawings**: she draws a picture and sends it as a message.
- **Photos**: taken in-app with the camera only. No file picker, so she can't send anything she didn't just make.
- **Text typing**: off by default. The parent can enable it as she learns to read and write. If enabled, plain text only, with no links and no link previews.

Rules for all messages:
- Only to and from whitelisted family members, enforced on the server.
- No group chats in the MVP (one-to-one only, so every conversation is with one known person). Family group chat is a post-MVP idea.
- No forwarding. She can't pass a message from one person to another.
- Each conversation is a vertical list of big bubbles: sender's photo, a large play button for voice notes, drawings and stickers shown large.
- Voice notes play on tap with a clear play/pause button. No tiny scrub bars.
- Unread messages show as a colored dot on the person's photo tile, not a number she can't read.

### 4.3 Games (online, played together with a family member)
- Games are **shared and live**: she and one family member play the same game at the same time in their own browsers.
- Games work **with or without a video call**:
  - From her home screen: tap a person's photo, then "Play". Just the game, with optional voice chat.
  - From inside a call: tap "Let's play!" and the game opens with the video still visible beside or above the board.
- Either side can invite; the other gets a simple accept/decline screen.
- Games, all synced in real time:
  - **Shared drawing canvas**: both draw on the same page at once. A "save" sends the picture to the family gallery.
  - **Shared jigsaw puzzle**: both move pieces on the same board, using family photos or simple pictures.
  - **Turn-based learning games**: matching pairs, tic-tac-toe, and quizzes for colors, shapes, numbers and letters (Arabic and English).
- Voice prompts throughout, so she can play without reading.
- Only with whitelisted family. No public lobbies, no matchmaking, no strangers, no in-game chat.
- No ads, no in-app purchases, no external links.
- Solo mode is optional later. The point is playing together.

### 4.4 Video filters (she loves them)
- During a video call, either side can switch on fun face filters: animal ears, glasses, hats, silly effects, backgrounds.
- Filter picker is a row of big icons. One tap to apply, one tap to remove.
- Filters run **in the browser on the device**. Face landmarks never leave it; only the already-filtered video is sent.
- Kid-appropriate only: no beautifying or face-reshaping effects, nothing scary or flashing.
- The parent can turn filters off entirely or choose which packs are allowed.

### 4.5 Keeping her inside (web version)
- PWA installed to the home screen, `display: standalone`, so there is no address bar and no tabs.
- No logout button, no "open in browser", no external link anywhere in the child UI.
- Her session never expires on her device, so she is never shown a login screen.
- Parent gate: press and hold a screen corner for 3 seconds, then enter the parent PIN. A child won't find this by tapping around.
- Setup instructions for the parent: install the PWA, then turn on Screen Pinning (Android) or Guided Access (iPad).

### 4.6 Parent area (PIN-protected)
- Add, remove and reorder family contacts (name + photo).
- Approve or remove family members via invite code.
- Turn text typing on or off. Turn filters on or off.
- Set quiet hours (no calls, messages or games at night) and optional daily time limits.
- Review recent activity (who she called, who she messaged).
- Change PIN.

## 5. Safety and privacy rules (non-negotiable)

**Reach**
- Every contact is on a parent-approved whitelist. No feature can reach anyone off that list.
- Family accounts are invite-only: the parent generates an invite code or link.
- No search, no discovery, no "people you may know", no public profiles, no phone-number lookup.
- No forwarding and no group chats in the MVP.
- **The whitelist is enforced server-side**, in the API and the WebSocket layer — never only in the frontend. The child's device is a browser; anyone could open dev tools. If the rule only lives in the UI, it isn't a rule.

**Content**
- No ad networks. No third-party analytics or tracking scripts.
- No external links, no `target="_blank"`, no iframes to third-party sites in the child UI.
- Photos come from `getUserMedia` only. Never render a `<input type="file">` in the child UI, or she gets the whole device's files.
- Free-text typing is off by default and is a parent-controlled setting.

**Data**
- Collect the minimum: names, photos, device tokens, messages. Nothing else.
- Calls use DTLS-SRTP, which WebRTC gives for free and cannot be turned off. No call recording.
- Voice notes, drawings and photos are stored privately with no public URLs. Access is authorized per request on the server, not hidden behind an unguessable link.
- Face filters run client-side. No face data uploaded or stored. No filter library that phones home.
- Game sessions are private, expire when the game ends, and are never discoverable by anyone else.
- Parent PIN stored hashed, never in plain text.
- Consider auto-deleting old messages after some period, so years of a child's voice notes don't sit on a server forever.
- **HTTPS everywhere.** Camera, microphone and PWA install all require a secure context. This is not optional, even for testing.

## 6. Tech stack (web, proposed — confirm before building)

### Option A — Django + Channels (recommended, builds on what I know)
- **Frontend:** React with Vite. Plain CSS or Tailwind. No heavy UI library; this interface is custom and childlike.
- **Backend:** Django + Django REST Framework for accounts, contacts, invites and message history.
- **Real-time:** **Django Channels** over WebSockets, handling all three real-time needs with one layer:
  1. WebRTC signaling (offer, answer, ICE candidates)
  2. Live game state (drawing strokes, puzzle pieces, turns)
  3. Message delivery and presence
- **Why this is elegant:** one WebSocket connection, one auth system, one place where the whitelist is enforced. And Django is already familiar from Maly.
- **Needs:** Redis as the channel layer, and ASGI hosting (Daphne or Uvicorn).

### Option B — Firebase (faster to ship, less to maintain)
- Firestore for contacts and messages, Storage for voice notes and drawings, Cloud Messaging for push.
- Security rules enforce the whitelist.
- Less backend code, but less control, and real-time game sync via Firestore can feel laggy for drawing.

**Pick one before writing code.** Option A teaches more and fits the Django background; Option B gets to a working prototype faster.

### Shared pieces either way
- **Calls:** WebRTC in the browser. For one-to-one, peer-to-peer with your own signaling is very doable — **PeerJS** is the simplest starting point. A managed service (LiveKit, Daily) is the fallback if NAT traversal becomes painful.
- **TURN server:** peer-to-peer fails on some mobile networks, especially across countries. Budget for a TURN server (coturn self-hosted, or Twilio/Metered). **Don't skip this** — it's the usual reason "my WebRTC app works on wifi but not on mobile data".
- **Voice notes:** the `MediaRecorder` API, recording to Opus in a WebM container. Cap length around 60 seconds.
- **Drawings and photos:** HTML canvas, and `getUserMedia` plus `canvas.toBlob()` for photos.
- **Filters:** **MediaPipe Tasks for Web** (Face Landmarker) runs in the browser. Draw the camera frame plus the filter onto a canvas, then `canvas.captureStream()` and replace the outgoing video track with that stream. This works and is a genuinely interesting piece of engineering.
- **PWA:** a web manifest with `display: standalone`, plus a service worker for offline shell and caching.
- **Hosting:** the frontend anywhere static (Vercel, Netlify, Cloudflare Pages). The Django backend needs ASGI hosting (Railway, Fly.io, Render).
- **Local testing across two devices:** `localhost` won't do, because camera and mic need HTTPS. Use a Cloudflare Tunnel or ngrok to get a temporary HTTPS URL during development.

## 7. Screens

1. **Child home** — grid of family photo tiles, each with an unread dot.
2. **Person screen** — their big photo and three huge buttons: Call, Message, Play.
3. **Conversation** — message bubbles, a hold-to-record mic button, a sticker tray.
4. **In-call** — end call, mute, camera flip, filter picker, "Let's play!".
5. **Incoming call** — full screen, caller photo, one Answer button.
6. **Shared game** — game board with a small video of the other person.
7. **Parent gate** — hidden long-press, then PIN.
8. **Parent dashboard** — contacts, invites, settings, limits, activity.
9. **Family member view** — the same website, but a normal adult interface (contact list, call, chat). They are not locked in and don't need to be.

## 8. Design guidelines for a 6-year-old

- Very large touch targets (at least 64 px). Few items per screen. Bright, simple colors.
- Icons, photos and voice instead of text. She can't read much yet.
- Nothing destructive in one tap, but also no confirm dialogs she can't read. Just make the dangerous things unreachable.
- No tiny buttons near the screen edges.
- Gentle sounds and friendly animations. Nothing flashing or scary.
- Support Arabic and English, including RTL and LTR layouts.
- Every button should be understandable from its picture alone.
- **Web-specific:** lock orientation in the manifest, disable text selection and long-press context menus, disable pull-to-refresh (`overscroll-behavior: none`), and size everything with `dvh` units so the layout doesn't jump.

## 9. Suggested features (post-MVP ideas)

- **"Ring me!"** — she taps one button and a family member gets a notification to call her back.
- **Family gallery** — her drawings and photos in one shared place, where family can react with stickers.
- **Family group chat** — one group with all approved members, once one-to-one is solid.
- **Auto-answer for trusted contacts** (parent opt-in), so grandma can "pop in" without the child needing to answer.
- **Bedtime mode** — a gentle good-night screen and a "call grandma before bed" routine.
- **Family photo puzzles** — a puzzle built from the photo of whoever just called.
- **Filter games** — "copy my face" (open mouth, raise eyebrows), using the same face tracking as the filters.
- **Filter booth** — snap a photo or short clip with a filter during a call and save it to the gallery.
- **Voice-note audio filters** (chipmunk, robot) using the Web Audio API. Kids love these, and it's far easier than face tracking.
- **Reward stars** for finishing games.
- **Parent activity summary** — call counts, message counts, game time.
- **Story or lullaby player**, cached offline by the service worker.

## 10. Milestones (web)

1. **Accounts and contacts** — Django or Firebase, invite codes, the photo grid rendering real family members. No calls yet.
2. **Voice notes** — `MediaRecorder`, upload, playback, the hold-to-record button. Most useful feature for her, and simpler than WebRTC. Ship this first and she can already use the app.
3. **Stickers and drawings** — the rest of the messaging formats.
4. **One-to-one video call** — WebRTC with signaling, tested between two real devices on different networks. Add TURN when peer-to-peer fails.
5. **Shared drawing canvas** — the first live game. Easiest real-time game to build, since a stroke is just a list of points over the same WebSocket.
6. **PWA and lockdown layers** — manifest, service worker, parent gate, plus written setup instructions for Screen Pinning.
7. **Shared jigsaw puzzle.**
8. **Video filters** — MediaPipe, starting with 2 or 3 simple ones.
9. **Parent controls** — quiet hours, limits, activity view.
10. **Test with her**, then fix whatever confuses her. Her reaction matters more than the feature list.
11. **Phase 2 (optional):** wrap it in Capacitor for real Android kiosk mode.

## 11. Open questions

- Django + Channels or Firebase? This shapes everything else, so decide first.
- Which device will she use, and does it already have WhatsApp installed? Removing those apps matters more than any lock I can build.
- Which family members, how many, and in which countries? Cross-country calls make a TURN server more likely to be necessary.
- Arabic, English, or both for the voice prompts?
- PeerJS and my own signaling, or a managed calling service? Compare current pricing and free tiers before committing.
- Should messages be deleted after a while, or kept forever?

## 12. How to work with me

- Explain step by step. Start with the simplest version, then show the improved one and why it's better.
- For code: simplest working version first, then improve it and show every meaningful change with the reason for it.
- Don't make changes, run things or search unless I ask.
- Tell me if there's a better, newer or more professional tool or approach, and explain why it's better.
- I'm a third-year CS student, so don't oversimplify the technical parts — but start from intuition when something is hard.