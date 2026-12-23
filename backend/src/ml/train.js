import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { NaiveBayesClassifier } from './classifier.js';
import { DOC_TRAINING_DATA, LINE_SALIENCE_DATA } from './dataset.js';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
export const MODEL_PATH = path.join(__dirname, 'model.json');

export function trainModels() {
  const docClassifier = new NaiveBayesClassifier(0.5);
  docClassifier.train(DOC_TRAINING_DATA);

  const salienceClassifier = new NaiveBayesClassifier(0.5);
  salienceClassifier.train(LINE_SALIENCE_DATA);

  // Compute training accuracy
  let docCorrect = 0;
  for (const sample of DOC_TRAINING_DATA) {
    if (docClassifier.predict(sample.text).label === sample.label) docCorrect++;
  }
  let salCorrect = 0;
  for (const sample of LINE_SALIENCE_DATA) {
    if (salienceClassifier.predict(sample.text).label === sample.label) salCorrect++;
  }

  return {
    version: '1.0.0',
    trainedAt: new Date().toISOString(),
    metrics: {
      docSamples: DOC_TRAINING_DATA.length,
      docAccuracy: Number((docCorrect / DOC_TRAINING_DATA.length).toFixed(4)),
      salienceSamples: LINE_SALIENCE_DATA.length,
      salienceAccuracy: Number((salCorrect / LINE_SALIENCE_DATA.length).toFixed(4)),
    },
    docClassifier: docClassifier.toJSON(),
    salienceClassifier: salienceClassifier.toJSON(),
  };
}

// Run as CLI script (`npm run train`)
if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const bundle = trainModels();
  fs.writeFileSync(MODEL_PATH, JSON.stringify(bundle, null, 2), 'utf8');
  console.log('Trained Notee Cue local ML model:', bundle.metrics);
  console.log('Saved to:', MODEL_PATH);
}
