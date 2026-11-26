# Classic Models — Sales & Business Analytics (SQL + Power BI)

Analisis data penjualan pada database **classicmodels** (perusahaan retail model mobil/scale model klasik) menggunakan **SQL** untuk data preprocessing dan exploratory data analysis (EDA), lalu divisualisasikan dalam **dashboard Power BI** dua halaman untuk membantu pengambilan keputusan bisnis.

![MySQL](https://img.shields.io/badge/-MySQL-4479A1?style=flat-square&logo=mysql&logoColor=white)
![MySQL Workbench](https://img.shields.io/badge/-MySQL%20Workbench-00758F?style=flat-square&logo=mysql&logoColor=white)
![Power BI](https://img.shields.io/badge/-Power%20BI-F2C811?style=flat-square&logo=powerbi&logoColor=black)

---

## 📋 Ringkasan

`classicmodels` adalah database contoh yang umum dipakai untuk latihan SQL, berisi data operasional sebuah perusahaan seperti: pelanggan, pesanan, produk, pembayaran, karyawan, dan kantor cabang.

Project ini terdiri dari tiga tahap:

1. **Preprocessing (SQL):** memeriksa kualitas data, yaitu missing value, duplikat, orphan record, nilai tidak wajar, konsistensi teks, dan outlier.
2. **EDA (SQL):** menjawab pertanyaan bisnis seputar revenue, produk, pelanggan, wilayah, tren waktu, tim sales, status order, dan pengiriman.
3. **Dashboard (Power BI):** data digabung menjadi satu view (`vw_sales`) lalu divisualisasikan dalam dashboard dua halaman: **Overview** dan **Insights**.

## 🗄️ Skema Database

8 tabel yang saling berelasi:

| Tabel | Isi |
|---|---|
| `customers` | Data pelanggan (nama, kontak, negara, credit limit) |
| `orders` | Pesanan (tanggal order, tanggal kirim, status) |
| `orderdetails` | Detail item per pesanan (produk, jumlah, harga) |
| `products` | Katalog produk (nama, harga beli, MSRP, stok) |
| `productlines` | Kategori/lini produk |
| `payments` | Riwayat pembayaran pelanggan |
| `employees` | Data karyawan/sales rep |
| `offices` | Kantor cabang perusahaan |

Relasi utama dapat dilihat pada `erd.png`.

## 🧹 Data Preprocessing

Semua pengecekan ada di **Part 2** pada file `ECOMMERCE_DASHBOARD.sql`:

| Pengecekan | Keterangan |
|---|---|
| Missing values | `customers`, `orders`, dan `products` |
| Duplikat | Pelanggan, produk, order line, dan nomor order |
| Referential integrity | Order tanpa pelanggan, order line tanpa produk atau order |
| Nilai tidak wajar | Quantity/harga ≤ 0, barang dikirim sebelum dipesan, `buyPrice` > MSRP, stok negatif |
| Konsistensi teks | Spasi berlebih dan ejaan nama negara |
| Outlier | Harga jual jauh dari MSRP (di bawah 50% atau di atas 150%) |

**Keputusan preprocessing:**

- `shippedDate` NULL (sekitar 2% baris) dibiarkan NULL karena menandakan order belum dikirim, bukan error data.
- `state` NULL diganti `'N/A'` di view supaya tidak muncul blank di visualisasi.
- Pelanggan tanpa sales rep tetap dipertahankan dengan `LEFT JOIN`.
- Order berstatus *Cancelled* tetap masuk ke view dan difilter di Power BI, supaya kerugian akibat pembatalan bisa dianalisis.

## ❓ Pertanyaan Bisnis yang Dijawab (EDA)

**Performa keseluruhan**
1. Berapa total revenue, jumlah order, dan rata-rata nilai order?
2. Berapa revenue, profit, dan profit margin (di luar order yang dibatalkan)?

**Produk**

3. 10 produk dengan revenue terbesar
4. Produk paling laku berdasarkan kuantitas terjual
5. Revenue, profit, margin, dan persentase kontribusi tiap lini produk
6. Rata-rata harga (MSRP) per lini produk
7. Produk dengan stok paling sedikit
8. Produk yang belum pernah terjual

**Pelanggan & wilayah**

9. 10 pelanggan dengan total pembelian terbesar
10. Pelanggan dengan jumlah order terbanyak
11. Pelanggan yang belum pernah melakukan order
12. Revenue per negara
13. Negara dengan jumlah pelanggan terbanyak

**Tren & tim sales**

14. Revenue bulanan beserta pertumbuhan month-over-month
15. Revenue tahunan
16. Revenue per sales rep

**Status order & pengiriman**

17. Revenue per status order
18. Nilai order yang dibatalkan per lini produk
19. Revenue yang masih berisiko (On Hold, In Process, Disputed)
20. Rata-rata hari pengiriman dan persentase pengiriman terlambat
21. Total pembayaran per tahun

## 📊 Dashboard Power BI

Data diambil dari view `vw_sales` (gabungan `orders`, `orderdetails`, `products`, `customers`, dan `employees`), dengan satu baris per order line.

### Halaman 1: Overview
*Bagaimana performa bisnis secara keseluruhan?*

- **KPI cards:** Total Sales, Total Profit, Profit Margin %, Total Orders, Average Order Value
- **Tren** sales dan profit per waktu
- **Sales by product line**
- **Profit by country** (peta)
- **Top Customers** dan **Top Sales Person**
- **Slicer:** rentang tanggal, negara, dan product line

### Halaman 2: Insights
*Seberapa besar kerugian akibat pembatalan, dan apa yang masih berisiko?*

- **KPI cards:** Cancelled Value, Cancel Rate %, Revenue at Risk
- **Key Insight:** teks dinamis yang berubah mengikuti slicer
- **Recommendation:** rekomendasi tindak lanjut untuk manajemen
- **Order Status** dan **Cancelled by Product Line**

### DAX Measures

```DAX
Total Sales      = SUM('classicmodels vw_sales'[salesAmount])
Total Profit     = SUM('classicmodels vw_sales'[profit])
Profit Margin %  = DIVIDE([Total Profit], [Total Sales])
Total Orders     = DISTINCTCOUNT('classicmodels vw_sales'[orderNumber])
Avg Order Value  = DIVIDE([Total Sales], [Total Orders])

Cancelled Value  = CALCULATE([Total Sales], 'classicmodels vw_sales'[status] = "Cancelled")
Cancel Rate %    = DIVIDE([Cancelled Value], [Total Sales])
Revenue at Risk  = CALCULATE([Total Sales],
                     'classicmodels vw_sales'[status] IN {"On Hold", "In Process", "Disputed"})
```

## 🛠️ Skill yang Ditunjukkan

- Data quality checking: missing value, duplikat, orphan record, outlier
- Desain skema & ERD (Entity-Relationship Diagram) di MySQL Workbench
- `JOIN` multi-tabel (inner join, left join)
- Agregasi (`SUM`, `COUNT`, `AVG`) dengan `GROUP BY` dan `HAVING`
- Window function (`SUM() OVER`, `LAG`) dan CTE
- Pembuatan **view** sebagai data source siap pakai untuk BI
- Validasi hasil: total di view dicocokkan dengan perhitungan data mentah
- Pemodelan data dan **DAX measures** di Power BI
- Desain dashboard dan data storytelling (insight dan rekomendasi)

## 📁 Struktur Project

```
classicmodels-sql-analysis/
├── ECOMMERCE_DASHBOARD.sql    # preprocessing, EDA, pembuatan view, dan validasi
├── ECOMMERCE_DASHBOARD.pbix   # dashboard Power BI (2 halaman)
├── sql workbench.mwb          # file model MySQL Workbench (skema + ERD)
├── erd.png                    # screenshot/export diagram ERD
└── README.md
```

## ⚙️ Cara Menjalankan

1. Install [MySQL Workbench](https://dev.mysql.com/downloads/workbench/) dan MySQL Server (8.0 atau lebih baru, karena script memakai window function).
2. Download dataset `classicmodels` (data + skema) dari [mysqltutorial.org](https://www.mysqltutorial.org/getting-started-with-mysql/mysql-sample-database/) lalu jalankan file `.sql`-nya di Workbench (**File → Run SQL Script**).
3. Buka `ECOMMERCE_DASHBOARD.sql` di Workbench dan jalankan berurutan:
   - **Part 1-3:** pemahaman data, preprocessing, dan EDA
   - **Part 4:** membuat view `vw_sales`
   - **Part 5:** validasi view
4. Untuk dashboard, install **MySQL Connector/NET**, lalu buka `ECOMMERCE_DASHBOARD.pbix` di Power BI Desktop.
5. Jika data tidak muncul, ubah sumber data: **Transform data → Data source settings**, arahkan ke server `localhost:3306`, database `classicmodels`, lalu klik **Refresh**.

## 📌 Catatan

- Rentang data adalah **2003-2005**, dan tahun 2005 hanya sebagian, jadi hati-hati saat membandingkan antar tahun.
- Tabel `payments` terhubung ke pelanggan, bukan ke order, sehingga tidak bisa dicocokkan dengan order tertentu.
- Jumlah order yang dibatalkan relatif kecil dibanding total penjualan, tetapi tetap dianalisis untuk melihat pola dan potensi kerugian.

## 📫 Kontak

`Rifdah Salsabila` — [LinkedIn](https://www.linkedin.com/in/rifdah-salsabila-732998218/)
