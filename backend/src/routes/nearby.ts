import { Router } from 'express';
import { requireAuth, type AuthedRequest } from '../middleware/auth';
import { findUserById, users, workers } from '../store';

const router = Router();

function rank(role: string): number {
  return role === 'customer' ? 0 : role === 'worker' ? 1 : 2;
}

function distKm(latA: number, lonA: number, latB: number, lonB: number) {
  const R = 6371;
  const dLat = ((latB - latA) * Math.PI) / 180;
  const dLon = ((lonB - lonA) * Math.PI) / 180;
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos((latA * Math.PI) / 180) *
      Math.cos((latB * Math.PI) / 180) *
      Math.sin(dLon / 2) ** 2;
  return 2 * R * Math.asin(Math.sqrt(a));
}

function parseLoc(loc: string | undefined) {
  if (!loc) return null;
  const m = loc.trim().split(/[\s,]+/);
  const a = Number(m[0]);
  const b = Number(m[1]);
  return Number.isFinite(a) && Number.isFinite(b) ? { lat: a, lon: b } : null;
}

/** البحث الجغرافي — يُرجع العاملين الأقربين إلى الموقع (عدم وجود موقع = تجاهل الترتيب). */
router.get('/nearby', requireAuth, (req: AuthedRequest, res) => {
  const me = findUserById(req.user!.id);
  const radiusKm = req.user!.radiusKm ?? 25;
  const loc = parseLoc(me?.location);
  const list = users
    .filter((u) => u.role === 'worker')
    .filter((u) => {
      const w = workers.find((x) => x.userId === u.id);
      return w ? w.available : true;
    })
    .filter((u) => {
      if (!loc) return true;
      const p = parseLoc(u.location);
      return p ? distKm(loc.lat, loc.lon, p.lat, p.lon) <= radiusKm : true;
    })
    .sort((a, b) => rank(a.role) - rank(b.role))
    .map((u) => {
      const p = parseLoc(u.location);
      const dist =
        loc && p ? distKm(loc.lat, loc.lon, p.lat, p.lon) : undefined;
      return { user: u, distanceKm: dist };
    });
  res.json({ users: list, radiusKm });
});

export default router;
