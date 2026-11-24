import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../', import.meta.url));
const shell = process.platform === 'win32' ? 'powershell.exe' : 'pwsh';
const options = process.platform === 'win32' ? ['-ExecutionPolicy', 'Bypass'] : [];
const result = spawnSync(shell, ['-NoProfile', ...options, '-File', 'scripts/BuildRelease.ps1'], {
  cwd: root, stdio: 'inherit',
});
if (result.error) console.error(result.error.message);
process.exitCode = result.status ?? 1;
