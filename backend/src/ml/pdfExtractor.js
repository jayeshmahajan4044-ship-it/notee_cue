import * as pdfjsLib from 'pdfjs-dist/legacy/build/pdf.mjs';

/**
 * Extracts clean line-ordered text from a PDF Buffer using Mozilla PDF.js.
 * Properly handles wkhtmltopdf CIDFonts, ToUnicode CMaps, and compressed object streams.
 */
export async function extractTextFromPdfBuffer(buffer) {
  const data = new Uint8Array(buffer);
  const loadingTask = pdfjsLib.getDocument({
    data,
    useSystemFonts: true,
    disableFontFace: true,
    verbosity: 0,
  });

  const pdf = await loadingTask.promise;
  const pageTexts = [];

  for (let pageNum = 1; pageNum <= pdf.numPages; pageNum++) {
    const page = await pdf.getPage(pageNum);
    const textContent = await page.getTextContent();

    // Group items into visual lines by Y-coordinate (tolerance 3pt)
    const rows = [];
    for (const item of textContent.items) {
      if (!item || typeof item.str !== 'string') continue;
      const str = item.str.replace(/\s+/g, ' ').trim();
      if (!str) continue;

      const x = Array.isArray(item.transform) ? item.transform[4] : 0;
      const y = Array.isArray(item.transform) ? item.transform[5] : 0;

      let row = rows.find((r) => Math.abs(r.y - y) <= 3.0);
      if (!row) {
        row = { y, items: [] };
        rows.push(row);
      }
      row.items.push({ x, str });
    }

    // Top-to-bottom (descending PDF Y), left-to-right (ascending X)
    rows.sort((a, b) => b.y - a.y);
    const lines = rows.map((row) => {
      row.items.sort((a, b) => a.x - b.x);
      return row.items.map((it) => it.str).join(' ').replace(/\s+/g, ' ').trim();
    });

    pageTexts.push(lines.filter(Boolean).join('\n'));
  }

  return pageTexts.filter(Boolean).join('\n');
}
