// ดึงข้อมูลให้หน้าเว็บ -> GET /api/data   (ลบ: DELETE /api/data?user=ชื่อ)
const { redis } = require("../lib/redis");

const ONLINE_MS = 40 * 1000;       // ไม่มี heartbeat เกิน 40 วิ = หลุด
const OFFLINE_MS = 10 * 60 * 1000; // หลุดเกิน 10 นาที = ไม่ได้ออนไลน์

function status(a) {
  const age = Date.now() - a.lastSeen;
  if (a.state === "offline") return "offline";
  if (a.state === "dropped") return age > OFFLINE_MS ? "offline" : "dropped";
  if (age <= ONLINE_MS) return "online";
  return age > OFFLINE_MS ? "offline" : "dropped";
}

module.exports = async (req, res) => {
  const dash = process.env.DASH_KEY || process.env.API_KEY;
  if (req.headers["x-dash-key"] !== dash) return res.status(401).json({ error: "bad key" });

  if (req.method === "DELETE") {
    const key = "acc:" + String(req.query.user || "").toLowerCase();
    await redis("SREM", "accounts", key);
    await redis("DEL", key);
    return res.json({ ok: true });
  }

  const keys = await redis("SMEMBERS", "accounts");
  const rows = keys.length ? await redis("MGET", ...keys) : [];
  const accounts = rows
    .filter(Boolean)
    .map((r) => JSON.parse(r))
    .map((a) => ({ ...a, status: status(a) }));
  res.setHeader("Cache-Control", "no-store");
  res.json({ now: Date.now(), accounts });
};
