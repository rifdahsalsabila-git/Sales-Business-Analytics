# Classic Models: Sales & Cancellation Analytics (SQL + Power BI)

Dashboard penjualan dan pembatalan order pada database **classicmodels** (perusahaan retail model mobil/scale model klasik). **SQL** dipakai untuk mengekstrak data dari 6 tabel menjadi satu view, lalu **Power BI** dipakai untuk feature engineering (DAX), pemodelan metrik, dan visualisasi dalam dashboard dua halaman.

![MySQL](https://img.shields.io/badge/-MySQL-4479A1?style=flat-square&logo=mysql&logoColor=white)
![MySQL Workbench](https://img.shields.io/badge/-MySQL%20Workbench-00758F?style=flat-square&logo=mysql&logoColor=white)
![Power BI](https://img.shields.io/badge/-Power%20BI-F2C811?style=flat-square&logo=powerbi&logoColor=black)

---

## 📋 Ringkasan

`classicmodels` adalah database contoh yang umum dipakai untuk latihan SQL, berisi data pelanggan, pesanan, produk, pembayaran, karyawan, dan kantor cabang.

Project ini menjawab dua pertanyaan bisnis:

1. **Bagaimana performa penjualan secara keseluruhan?** (sales, profit, margin, produk, negara, pelanggan, sales rep)
2. **Seberapa besar kerugian akibat order yang dibatalkan, dan berapa revenue yang masih berisiko?**

Alur kerjanya:

1. **SQL:** menggabungkan `orders`, `orderdetails`, `products`, `customers`, `employees`, dan `offices` menjadi satu view bernama `ecommerce` dengan **grain 1 baris = 1 order line**.
2. **Power BI (feature engineering):** menambahkan calculated column (`Sales Amount`, `Cost Amount`, `Profit`, `Year-Month`, `Is Cancelled`, `Is At Risk`) dan DAX measure.
3. **Power BI (dashboard):** visualisasi dua halaman, yaitu **Sales Overview** dan **Cancellation & Revenue at Risk**.

## 🗄️ Sumber Data

Tabel yang dipakai dari database `classicmodels`:

| Tabel | Dipakai untuk |
|---|---|
| `orders` | Tanggal order, tanggal required, tanggal kirim, status |
| `orderdetails` | Quantity dan harga jual per item |
| `products` | Product line, harga beli (`buyPrice`), MSRP |
| `customers` | Nama customer, negara, kota, credit limit |
| `employees` | Sales rep dari tiap customer |
| `offices` | Kota, negara, dan territory kantor sales rep |

`payments` dan `productlines` tidak dipakai. `payments` terhubung ke customer, bukan ke order, jadi tidak bisa dicocokkan dengan profit per order.

### View `ecommerce`

```sql
CREATE VIEW ecommerce AS
SELECT
  o.orderNumber, od.orderLineNumber,
  o.orderDate, o.requiredDate, o.shippedDate, o.status,
  c.customerNumber, c.customerName, c.country, c.city, c.creditLimit,
  p.productCode, p.productName, p.productLine, p.buyPrice, p.MSRP,
  od.quantityOrdered, od.priceEach,
  e.employeeNumber, CONCAT(e.firstName,' ',e.lastName) AS salesRepName,
  f.city AS officeCity, f.country AS officeCountry, f.territory
FROM orders o
JOIN orderdetails od ON o.orderNumber = od.orderNumber
JOIN products p      ON od.productCode = p.productCode
JOIN customers c     ON o.customerNumber = c.customerNumber
LEFT JOIN employees e ON c.salesRepEmployeeNumber = e.employeeNumber
LEFT JOIN offices f   ON e.officeCode = f.officeCode;
```

- `JOIN` biasa untuk tabel inti order, dan `LEFT JOIN` untuk `employees` dan `offices` agar customer tanpa sales rep tetap masuk.
- Order berstatus **Cancelled tetap ada di view** dan difilter di Power BI, supaya kerugian akibat pembatalan bisa dianalisis.
- Hasilnya **2.996 baris** dari **326 order**, rentang **6 Jan 2003 sampai 31 Mei 2005**.

## 🔧 Feature Engineering (Power BI)

| Kolom | Rumus | Fungsi |
|---|---|---|
| `Sales Amount` | `quantityOrdered * priceEach` | Penjualan per baris |
| `Cost Amount` | `quantityOrdered * buyPrice` | Biaya per baris |
| `Profit` | `Sales Amount - Cost Amount` | Profit per baris |
| `Year`, `Month Number` | dari `orderDate` | Analisis waktu |
| `Year-Month` | `FORMAT(orderDate, "YYYY-MM")` | Tren bulanan |
| `Is Cancelled` | `1` jika status = Cancelled | Flag order batal |
| `Is At Risk` | `1` jika status = On Hold, Disputed, atau In Process | Flag revenue berisiko |

Di Power Query, `buyPrice` dan `priceEach` diubah ke tipe **Currency**.

## 📊 Dashboard Power BI

Data diambil langsung dari view `ecommerce` (MySQL, `localhost:3306`). Dashboard memakai **Import mode**, jadi data baru muncul setelah **Refresh**.

### Halaman 1: Sales Overview
*Bagaimana performa bisnis secara keseluruhan?*

- **KPI cards:** Total Profit, Total Sales, Profit Margin %, Number of Orders, Average Order Value
- **Tren** Total Sales dan Total Profit per waktu
- **Total Sales dan Profit by Product Line**
- **Total Profit by Country** (peta)
- **Top Customer by Profit**
- **Top Sales Rep by Number of Orders**
- **Order Status** (semua status)
- **Slicer:** rentang tanggal, country, dan product line

### Halaman 2: Cancellation & Revenue at Risk
*Seberapa besar kerugian akibat pembatalan, dan apa yang masih berisiko?*

- **KPI cards:** Cancelled Orders, Cancel Rate %, Profit Lost (Cancelled), Average Cancel Order Value, Revenue at Risk
- **Tren** Cancelled Orders per waktu
- **Cancelled Orders by Product Line**
- **Cancelled Orders by Country** (peta)
- **Top Customer by Cancel Sales**
- **Top Sales by Cancel Sales**
- **Revenue at Risk by Product Line** (pie chart)
- **Slicer:** rentang tanggal, country, dan product line

### DAX Measures

Order **Cancelled tidak dihitung** di KPI penjualan. `KEEPFILTERS` dipakai agar slicer atau axis status tetap berfungsi.

```DAX
Total Sales =
CALCULATE(SUM('classicmodels ecommerce'[Sales Amount]),
          KEEPFILTERS('classicmodels ecommerce'[status] <> "Cancelled"))

Total Profit =
CALCULATE(SUM('classicmodels ecommerce'[Profit]),
          KEEPFILTERS('classicmodels ecommerce'[status] <> "Cancelled"))

Number of Orders =
CALCULATE(DISTINCTCOUNT('classicmodels ecommerce'[orderNumber]),
          KEEPFILTERS('classicmodels ecommerce'[status] <> "Cancelled"))

Average Order Value = DIVIDE([Total Sales], [Number of Orders])
Profit Margin %     = DIVIDE([Total Profit], [Total Sales])

-- Semua status (untuk Order Status dan penyebut Cancel Rate)
Total Orders (All) = DISTINCTCOUNT('classicmodels ecommerce'[orderNumber])

-- Cancellation
Cancelled Orders =
CALCULATE(DISTINCTCOUNT('classicmodels ecommerce'[orderNumber]),
          KEEPFILTERS('classicmodels ecommerce'[status] = "Cancelled"))

Cancelled Sales =
CALCULATE(SUM('classicmodels ecommerce'[Sales Amount]),
          KEEPFILTERS('classicmodels ecommerce'[status] = "Cancelled"))

Profit Lost (Cancelled) =
CALCULATE(SUM('classicmodels ecommerce'[Profit]),
          KEEPFILTERS('classicmodels ecommerce'[status] = "Cancelled"))

Cancel Rate %              = DIVIDE([Cancelled Orders], [Total Orders (All)])
Average Cancel Order Value = DIVIDE([Cancelled Sales], [Cancelled Orders])

-- Revenue yang masih berisiko (On Hold, Disputed, In Process)
Revenue at Risk =
CALCULATE(SUM('classicmodels ecommerce'[Sales Amount]),
          'classicmodels ecommerce'[Is At Risk] = 1)
```

## 💡 Key Findings

**Penjualan (di luar order yang dibatalkan)**

- Total sales **$9,37 juta** dengan profit **$3,73 juta**, profit margin **39,84%**, dari **320 order** dengan rata-rata nilai order **$29,27 ribu**.
- **Classic Cars** adalah product line terbesar, sekitar **40%** dari total sales (≈$3,77 juta). Trains paling kecil (≈$0,18 juta).
- **USA** adalah negara dengan profit terbesar (≈$1,29 juta, sekitar 35% dari total profit), diikuti Spain dan France.
- Dua customer teratas, **Euro+ Shopping Channel** dan **Mini Gifts Distributors Ltd.**, menyumbang sekitar **15%** dari total profit.
- Sales rep dengan order terbanyak adalah **Gerard Hernandez** (42 order).

**Pembatalan dan risiko**

- Hanya **6 dari 326 order (1,84%)** yang dibatalkan, tetapi nilainya **$238,9 ribu** dengan profit hilang **$94,4 ribu**.
- Rata-rata order yang dibatalkan (**$39,8 ribu**) lebih besar dari rata-rata order normal (**$29,3 ribu**), jadi yang batal cenderung order bernilai besar.
- Setiap order yang dibatalkan berasal dari **customer yang berbeda** (tidak ada customer yang berulang kali membatalkan).
- **Revenue at Risk** mencapai **$366,0 ribu** dari **13 order** (On Hold 4, In Process 6, Disputed 3).

## 🛠️ Skill yang Ditunjukkan

- `JOIN` multi-tabel (inner dan left join) dan pembuatan **view** sebagai data source siap pakai untuk BI
- Penentuan **grain** data dan pemilihan tabel yang relevan
- Feature engineering dengan calculated column di Power BI
- **DAX measures** (`CALCULATE`, `KEEPFILTERS`, `DISTINCTCOUNT`, `DIVIDE`)
- Desain dashboard dua halaman dengan KPI, slicer, dan chart yang saling terfilter
- Analisis pembatalan order dan revenue at risk

## 📁 Struktur Project

```
classicmodels-sql-analysis/
├── ECOMMERCE_DASHBOARD_2.sql    # preview tabel dan pembuatan view ecommerce
├── ECOMMERCE_DASHBOARD_2.pbix   # dashboard Power BI (2 halaman)
├── erd.png                      # screenshot/export diagram ERD
└── README.md
```

## ⚙️ Cara Menjalankan

1. Install [MySQL Workbench](https://dev.mysql.com/downloads/workbench/) dan MySQL Server.
2. Download dataset `classicmodels` (data + skema) dari [mysqltutorial.org](https://www.mysqltutorial.org/getting-started-with-mysql/mysql-sample-database/) lalu jalankan file `.sql`-nya di Workbench (**File → Run SQL Script**).
3. Buka `ECOMMERCE_DASHBOARD_2.sql` dan jalankan bagian `CREATE VIEW ecommerce`.
4. Untuk dashboard, install **MySQL Connector/NET**, lalu buka `ECOMMERCE_DASHBOARD_2.pbix` di Power BI Desktop.
5. Jika data tidak muncul, ubah sumber data: **Transform data → Data source settings**, arahkan ke server `localhost:3306`, database `classicmodels`, lalu klik **Refresh**.

## 📌 Catatan

- Rentang data adalah **2003-2005**, dan tahun 2005 hanya sampai Mei, jadi hati-hati saat membandingkan antar tahun.
- Tabel `payments` terhubung ke customer, bukan ke order, sehingga tidak dipakai untuk analisis profit per order.
- Karena grain-nya per order line, jumlah order selalu dihitung dengan `DISTINCTCOUNT(orderNumber)`, bukan `COUNT` baris.
- Definisi **Revenue at Risk** adalah asumsi: order berstatus On Hold, In Process, atau Disputed. Ubah kolom `Is At Risk` jika definisinya berbeda.
- Tidak ada kolom tanggal pembatalan, jadi analisis waktu untuk pembatalan memakai tanggal order atau required date.
- Data pembatalan kecil (6 order), jadi ranking customer atau sales rep pada halaman cancel sebaiknya dilihat dari nilai (Cancelled Sales), bukan jumlah order.

## 📫 Kontak

`Rifdah Salsabila` — [LinkedIn](https://www.linkedin.com/in/rifdah-salsabila-732998218/)
