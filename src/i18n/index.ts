import { nb } from './nb';
import { en } from './en';

export const copy = { nb, en };
export type Language = keyof typeof copy;
export const languages = ['nb', 'en'] as const;
export const home = { nb: '/', en: '/en/' };
export const repo = 'https://github.com/mteinum/norsk-slektsforskning';
