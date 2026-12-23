import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { NaiveBayesClassifier } from './classifier.js';
import { DOC_TRAINING_DATA, LINE_SALIENCE_DATA } from './dataset.js';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
export const MODEL_PATH = path.join(__dirname, 'model.json');

// Deterministic PRNG for reproducible train/val/test splits
function seededShuffle(items, seed = 42) {
  const arr = [...items];
  let s = seed >>> 0;
  for (let i = arr.length - 1; i > 0; i--) {
    s = (1664525 * s + 1013904223) >>> 0;
    const j = s % (i + 1);
    [arr[i], arr[j]] = [arr[j], arr[i]];
  }
  return arr;
}

/**
 * Stratified 70% train / 15% validation / 15% test split per label.
 */
function stratifiedSplit(samples, seed = 42) {
  const byLabel = new Map();
  for (const item of samples) {
    if (!byLabel.has(item.label)) byLabel.set(item.label, []);
    byLabel.get(item.label).push(item);
  }

  const train = [];
  const val = [];
  const test = [];

  for (const [, group] of byLabel) {
    const shuffled = seededShuffle(group, seed);
    const n = shuffled.length;
    const nVal = Math.max(1, Math.round(n * 0.15));
    const nTest = Math.max(1, Math.round(n * 0.15));
    const nTrain = Math.max(1, n - nVal - nTest);

    train.push(...shuffled.slice(0, nTrain));
    val.push(...shuffled.slice(nTrain, nTrain + nVal));
    test.push(...shuffled.slice(nTrain + nVal));
  }

  return { train, val, test };
}

function evaluateClassifier(clf, samples) {
  if (samples.length === 0) return { accuracy: 0, macroF1: 0, total: 0, correct: 0 };

  let correct = 0;
  const stats = new Map();
  const ensure = (lbl) => {
    if (!stats.has(lbl)) stats.set(lbl, { tp: 0, fp: 0, fn: 0 });
    return stats.get(lbl);
  };

  for (const { label, text } of samples) {
    const pred = clf.predict(text).label;
    ensure(label);
    ensure(pred);
    if (pred === label) {
      correct++;
      stats.get(label).tp++;
    } else {
      stats.get(pred).fp++;
      stats.get(label).fn++;
    }
  }

  let f1Sum = 0;
  let f1Count = 0;
  for (const [, { tp, fp, fn }] of stats) {
    if (tp + fp + fn === 0) continue;
    const prec = tp + fp === 0 ? 0 : tp / (tp + fp);
    const rec = tp + fn === 0 ? 0 : tp / (tp + fn);
    const f1 = prec + rec === 0 ? 0 : (2 * prec * rec) / (prec + rec);
    f1Sum += f1;
    f1Count++;
  }

  return {
    total: samples.length,
    correct,
    accuracy: Number((correct / samples.length).toFixed(4)),
    macroF1: Number((f1Count ? f1Sum / f1Count : 0).toFixed(4)),
  };
}

export function trainModels() {
  // 1. Stratified Train / Validation / Test evaluation
  const docSplit = stratifiedSplit(DOC_TRAINING_DATA, 42);
  const salSplit = stratifiedSplit(LINE_SALIENCE_DATA, 42);

  // Tune smoothing alpha on validation set
  const candidateAlphas = [0.25, 0.5, 1.0];
  let bestAlpha = 0.5;
  let bestValAcc = -1;
  for (const alpha of candidateAlphas) {
    const probe = new NaiveBayesClassifier(alpha);
    probe.train(docSplit.train);
    const valRes = evaluateClassifier(probe, docSplit.val);
    if (valRes.accuracy > bestValAcc) {
      bestValAcc = valRes.accuracy;
      bestAlpha = alpha;
    }
  }

  const evalDocClf = new NaiveBayesClassifier(bestAlpha);
  evalDocClf.train(docSplit.train);
  const docValMetrics = evaluateClassifier(evalDocClf, docSplit.val);
  const docTestMetrics = evaluateClassifier(evalDocClf, docSplit.test);

  const evalSalClf = new NaiveBayesClassifier(bestAlpha, { useCharNgrams: false });
  evalSalClf.train(salSplit.train);
  const salValMetrics = evaluateClassifier(evalSalClf, salSplit.val);
  const salTestMetrics = evaluateClassifier(evalSalClf, salSplit.test);

  // 2. Fit final production models on full verified corpus
  const docClassifier = new NaiveBayesClassifier(bestAlpha, { useCharNgrams: true });
  docClassifier.train(DOC_TRAINING_DATA);

  const salienceClassifier = new NaiveBayesClassifier(bestAlpha, { useCharNgrams: false });
  salienceClassifier.train(LINE_SALIENCE_DATA);

  return {
    version: '2.0.0',
    trainedAt: new Date().toISOString(),
    alpha: bestAlpha,
    metrics: {
      docTotalSamples: DOC_TRAINING_DATA.length,
      docSplit: {
        train: docSplit.train.length,
        val: docSplit.val.length,
        test: docSplit.test.length,
      },
      docValidation: docValMetrics,
      docTest: docTestMetrics,
      salienceTotalSamples: LINE_SALIENCE_DATA.length,
      salienceValidation: salValMetrics,
      salienceTest: salTestMetrics,
    },
    docClassifier: docClassifier.toJSON(),
    salienceClassifier: salienceClassifier.toJSON(),
  };
}

// Run as CLI script (`npm run train`)
if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const bundle = trainModels();
  fs.writeFileSync(MODEL_PATH, JSON.stringify(bundle, null, 2), 'utf8');
  console.log('Trained Notee Cue local ML model (v' + bundle.version + ', alpha=' + bundle.alpha + '):');
  console.log(JSON.stringify(bundle.metrics, null, 2));
  console.log('Saved to:', MODEL_PATH);
}
