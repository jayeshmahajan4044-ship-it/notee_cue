import { Router } from 'express';
import { extractTextFromPdfBuffer } from '../ml/pdfExtractor.js';
import { extractDocumentFeatures } from '../ml/extractor.js';
import { asyncHandler } from '../utils/asyncHandler.js';
import { ApiError } from '../utils/ApiError.js';
import { sendSuccess } from '../utils/apiResponse.js';

const router = Router();

router.get('/health', (_req, res) => {
  return sendSuccess(res, {
    statusCode: 200,
    message: 'Local ML extractor is ready',
    data: { modelSource: 'local_ml' },
  });
});

router.post(
  '/extract',
  asyncHandler(async (req, res) => {
    const { text = '', fileBase64 = '', filename = '' } = req.body || {};

    let sourceText = typeof text === 'string' ? text.trim() : '';

    if (typeof fileBase64 === 'string' && fileBase64.trim().length > 0) {
      const cleanedB64 = fileBase64.replace(/^data:[^;]+;base64,/, '').trim();
      const buffer = Buffer.from(cleanedB64, 'base64');
      if (buffer.length === 0) {
        throw new ApiError(400, 'Uploaded file payload is empty');
      }

      const isPdf =
        filename.toLowerCase().endsWith('.pdf') ||
        buffer.subarray(0, 4).toString('latin1') === '%PDF';

      if (isPdf) {
        const pdfText = await extractTextFromPdfBuffer(buffer);
        if (pdfText.trim().length > 0) {
          sourceText = pdfText;
        }
      } else if (!sourceText) {
        sourceText = buffer.toString('utf8');
      }
    }

    if (!sourceText) {
      throw new ApiError(400, 'No readable text or PDF content provided');
    }

    const result = extractDocumentFeatures({ text: sourceText, filename });
    return sendSuccess(res, {
      statusCode: 200,
      message: 'Document features extracted by local ML model',
      data: result,
    });
  })
);

export default router;
