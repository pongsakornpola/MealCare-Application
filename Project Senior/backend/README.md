# Backend (Express + MySQL)

API สำหรับจัดการผู้ใช้ เมนูอาหาร การค้นหา และแชทแบบเรียลไทม์ด้วย Socket.io

## เตรียมระบบ

1. ติดตั้ง Node.js และ MySQL
2. สร้างฐานข้อมูลและตาราง:
   - เปิด MySQL แล้วรันไฟล์ `schema.sql`
3. ตั้งค่า environment:
   - คัดลอกไฟล์ `.env.example` เป็น `.env` และใส่ค่าจริงของ MySQL
4. ติดตั้งแพ็กเกจและรัน:

```bash
cd backend
npm install
npm run dev
# หรือ
npm start
```

เซิร์ฟเวอร์จะรันที่ `http://localhost:5000` และเปิด CORS ให้ `http://localhost:3000`

## Endpoints สำคัญ

- `GET /api/health` ตรวจสอบสถานะ
- `GET /api/dishes` รายการเมนูทั้งหมด
- `GET /api/dishes/search?q=...` ค้นหาเมนูด้วย LIKE
- `POST /api/dishes` เพิ่มเมนู (ตัวอย่างสำหรับหลังบ้าน)
- `PUT /api/dishes/:id` แก้ไขเมนู
- `DELETE /api/dishes/:id` ลบเมนู
 - `DELETE /api/dishes/all` ลบเมนูทั้งหมด (ต้องเป็น admin + ใส่ Bearer JWT)
- `POST /api/auth/register` สมัครผู้ใช้
- `POST /api/auth/login` เข้าสู่ระบบ (คืน JWT)

### AI: วิเคราะห์ภาพอาหารและโภชนาการ

- `POST /api/ai/image-nutrition`
  - Body (JSON):
    - `imageBase64`: รูปแบบ Base64 (รองรับ data URL prefix)
    - `mimeType` (ตัวเลือก): `image/jpeg` หรือ `image/png`
    - `nameHint` (ตัวเลือก): ใส่คีย์เวิร์ดช่วยโมเดล เช่น "ข้าวต้มหมู"
  - ใช้ Gemini ระบุชื่อเมนู + ประมาณ portion (กรัม) และเรียก API Ninjas ดึงโภชนาการ
  - คืนค่า: `{ dishId, nameTh, nameEn, portionG, nutrition: { energyKcal, proteinG, carbsG, fatG, sugarG }, source }`
  - ต้องตั้งค่า `.env`: `GEMINI_API_KEY` และ (แนะนำ) `NINJAS_API_KEY`

ตัวอย่างคำสั่งทดสอบ (PowerShell):

```powershell
$u = 'https://images.unsplash.com/photo-1543353071-087092ec393a?w=400'
$b64 = [Convert]::ToBase64String((Invoke-WebRequest -Uri $u).Content)
$payload = @{ imageBase64 = $b64; mimeType = 'image/jpeg' } | ConvertTo-Json
Invoke-RestMethod -Method Post -Uri 'http://localhost:5000/api/ai/image-nutrition' -ContentType 'application/json' -Body $payload
```

## Chat (Socket.io)

- เชื่อมต่อ Socket ที่ `ws://localhost:5000`
- อีเวนต์ที่ใช้:
  - `chat:send` ส่งข้อความ `{ userId, sender, text }`
  - `chat:new` รับข้อความใหม่ broadcast กลับมา

> หมายเหตุ: สำหรับภาษาไทย FULLTEXT ใน MySQL อาจไม่แม่นยำ ในระยะเริ่มต้นใช้ LIKE เพียงพอสำหรับ ~30–1,000 รายการ และสามารถอัปเกรดไปใช้เครื่องมือค้นหาเฉพาะ (เช่น Meilisearch/Elasticsearch) เมื่อข้อมูลโตขึ้น