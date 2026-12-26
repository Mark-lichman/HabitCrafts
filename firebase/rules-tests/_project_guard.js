// The project every rules test runs against, and the refusal of the live project
// (docs/standards.md S10; docs/plans/2026-12-23-standards-enforcement.md,
// Task 5, End state 3).
//
// Each rules test file takes PROJECT_ID from here, never from its own line. The id is
// GCLOUD_PROJECT, which `firebase emulators:exec` sets, or else demo-habitcrafts. A
// `demo-` project can never reach a live Firebase service. If GCLOUD_PROJECT names the live
// project, requiring this file throws, so no rules test starts against it.
'use strict';

const PRODUCTION_PROJECT_ID = 'tiny-habits-jf61nl';
const DEFAULT_PROJECT_ID = 'demo-habitcrafts';

/// The project id for [env], or a throw if [env] names the live project.
function projectIdFor(env) {
  const id = env.GCLOUD_PROJECT || DEFAULT_PROJECT_ID;
  if (id === PRODUCTION_PROJECT_ID) {
    throw new Error(
      `GCLOUD_PROJECT is the live project ${PRODUCTION_PROJECT_ID}. ` +
        'Rules tests run only on the emulators, against a demo- project.',
    );
  }
  return id;
}

const PROJECT_ID = projectIdFor(process.env);

module.exports = { PROJECT_ID, PRODUCTION_PROJECT_ID, DEFAULT_PROJECT_ID, projectIdFor };
