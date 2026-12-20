// The extraction's settings (plan 2026-12-16-sheet-upload-and-extraction,
// Task 2, D2). extract.js reads them, and so does the eval (Task 16): it runs
// the extractor named here, so the eval report scores the model the function
// calls.
'use strict';

module.exports = {
  // The extraction model, an OpenRouter model id: vendor/model. The eval's
  // judge must come from another vendor (D19).
  EXTRACTOR_MODEL: 'anthropic/claude-sonnet-5.5',
  // OpenRouter's chat endpoint. The key is the Firebase secret named below,
  // never in the repo or the app.
  PROVIDER_URL: 'https://openrouter.ai/api/v1/chat/completions',
  PROVIDER_KEY_SECRET: 'OPENROUTER_API_KEY',
  // The model's reply limit. The lean contract wrote 8 test pages in about
  // 10,400 output tokens (OPM "Extraction test, 2026-12-16").
  MAX_OUTPUT_TOKENS: 16000,
  // The function reads no page past this one (OPM SD1: at most 4 pages). A
  // longer upload is cut, and the material records `cutPages`.
  PAGE_CAP: 4,
  // Extractions per account per calendar month (UTC). An extraction past the
  // cap is never sent to the model: the material fails with `failure: 'cap'`.
  MONTHLY_EXTRACTION_CAP: 20,
  // The largest page file the function reads, in bytes. Storage rules set no
  // size limit, so an upload with a larger file that the page cap reads fails
  // with `failure: 'no-pages'`, before that file's download. It fails before
  // the count unless a PDF comes before it (extract.js). A file past the page
  // cap is never read, so its size is not checked.
  MAX_PAGE_BYTES: 20 * 1024 * 1024,
};
