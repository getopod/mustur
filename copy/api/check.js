import { handleCallback } from '@vercel/queue';
import { tick } from 'mustur';

export const POST = handleCallback(tick);
