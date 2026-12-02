// รับข้อมูลจากสคริป (Executor) -> POST /api/report
const { redis } = require("../lib/redis");

module.exports = async (req, res) => {
  if (req.method !== "POST") return res.status(405).end();
  if (req.headers["x-api-key"] !== process.env.API_KEY)
    return res.status(401).json({ error: "bad api key" });

  const b = typeof req.body === "string" ? JSON.parse(req.body) : req.body || {};
  const user = String(b.user || "").slice(0, 40);
  if (!user) return res.status(400).json({ error: "user required" });

  const key = "acc:" + user.toLowerCase();
  const raw = await redis("GET", key);
  const a = raw ? JSON.parse(raw) : { items: {}, log: [], since: Date.now() };
  const now = Date.now();
  const ev = b.event || "heartbeat";

  if (ev === "join" || a.state !== "online") a.since = now;
  a.user = user;
  a.userId = b.userId;
  a.placeId = String(b.placeId || "");
  a.jobId = b.jobId;
  a.game = b.game;
  a.script = b.script;
  a.lastSeen = now;
  a.msg = b.msg || "";
  a.state = ev === "disconnect" ? "dropped" : ev === "logout" ? "offline" : "online";

  // ไอเทมที่ได้ แยกตาม PlaceId
  const pid = a.placeId;
  for (const [name, amt] of Object.entries(b.items || {})) {
    const n = Number(amt);
    if (!n) continue;
    a.items[pid] = a.items[pid] || {};
    a.items[pid][name] = (a.items[pid][name] || 0) + n;
    a.log.unshift({ t: now, place: pid, name, amt: n });
  }
  a.log = a.log.slice(0, 40);

  await redis("SET", key, JSON.stringify(a));
  await redis("SADD", "accounts", key);
  res.json({ ok: true });
};
