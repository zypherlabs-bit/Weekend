// Verifies the production deployment inputs, or exits 2.
// Used by .github/workflows/production-deploy.yml before any migration command.
import {assertProductionTarget, ProductionRefused} from './guard.mjs';

try {
  const target = assertProductionTarget();
  console.log(`verified production target: ${target.ref}`);
  console.log(`verified backup timestamp: ${target.backupAt}`);
} catch (error) {
  if (error instanceof ProductionRefused) {
    console.error(`PRODUCTION DEPLOYMENT REFUSED: ${error.message}`);
    process.exit(2);
  }
  throw error;
}
