import { loadSvedocsRoute } from '$lib/loadPage';
import config from 'virtual:svedocs/config';
import pages from 'virtual:svedocs/page-index';
import { createSvedocsRouteEntries } from 'svedocs/routes';
import type { PageLoad } from './$types';

export function entries() {
  return createSvedocsRouteEntries(pages, config)
    .filter((path) => path !== '/')
    .map((path) => ({ path: path.replace(/^\//, '') }));
}

export const load: PageLoad = ({ params }) => loadSvedocsRoute(params.path);
