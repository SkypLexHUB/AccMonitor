# Account Monitor (Vercel)

## ติดตั้ง
1. อัปโหลดโฟลเดอร์นี้ขึ้น GitHub แล้ว Import ที่ vercel.com (หรือรัน `npx vercel`)
2. Vercel → Storage / Marketplace → เพิ่ม **Upstash Redis** แล้วเชื่อมกับโปรเจกต์
   (จะได้ env `KV_REST_API_URL` / `KV_REST_API_TOKEN` ให้อัตโนมัติ)
3. Settings → Environment Variables:
   - `API_KEY`  = คีย์ที่ใส่ในสคริป
   - `DASH_KEY` = รหัสเข้าหน้าเว็บ (ไม่ตั้ง = ใช้ API_KEY)
4. Redeploy
5. แก้ `CONFIG` ใน `script.lua` (WEB_URL, API_KEY, WEBHOOK_URL) แล้วรันใน Executor
