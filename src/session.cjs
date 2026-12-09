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
  mod._compile(fs.readFileSync(filename, 'utf8') +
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
pipe.events.once('disconnect', () => process.exit(0));
api.monitorWindows(pipe.send, pipe.events, () => {}, error => console.error(error.message));
pipe.send('Target.setDiscoverTargets', {discover:true}).catch(error => console.error(error.message));
