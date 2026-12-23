import type { APIRoute } from 'astro';

// Brukes av smoke-testen etter deploy for å bekrefte at riktig bygg er publisert.
export const GET: APIRoute = () => {
	const body = {
		commit: process.env.GITHUB_SHA ?? 'local',
		run: process.env.GITHUB_RUN_ID ?? null,
		builtAt: new Date().toISOString(),
	};
	return new Response(JSON.stringify(body) + '\n', {
		headers: { 'Content-Type': 'application/json; charset=utf-8' },
	});
};
