'use strict';
const fs = require('node:fs');
const path = require('node:path');
const Module = require('node:module');
const [selected, base, app] = process.argv.slice(2);
function load(pack) {
  const filename = path.join(pack, 'src/macos-launch.js');
  const mod = new Module(filename, module);
  mod.filename = filename;
  mod.paths = Module._nodeModulePaths(path.dirname(filename));
  // Reuse the selected upstream dictionary and window monitor with the Dock process's pipes.
  // Antigravity 2.40 also serves its Hub on HTTP loopback.
  // Retain the upstream host, port and exact frame-origin checks.
  const source = fs.readFileSync(filename, 'utf8').replace(
    "address.protocol === 'https:' && address.hostname === '127.0.0.1'",
    "(address.protocol === 'https:' || address.protocol === 'http:') && address.hostname === '127.0.0.1'"
  );
  mod._compile(source +
    '\nmodule.exports = { verifyOfficialApp, connectPipe, monitorWindows };', filename);
  return mod.exports;
}
let api;
try { api = load(selected); } catch (error) {
  if (selected === base) throw error;
  api = load(base);
}
api.verifyOfficialApp(app);
fs.writeSync(1, 'READY\n');
const pipe = api.connectPipe(process.stdout, process.stdin);
// The Dock handoff can make ShipIt mistake the closing app for a live instance.
// Retry only Apple's already registered job for a verified pending Google update.
const { execFileSync } = require('node:child_process');
const { fileURLToPath } = require('node:url');
const cache = path.join(require('node:os').homedir(), 'Library/Caches/com.google.antigravity.ShipIt');
function pendingUpdate() {
  const plist = (file, key) => execFileSync('/usr/bin/plutil', ['-extract', key, 'raw', '-o', '-', file], {encoding: 'utf8', stdio: ['ignore','pipe','ignore']}).trim();
  const state = path.join(cache, 'ShipItState.plist');
  if (!fs.existsSync(state)) return false;
  const next = fileURLToPath(plist(state, 'updateBundleURL'));
  if (path.resolve(fileURLToPath(plist(state, 'targetBundleURL'))) !== app ||
      path.dirname(path.dirname(path.resolve(next))) !== cache ||
      path.basename(next) !== 'Antigravity.app' || !fs.existsSync(next)) return false;
  const version = dir => plist(path.join(dir,'Contents/Info.plist'), 'CFBundleShortVersionString');
  if (version(next).localeCompare(version(app), 'en', {numeric:true}) <= 0) return false;
  const log = fs.readFileSync(path.join(cache,'ShipIt_stderr.log'),'utf8');
  if (!log.slice(log.lastIndexOf('Detected this as an install request')).includes('App Still Running Error')) return false;
  execFileSync('/usr/bin/codesign', ['--verify','--strict','-R=identifier "com.google.antigravity" and anchor apple generic and certificate leaf[subject.OU] = "EQHXZ8M8AV"',next]);
  return true;
}
function retryAfterExit() {
  try {
    if (!pendingUpdate()) return;
    const job = 'gui/' + process.getuid() + '/com.google.antigravity.ShipIt';
    const description = execFileSync('/bin/launchctl', ['print',job], {encoding:'utf8'});
    if (!description.includes('state = not running') ||
        !description.includes('program = '+app+'/Contents/Frameworks/Squirrel.framework/Resources/ShipIt\n')) return;
    const running = require('node:child_process').spawnSync('/usr/bin/pgrep',['-x','Antigravity']);
    if (running.status === 1) execFileSync('/bin/launchctl',['kickstart',job]);
  } catch (error) { console.error('ShipIt:',error.message); }
}

pipe.events.once('disconnect', () => {
  setTimeout(() => { retryAfterExit(); process.exit(0); }, 1800);
});
api.monitorWindows(pipe.send, pipe.events, () => {}, error => console.error(error.message));
pipe.send('Target.setDiscoverTargets', {discover:true}).catch(error => console.error(error.message));
