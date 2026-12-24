import { jaga, keluar, masuk } from '../_pintu.js';

export const POST = (req) => masuk(req);
export const DELETE = async (req) => (await jaga(req)) ?? keluar();
