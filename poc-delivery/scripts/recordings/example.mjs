// Example: sign in to the OpenShift AI dashboard, open the model catalog, caption it, finish.
import { start, caption, login, startStopwatch, finish, DASH } from './lib.mjs';

const NAME = 'EXAMPLE';
const rec = await start(NAME);
const { page } = rec;
await page.addLocatorHandler(page.getByText('Welcome to OpenShift AI'), async () => { await page.getByRole('button', { name: 'Close' }).first().click(); });
await login(page, process.env.ADMIN_USER || 'admin', process.env.ADMIN_PASSWORD);
await startStopwatch(page);
await page.goto(`${DASH}/ai-hub/models/catalog`, { waitUntil: 'domcontentloaded' });
await caption(page, 'Step 1 · AI hub → Models → Catalog: validated models with provenance and licence', 3000);
await finish(rec, NAME);
