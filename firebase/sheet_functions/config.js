// The extraction's settings (plan 2026-12-16-sheet-upload-and-extraction,
// Task 2, D2). index.js, extract.js, reread.js and pictures.js read them, and so
// does the eval (Task 16): the eval runs the extractor named here, so the eval
// report scores the model the function calls. The skill sort's settings sit below
// the extraction's, and skills.js reads them (plan
// 2026-12-26-two-trees-and-design-gaps, Task 2.1).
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
  // The function reads no page past this one (OPM SD1: up to the page cap). A
  // longer upload is cut, and the material records `cutPages`.
  PAGE_CAP: 4,
  // Extractions per account per calendar month (UTC). An extraction past the
  // cap is never sent to the model: the material fails with `failure: 'cap'`.
  MONTHLY_EXTRACTION_CAP: 20,
  // The largest page file the function reads, in bytes. Storage rules set no
  // size limit, so a larger file is never downloaded: its page goes on the
  // unread list as `too-large`, and the other pages are read (extract.js). A
  // file past the page cap is never read, so its size is not checked.
  MAX_PAGE_BYTES: 20 * 1024 * 1024,
  // The reread of one unread page (plan 2027-01-01-sheet-upload-flow, Task 1.4): the
  // rereadSheetPage callable in reread.js. It uses the extraction model above.
  // The free retakes of one sheet, outside the monthly extractions (PIN-6).
  RETAKES_PER_SHEET: 2,
  // Retake calls with no model answer that one sheet may make in a day (UTC). Such a call
  // uses no retake, so this stops free calls without an end (A9).
  MAX_UNANSWERED_PER_DAY: 5,
  // The skill sort (plan 2026-12-26-two-trees-and-design-gaps, Task 2.1, D3): the
  // sortSheetSkills callable in skills.js places a sheet's items under the small goals the
  // learner links it to. It calls this OpenRouter model, through the same key.
  SKILL_SORT_MODEL: 'anthropic/claude-sonnet-5.5',
  // The model's reply limit for one sort: one goal id or null per item.
  SKILL_SORT_MAX_TOKENS: 8000,
  // Skill sorts per account per calendar month (UTC), counted as `skillSorts` on the
  // usage document. A sort past the cap is never sent to the model, and the callable
  // replies as a failed sort does, so every item goes to the sheet skill.
  MONTHLY_SKILL_SORT_CAP: 60,
  // The most items one sort takes. A larger request is refused before the count.
  MAX_SORT_ITEMS: 300,
  // The most characters one sort sends to the model: the sum of each sent item's surface,
  // meaning and kind lengths, in item order. Once an item does not fit, it and every later
  // item cost only themselves: none is sent, and each reply entry is null (skills.js).
  MAX_SORT_CHARS: 60000,
  // The most small goals one sort takes.
  MAX_SORT_GOALS: 20,
};
