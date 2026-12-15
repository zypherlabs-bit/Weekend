// Verifies that the configured environment is staging, or exits 2.
// Used by the staging workflow before any migration or test command.
import {assertStagingEnvironment, StagingRefused} from './guard.mjs';

try {
  const target = assertStagingEnvironment();
  console.log(`verified staging project: ${target.ref}`);
} catch (error) {
  if (error instanceof StagingRefused) {
    console.error(`STAGING REFUSED: ${error.message}`);
    process.exit(2);
  }
  throw error;
}
