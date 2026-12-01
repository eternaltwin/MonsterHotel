import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../', import.meta.url));
const shell = process.platform === 'win32' ? 'powershell.exe' : 'pwsh';
const options = process.platform === 'win32' ? ['-ExecutionPolicy', 'Bypass'] : [];
const targets = { release: 'BuildRelease', web: 'BuildWeb', server: 'BuildServer' };
const [target = 'release', ...args] = process.argv.slice(2);
if (!Object.hasOwn(targets, target)) throw new Error('Unknown build target: ' + target);
const result = spawnSync(shell, ['-NoProfile', ...options, '-File', `scripts/${targets[target]}.ps1`, ...args], {
  cwd: root, stdio: 'inherit',
});
if (result.error) console.error(result.error.message);
process.exitCode = result.status ?? 1;
