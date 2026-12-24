import { spawn } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import readline from 'node:readline';
import { fileURLToPath } from 'node:url';
import { Router } from 'express';
import { asyncHandler } from '../utils/asyncHandler.js';
import { ApiError } from '../utils/ApiError.js';
import { sendSuccess } from '../utils/apiResponse.js';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const INFER_SCRIPT = path.resolve(__dirname, '../../ml/infer.py');

const router = Router();

let worker = null;
let reqSeq = 0;
const pending = new Map();

function getPythonCommand() {
  if (process.platform === 'win32') return 'python';
  const venvPython = path.resolve(__dirname, '../../ml/.venv/bin/python');
  return fs.existsSync(venvPython) ? venvPython : 'python3';
}

function ensureWorker() {
  if (worker && !worker.killed && worker.exitCode === null) {
    return worker;
  }

  const pyCmd = getPythonCommand();
  worker = spawn(pyCmd, [INFER_SCRIPT, '--server'], {
    stdio: ['pipe', 'pipe', 'pipe'],
  });
  worker.unref();
  worker.stdin?.unref?.();
  worker.stdout?.unref?.();
  worker.stderr?.unref?.();

  const rl = readline.createInterface({ input: worker.stdout });
  rl.on('line', (line) => {
    const trimmed = line.trim();
    if (!trimmed) return;
    try {
      const msg = JSON.parse(trimmed);
      const entry = pending.get(msg.id);
      if (!entry) return;
      pending.delete(msg.id);
      clearTimeout(entry.timer);
      if (msg.ok) {
        entry.resolve(msg.data);
      } else {
        entry.reject(new ApiError(400, msg.error || 'ML extraction failed'));
      }
    } catch {
      // Ignore malformed stdout lines
    }
  });

  let stderrBuf = '';
  worker.stderr.on('data', (chunk) => {
    stderrBuf = (stderrBuf + chunk.toString()).slice(-1000);
  });

  const rejectAll = (err) => {
    for (const [id, entry] of pending) {
      clearTimeout(entry.timer);
      entry.reject(err);
      pending.delete(id);
    }
    worker = null;
  };

  worker.stdin.on('error', (err) => {
    rejectAll(new ApiError(503, `ML worker stdin error (${err.code || err.message}): ${stderrBuf}`));
  });
  worker.on('error', (err) => {
    rejectAll(new ApiError(503, `Python ML worker unavailable: ${err.message}`));
  });
  worker.on('exit', (code) => {
    if (pending.size > 0) {
      rejectAll(new ApiError(503, `Python ML worker exited (${code}): ${stderrBuf}`));
    } else {
      worker = null;
    }
  });

  return worker;
}

function runColabPklInference(payload) {
  return new Promise((resolve, reject) => {
    const proc = ensureWorker();
    const id = ++reqSeq;
    const timer = setTimeout(() => {
      pending.delete(id);
      reject(new ApiError(504, 'ML extraction timed out'));
    }, 55000);

    pending.set(id, { resolve, reject, timer });
    if (!proc.stdin.writable) {
      pending.delete(id);
      clearTimeout(timer);
      reject(new ApiError(503, 'ML worker stdin is not writable'));
      return;
    }
    proc.stdin.write(`${JSON.stringify({ id, payload })}\n`);
  });
}

router.get('/health', (_req, res) => {
  return sendSuccess(res, {
    statusCode: 200,
    message: 'Colab PKL ML extractor is ready',
    data: { modelSource: 'colab_pkl' },
  });
});

router.post(
  '/extract',
  asyncHandler(async (req, res) => {
    const { text = '', fileBase64 = '', filename = '' } = req.body || {};
    if (!String(text).trim() && !String(fileBase64).trim()) {
      throw new ApiError(400, 'No readable text or PDF content provided');
    }

    const result = await runColabPklInference({ text, fileBase64, filename });
    return sendSuccess(res, {
      statusCode: 200,
      message: 'Document features extracted by Colab PKL model',
      data: result,
    });
  })
);

export default router;

// Pre-warm Python ML worker on server startup (skip during unit tests so test runner exits cleanly)
if (process.env.NODE_ENV !== 'test') {
  try {
    ensureWorker();
  } catch {
    // Will retry lazily on first /extract request
  }
}
