// Sobe o typescript-language-server (--stdio) repassando stdin/stdout e confere a memória da árvore
// dele (language server + tsservers) a cada KIT_TS_LSP_INTERVAL_S segundos (padrão 30). Passou de
// KIT_TS_LSP_MAX_MB (padrão 6144), mata a árvore e sai com 1: o Claude Code trata como crash e sobe
// outro servidor no próximo pedido. Memória: bytes privados no Windows, RSS no Linux/macOS.
// stdout é do protocolo LSP; mensagens do guard vão só para o stderr. KIT_TS_LSP_SERVER troca o
// servidor (arquivo .js/.cjs/.mjs roda com o node atual), para os testes.
// O heap de cada tsserver é outro limite (maxTsServerMemory no plugin.json) e não depende desta medição.
// --check só testa a medição, sem subir servidor: exit 0 e "ok memória", ou exit 1 e o motivo no stdout.
import { spawn, execFile } from 'node:child_process';

const win = process.platform === 'win32';
const limitMb = Number(process.env.KIT_TS_LSP_MAX_MB) || 6144;
const intervalMs = (Number(process.env.KIT_TS_LSP_INTERVAL_S) || 30) * 1000;
const server = process.env.KIT_TS_LSP_SERVER || 'typescript-language-server';

const TIMEOUT_MS = 20000;

if (process.argv.includes('--check')) {
  const { error } = await measure(process.pid);
  process.stdout.write(error ? `falha memória: ${error}\n` : 'ok memória\n');
  process.exit(error ? 1 : 0);
}

const script = /\.[cm]?js$/.test(server);

const child = spawn(script ? process.execPath : server, script ? [server, '--stdio'] : ['--stdio'], {
  stdio: ['pipe', 'pipe', 'inherit'],
  shell: win && !script,
  detached: !win,
  windowsHide: true,
});

let stopping = false;
let timer;

function killTree() {
  if (win) {
    execFile('taskkill', ['/PID', String(child.pid), '/T', '/F'], { windowsHide: true }, () => {});
  } else {
    try { process.kill(-child.pid, 'SIGKILL'); } catch { try { child.kill('SIGKILL'); } catch {} }
  }
}

function stop(code) {
  if (stopping) return;
  stopping = true;
  clearInterval(timer);
  process.exitCode = code;
  killTree();
  setTimeout(() => process.exit(code), 500);
}

let warned = false;

function reason(err, stderr) {
  if (err.killed) return `sem resposta em ${TIMEOUT_MS / 1000} s`;
  if (typeof err.code === 'string') return err.message;
  const line = String(stderr).split(/\r?\n/).find((l) => l.trim());
  return line ? line.trim() : `exit ${err.code}`;
}

// Linhas "pid ppid bytes" de todos os processos em text, ou o motivo da falha em error.
function snapshot() {
  return new Promise((resolve) => {
    const opts = { windowsHide: true, maxBuffer: 16 * 1024 * 1024, timeout: TIMEOUT_MS };
    if (win) {
      execFile('powershell.exe', ['-NoProfile', '-NonInteractive', '-Command',
        'try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}; Get-CimInstance Win32_Process -Property ProcessId,ParentProcessId,PrivatePageCount | ForEach-Object { "$($_.ProcessId) $($_.ParentProcessId) $($_.PrivatePageCount)" }'],
      opts, (err, out, stderr) => resolve(err ? { error: reason(err, stderr) } : { text: out }));
    } else {
      execFile('ps', ['-A', '-o', 'pid=,ppid=,rss='], opts,
        (err, out, stderr) => resolve(err ? { error: reason(err, stderr) } : { text: out.split('\n').map((l) => {
          const [pid, ppid, kb] = l.trim().split(/\s+/);
          return pid ? `${pid} ${ppid} ${Number(kb) * 1024}` : '';
        }).join('\n') }));
    }
  });
}

// Soma da árvore de root. Consulta que responde sem o próprio root também é falha: somaria 0 e o
// limite deixaria de valer sem aviso.
async function measure(root) {
  const { text, error } = await snapshot();
  if (error) return { error };
  const bytes = treeBytes(text, root);
  return bytes > 0 ? { bytes } : { error: 'a consulta de processos não trouxe a memória do servidor' };
}

function treeBytes(text, root) {
  const kids = new Map();
  const mem = new Map();
  for (const line of text.split(/\r?\n/)) {
    const [pid, ppid, bytes] = line.trim().split(/\s+/).map(Number);
    if (!pid) continue;
    mem.set(pid, bytes || 0);
    if (!kids.has(ppid)) kids.set(ppid, []);
    kids.get(ppid).push(pid);
  }
  let total = 0;
  const seen = new Set();
  const queue = [root];
  while (queue.length) {
    const pid = queue.pop();
    if (seen.has(pid)) continue;
    seen.add(pid);
    total += mem.get(pid) || 0;
    for (const k of kids.get(pid) || []) queue.push(k);
  }
  return total;
}

async function check() {
  if (stopping) return;
  const { bytes, error } = await measure(child.pid);
  if (stopping) return;
  if (error) {
    if (!warned) {
      warned = true;
      process.stderr.write(`ts-lsp: não consegui medir a memória (${error}); o limite de ${limitMb} MB da árvore não vale enquanto a medição falhar\n`);
    }
    return;
  }
  const mb = Math.round(bytes / 1048576);
  if (mb > limitMb) {
    process.stderr.write(`ts-lsp: language server com ${mb} MB (limite ${limitMb} MB); reiniciando\n`);
    stop(1);
  }
}

process.stdin.pipe(child.stdin);
child.stdout.pipe(process.stdout);
child.stdin.on('error', () => {});
process.stdin.on('end', () => child.stdin.end());
child.on('error', (err) => {
  process.stderr.write(`ts-lsp: não consegui iniciar ${server}: ${err.message}\n`);
  stop(1);
});
child.on('exit', (code) => {
  if (stopping) return;
  stopping = true;
  clearInterval(timer);
  process.exit(code ?? 1);
});
for (const sig of ['SIGTERM', 'SIGINT', 'SIGHUP']) process.on(sig, () => stop(0));

timer = setInterval(check, intervalMs);
timer.unref();
