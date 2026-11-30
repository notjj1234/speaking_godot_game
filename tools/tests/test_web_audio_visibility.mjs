// Audio/mic/camera focus guard in export/web_shell.html, run in Node with
// browser stand-ins (no browser needed):
//   node tools/tests/test_web_audio_visibility.mjs
// Hidden page (tab switch, app switch, swipe away): every AudioContext the page
// made is suspended, read-aloud speech stops, every getUserMedia mic track is
// stopped (iOS counts a merely disabled track as still recording), speech
// recognition is aborted and the audio session goes back to 'ambient'.
// Visible again: only what was running resumes; the mic stays off until the
// game asks for it. Camera tracks are stopped the moment they arrive.
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const here = fileURLToPath(new URL('.', import.meta.url));
const shell = readFileSync(here + '../../export/web_shell.html', 'utf8');

let passes = 0;
let failures = 0;
function check(name, cond, detail = '') {
  if (cond) { passes++; console.log(`PASS ${name}`); }
  else { failures++; console.log(`FAIL ${name}${detail ? ' — ' + detail : ''}`); }
}
const tick = () => new Promise((r) => setTimeout(r, 0));

const m = shell.match(/\/\* LQ_AUDIO_FOCUS_BEGIN \*\/([\s\S]*?)\/\* LQ_AUDIO_FOCUS_END \*\//);
check('focus block present in web_shell.html', !!m);
if (!m) {
  console.log(`RESULT passes=${passes} failures=${failures}`);
  process.exit(1);
}

function makeEnv({ audioSession = true } = {}) {
  class FakeAudioContext {
    constructor(state = 'running') { this.state = state; this.suspends = 0; this.resumes = 0; }
    suspend() { this.suspends++; this.state = 'suspended'; return Promise.resolve(); }
    resume() { this.resumes++; this.state = 'running'; return Promise.resolve(); }
  }
  const handlers = {};
  const on = (target) => (type, fn) => { (handlers[target + ':' + type] ||= []).push(fn); };
  const speech = { speaking: true, paused: 0, cancelled: 0, resumed: 0,
    pause() { this.paused++; }, cancel() { this.cancelled++; }, resume() { this.resumed++; } };
  const makeTrack = (kind, enabled = true) => ({ kind, enabled, readyState: 'live', stops: 0,
    stop() { this.stops++; this.readyState = 'ended'; } });
  const mediaDevices = {
    nextTracks: [],
    getUserMedia() {
      const tracks = this.nextTracks;
      return Promise.resolve({ getTracks: () => tracks });
    },
  };
  const win = {
    AudioContext: FakeAudioContext,
    webkitAudioContext: FakeAudioContext,
    speechSynthesis: speech,
    navigator: { mediaDevices },
    addEventListener: on('win'),
  };
  if (audioSession) win.navigator.audioSession = { type: 'auto' };
  const doc = { visibilityState: 'visible', addEventListener: on('doc') };
  const fire = (key) => (handlers[key] || []).forEach((fn) => fn({}));
  const install = new Function('win', 'doc', m[1] + '\nreturn installAudioFocus(win, doc);');
  install(win, doc);
  return { win, doc, fire, speech, mediaDevices, makeTrack,
    hide() { doc.visibilityState = 'hidden'; fire('doc:visibilitychange'); },
    show() { doc.visibilityState = 'visible'; fire('doc:visibilitychange'); } };
}

{
  const env = makeEnv();
  const a = new env.win.AudioContext();
  const b = new env.win.webkitAudioContext();
  check('contexts are tracked', env.win.LQAudioFocus.contexts.size === 2,
    String(env.win.LQAudioFocus.contexts.size));
  env.hide();
  check('hidden suspends running contexts', a.state === 'suspended' && b.state === 'suspended');
  check('speech synthesis cancelled on hide', env.speech.cancelled === 1);
  env.show();
  check('visible resumes them', a.state === 'running' && b.state === 'running');
  check('speech synthesis resumed on show', env.speech.resumed === 1);
}

{
  const env = makeEnv();
  const ctx = new env.win.AudioContext();
  ctx.state = 'suspended'; // e.g. no user gesture yet
  env.hide();
  env.show();
  check('already-suspended context is not resumed', ctx.resumes === 0, String(ctx.resumes));
}

{
  const env = makeEnv();
  const ctx = new env.win.AudioContext();
  env.fire('win:pagehide');
  check('pagehide suspends', ctx.state === 'suspended');
  env.fire('win:pageshow');
  check('pageshow resumes', ctx.state === 'running');
}

{
  const env = makeEnv();
  const ctx = new env.win.AudioContext();
  env.hide();
  env.hide();
  env.show();
  check('double hide still resumes once', ctx.state === 'running' && ctx.resumes === 1, String(ctx.resumes));
}

{
  const env = makeEnv();
  const mic = env.makeTrack('audio');
  env.mediaDevices.nextTracks = [mic];
  await env.win.navigator.mediaDevices.getUserMedia({ audio: true });
  await tick();
  check('mic track is tracked', env.win.LQAudioFocus.tracks.size === 1);
  env.hide();
  check('hidden stops the mic track', mic.stops === 1 && mic.readyState === 'ended', String(mic.stops));
  check('stopped tracks are forgotten', env.win.LQAudioFocus.tracks.size === 0);
  env.show();
  check('visible does not take the mic back', mic.stops === 1 && mic.readyState === 'ended');
}

{
  const env = makeEnv();
  const cam = env.makeTrack('video');
  const mic = env.makeTrack('audio');
  env.mediaDevices.nextTracks = [cam, mic];
  await env.win.navigator.mediaDevices.getUserMedia({ audio: true, video: true });
  check('camera track stopped at once', cam.stops === 1);
  check('camera track not tracked', env.win.LQAudioFocus.tracks.size === 1);
  check('mic track kept while visible', mic.stops === 0);
}

{
  const env = makeEnv();
  const ended = env.makeTrack('audio');
  env.mediaDevices.nextTracks = [ended];
  await env.win.navigator.mediaDevices.getUserMedia({ audio: true });
  ended.readyState = 'ended';
  env.hide();
  check('ended tracks are not stopped again', ended.stops === 0, String(ended.stops));
  check('ended tracks are dropped', env.win.LQAudioFocus.tracks.size === 0,
    String(env.win.LQAudioFocus.tracks.size));
}

{
  const env = makeEnv();
  const recognition = { aborts: 0, abort() { this.aborts++; } };
  env.win._godot_speech_recognition = recognition;
  env.hide();
  check('hidden aborts speech recognition', recognition.aborts === 1, String(recognition.aborts));
}

{
  const env = makeEnv();
  const recognition = { stops: 0, stop() { this.stops++; } };
  env.win._godot_speech_recognition = recognition;
  env.hide();
  check('recognition without abort() is stopped', recognition.stops === 1);
}

{
  const env = makeEnv();
  const session = env.win.navigator.audioSession;
  check('audio session starts ambient', session.type === 'ambient', session.type);
  env.win.LQAudioFocus.setCapturing(true);
  check('capturing uses play-and-record', session.type === 'play-and-record', session.type);
  let status = JSON.parse(env.win.LQAudioFocus.status());
  check('status reports capturing', status.capturing === true && status.session === 'play-and-record',
    JSON.stringify(status));
  env.hide();
  check('hidden hands audio back (ambient)', session.type === 'ambient', session.type);
  status = JSON.parse(env.win.LQAudioFocus.status());
  check('status not capturing while hidden', status.capturing === false, JSON.stringify(status));
  env.win.LQAudioFocus.setCapturing(true);
  check('capture asked while hidden stays ambient', session.type === 'ambient', session.type);
  env.show();
  env.win.LQAudioFocus.setCapturing(true);
  check('capture after return is play-and-record', session.type === 'play-and-record', session.type);
  env.win.LQAudioFocus.setCapturing(false);
  check('capture off goes back to ambient', session.type === 'ambient', session.type);
}

{
  const env = makeEnv({ audioSession: false });
  let threw = false;
  try {
    env.win.LQAudioFocus.setCapturing(true);
    env.hide();
    env.show();
    env.win.LQAudioFocus.setCapturing(false);
  } catch (e) { threw = true; }
  check('no audioSession support: nothing breaks', !threw);
  check('status without audioSession', JSON.parse(env.win.LQAudioFocus.status()).session === 'n/a');
}

{
  const env = makeEnv();
  env.speech.speaking = false;
  env.hide();
  check('silent speech not paused', env.speech.paused === 0);
}

console.log(`RESULT passes=${passes} failures=${failures}`);
process.exit(failures ? 1 : 0);
