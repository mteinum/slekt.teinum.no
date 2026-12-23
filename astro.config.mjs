// @ts-check
import { defineConfig } from 'astro/config';

// https://astro.build/config
export default defineConfig({
	site: 'https://slekt.teinum.no',
	// Apache/cPanel serverer katalog-indekser (/side/index.html) uten videre oppsett.
	build: { format: 'directory' },
	trailingSlash: 'ignore',
});
