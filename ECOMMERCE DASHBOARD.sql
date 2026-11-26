/* ============================================================
   CLASSICMODELS - DATA PREPROCESSING, EDA & POWER BI VIEW
   Structure:
     PART 1. Data Understanding
     PART 2. Preprocessing (data quality checks)
     PART 3. Exploratory Data Analysis (EDA)
     PART 4. Create view for Power BI
     PART 5. Validate the final view
   ============================================================ */

USE classicmodels;


/* ############################################################
   PART 1. DATA UNDERSTANDING
   ############################################################ */

/* 1.1 Row count of every table */
SELECT 'customers'    AS table_name, COUNT(*) AS total_rows FROM customers
UNION ALL SELECT 'employees',    COUNT(*) FROM employees
UNION ALL SELECT 'offices',      COUNT(*) FROM offices
UNION ALL SELECT 'orderdetails', COUNT(*) FROM orderdetails
UNION ALL SELECT 'orders',       COUNT(*) FROM orders
UNION ALL SELECT 'payments',     COUNT(*) FROM payments
UNION ALL SELECT 'productlines', COUNT(*) FROM productlines
UNION ALL SELECT 'products',     COUNT(*) FROM products;

/* 1.2 Data period covered */
SELECT MIN(orderDate) AS first_order,
       MAX(orderDate) AS last_order
FROM orders;

/* 1.3 Order status distribution */
SELECT status,
       COUNT(*) AS total_orders,
       ROUND(COUNT(*) * 100 / SUM(COUNT(*)) OVER (), 2) AS pct_of_orders
FROM orders
GROUP BY status
ORDER BY total_orders DESC;


/* ############################################################
   PART 2. PREPROCESSING (DATA QUALITY CHECKS)
   ############################################################ */

/* ---------- 2.1 MISSING VALUES ---------- */

/* customers */
SELECT COUNT(*)                                AS total_rows,
       SUM(addressLine2 IS NULL)               AS null_addressLine2,
       SUM(state IS NULL)                      AS null_state,
       SUM(postalCode IS NULL)                 AS null_postalCode,
       SUM(salesRepEmployeeNumber IS NULL)     AS null_salesRep,
       SUM(creditLimit IS NULL)                AS null_creditLimit
FROM customers;

/* orders: NULL shippedDate is expected for orders that were not shipped */
SELECT COUNT(*)                                AS total_rows,
       SUM(shippedDate IS NULL)                AS null_shippedDate,
       ROUND(SUM(shippedDate IS NULL) * 100 / COUNT(*), 2) AS pct_null_shippedDate,
       SUM(comments IS NULL)                   AS null_comments
FROM orders;

/* which statuses have NULL shippedDate? */
SELECT status, COUNT(*) AS orders_without_shipped_date
FROM orders
WHERE shippedDate IS NULL
GROUP BY status;

/* products */
SELECT COUNT(*)                                AS total_rows,
       SUM(productDescription IS NULL)         AS null_description,
       SUM(buyPrice IS NULL OR MSRP IS NULL)   AS null_price
FROM products;

/* ---------- 2.2 DUPLICATES ---------- */

/* duplicate customers (same name) */
SELECT customerName, COUNT(*) AS cnt
FROM customers
GROUP BY customerName
HAVING COUNT(*) > 1;

/* duplicate products (same name) */
SELECT productName, COUNT(*) AS cnt
FROM products
GROUP BY productName
HAVING COUNT(*) > 1;

/* duplicate order lines (one product should appear once per order) */
SELECT orderNumber, productCode, COUNT(*) AS cnt
FROM orderdetails
GROUP BY orderNumber, productCode
HAVING COUNT(*) > 1;

/* duplicate order numbers */
SELECT orderNumber, COUNT(*) AS cnt
FROM orders
GROUP BY orderNumber
HAVING COUNT(*) > 1;

/* ---------- 2.3 REFERENTIAL INTEGRITY (orphan records) ---------- */

/* orders without a valid customer */
SELECT o.orderNumber
FROM orders o
LEFT JOIN customers c ON c.customerNumber = o.customerNumber
WHERE c.customerNumber IS NULL;

/* order lines without a valid product */
SELECT od.orderNumber, od.productCode
FROM orderdetails od
LEFT JOIN products p ON p.productCode = od.productCode
WHERE p.productCode IS NULL;

/* order lines without a valid order */
SELECT od.orderNumber
FROM orderdetails od
LEFT JOIN orders o ON o.orderNumber = od.orderNumber
WHERE o.orderNumber IS NULL;

/* ---------- 2.4 INVALID / ILLOGICAL VALUES ---------- */

/* zero or negative quantity or price */
SELECT *
FROM orderdetails
WHERE quantityOrdered <= 0 OR priceEach <= 0;

/* buy price higher than MSRP (negative margin by design) */
SELECT productCode, productName, buyPrice, MSRP
FROM products
WHERE buyPrice > MSRP;

/* shipped before it was ordered */
SELECT orderNumber, orderDate, shippedDate
FROM orders
WHERE shippedDate < orderDate;

/* required date earlier than order date */
SELECT orderNumber, orderDate, requiredDate
FROM orders
WHERE requiredDate < orderDate;

/* negative stock */
SELECT productCode, productName, quantityInStock
FROM products
WHERE quantityInStock < 0;

/* ---------- 2.5 TEXT CONSISTENCY ---------- */

/* leading or trailing spaces */
SELECT 'customerName' AS column_name, COUNT(*) AS rows_with_extra_spaces
FROM customers WHERE customerName <> TRIM(customerName)
UNION ALL
SELECT 'country', COUNT(*) FROM customers WHERE country <> TRIM(country)
UNION ALL
SELECT 'productName', COUNT(*) FROM products WHERE productName <> TRIM(productName);

/* country spelling check: scan this list for inconsistent names */
SELECT DISTINCT country FROM customers ORDER BY country;

/* ---------- 2.6 OUTLIERS ---------- */

/* basic statistics of order lines */
SELECT MIN(quantityOrdered)           AS min_qty,
       MAX(quantityOrdered)           AS max_qty,
       ROUND(AVG(quantityOrdered), 2) AS avg_qty,
       MIN(priceEach)                 AS min_price,
       MAX(priceEach)                 AS max_price,
       ROUND(AVG(priceEach), 2)       AS avg_price
FROM orderdetails;

/* order lines sold far from MSRP (below 50% or above 150%) */
SELECT od.orderNumber, p.productName, od.priceEach, p.MSRP,
       ROUND(od.priceEach / p.MSRP * 100, 1) AS pct_of_msrp
FROM orderdetails od
JOIN products p ON p.productCode = od.productCode
WHERE od.priceEach < 0.5 * p.MSRP
   OR od.priceEach > 1.5 * p.MSRP
ORDER BY pct_of_msrp;

/* ---------- 2.7 PREPROCESSING DECISIONS ----------
   Fill in after running the checks above:
   - orders.shippedDate NULL      -> kept as NULL (order not shipped yet)
   - customers.state NULL         -> replaced with 'N/A' in the view
   - customers without sales rep  -> LEFT JOIN so the rows are not lost
   - Cancelled orders             -> kept in the view, filtered in Power BI
   - Duplicates / orphan records  -> none found (update if your result differs)
   ------------------------------------------------------- */


/* ############################################################
   PART 3. EXPLORATORY DATA ANALYSIS (EDA)
   ############################################################ */

/* ---------- 3.1 OVERALL PERFORMANCE ---------- */

/* Total revenue, total orders, average order value (all statuses) */
SELECT ROUND(SUM(od.quantityOrdered * od.priceEach), 2)               AS total_revenue,
       COUNT(DISTINCT od.orderNumber)                                 AS total_orders,
       ROUND(SUM(od.quantityOrdered * od.priceEach)
             / COUNT(DISTINCT od.orderNumber), 2)                     AS avg_order_value
FROM orderdetails od;

/* Revenue and profit, excluding cancelled orders */
SELECT ROUND(SUM(od.quantityOrdered * od.priceEach), 2)                  AS revenue,
       ROUND(SUM(od.quantityOrdered * (od.priceEach - p.buyPrice)), 2)   AS profit,
       ROUND(SUM(od.quantityOrdered * (od.priceEach - p.buyPrice))
             / SUM(od.quantityOrdered * od.priceEach) * 100, 2)          AS profit_margin_pct
FROM orders o
JOIN orderdetails od ON od.orderNumber = o.orderNumber
JOIN products p      ON p.productCode = od.productCode
WHERE o.status <> 'Cancelled';

/* ---------- 3.2 PRODUCTS ---------- */

/* Top 10 products by revenue */
SELECT p.productName,
       SUM(od.quantityOrdered * od.priceEach) AS revenue
FROM products p
JOIN orderdetails od ON od.productCode = p.productCode
GROUP BY p.productName
ORDER BY revenue DESC
LIMIT 10;

/* Most sold products by quantity */
SELECT p.productName,
       SUM(od.quantityOrdered) AS total_quantity
FROM products p
JOIN orderdetails od ON od.productCode = p.productCode
GROUP BY p.productName
ORDER BY total_quantity DESC
LIMIT 10;

/* Revenue and profit by product line, with contribution % */
SELECT p.productLine,
       ROUND(SUM(od.quantityOrdered * od.priceEach), 2)                   AS revenue,
       ROUND(SUM(od.quantityOrdered * (od.priceEach - p.buyPrice)), 2)    AS profit,
       ROUND(SUM(od.quantityOrdered * (od.priceEach - p.buyPrice))
             / SUM(od.quantityOrdered * od.priceEach) * 100, 2)           AS profit_margin_pct,
       ROUND(SUM(od.quantityOrdered * od.priceEach) * 100
             / SUM(SUM(od.quantityOrdered * od.priceEach)) OVER (), 2)    AS revenue_contribution_pct
FROM products p
JOIN orderdetails od ON od.productCode = p.productCode
GROUP BY p.productLine
ORDER BY revenue DESC;

/* Average MSRP by product line */
SELECT productLine,
       ROUND(AVG(MSRP), 2) AS average_price
FROM products
GROUP BY productLine
ORDER BY average_price DESC;

/* Products with the lowest stock */
SELECT productName, productLine, quantityInStock
FROM products
ORDER BY quantityInStock ASC
LIMIT 10;

/* Products that have never been sold */
SELECT p.productName
FROM products p
LEFT JOIN orderdetails od ON od.productCode = p.productCode
WHERE od.productCode IS NULL;

/* ---------- 3.3 CUSTOMERS ---------- */

/* Top 10 customers by revenue */
SELECT c.customerName,
       ROUND(SUM(od.quantityOrdered * od.priceEach), 2) AS total_revenue
FROM customers c
JOIN orders o        ON o.customerNumber = c.customerNumber
JOIN orderdetails od ON od.orderNumber = o.orderNumber
GROUP BY c.customerName
ORDER BY total_revenue DESC
LIMIT 10;

/* Customers with the most orders */
SELECT c.customerName,
       COUNT(o.orderNumber) AS order_count
FROM customers c
JOIN orders o ON o.customerNumber = c.customerNumber
GROUP BY c.customerName
ORDER BY order_count DESC
LIMIT 10;

/* Customers who have never ordered
   (checked against orders, not payments) */
SELECT c.customerName, c.country
FROM customers c
LEFT JOIN orders o ON o.customerNumber = c.customerNumber
WHERE o.orderNumber IS NULL;

/* ---------- 3.4 GEOGRAPHY ---------- */

/* Revenue by country */
SELECT c.country,
       ROUND(SUM(od.quantityOrdered * od.priceEach), 2) AS total_revenue
FROM customers c
JOIN orders o        ON o.customerNumber = c.customerNumber
JOIN orderdetails od ON od.orderNumber = o.orderNumber
GROUP BY c.country
ORDER BY total_revenue DESC;

/* Countries with the most customers */
SELECT country, COUNT(customerName) AS customer_count
FROM customers
GROUP BY country
ORDER BY customer_count DESC
LIMIT 10;

/* ---------- 3.5 TIME TREND ---------- */

/* Monthly revenue with month-over-month growth */
WITH monthly AS (
    SELECT YEAR(o.orderDate)  AS year,
           MONTH(o.orderDate) AS month,
           SUM(od.quantityOrdered * od.priceEach) AS revenue
    FROM orders o
    JOIN orderdetails od ON od.orderNumber = o.orderNumber
    GROUP BY YEAR(o.orderDate), MONTH(o.orderDate)
)
SELECT year, month,
       ROUND(revenue, 2) AS revenue,
       ROUND((revenue - LAG(revenue) OVER (ORDER BY year, month))
             / LAG(revenue) OVER (ORDER BY year, month) * 100, 2) AS mom_growth_pct
FROM monthly
ORDER BY year, month;

/* Yearly revenue (2005 is a partial year) */
SELECT YEAR(o.orderDate) AS year,
       ROUND(SUM(od.quantityOrdered * od.priceEach), 2) AS revenue
FROM orders o
JOIN orderdetails od ON od.orderNumber = o.orderNumber
GROUP BY YEAR(o.orderDate)
ORDER BY year;

/* ---------- 3.6 SALES TEAM ---------- */

/* Revenue by sales rep */
SELECT CONCAT(e.firstName, ' ', e.lastName) AS sales_rep,
       ROUND(SUM(od.quantityOrdered * od.priceEach), 2) AS total_revenue
FROM employees e
JOIN customers c     ON c.salesRepEmployeeNumber = e.employeeNumber
JOIN orders o        ON o.customerNumber = c.customerNumber
JOIN orderdetails od ON od.orderNumber = o.orderNumber
GROUP BY e.employeeNumber, sales_rep
ORDER BY total_revenue DESC;

/* ---------- 3.7 ORDER STATUS & CANCELLATIONS ---------- */

/* Revenue by order status */
SELECT o.status,
       COUNT(DISTINCT o.orderNumber) AS total_orders,
       ROUND(SUM(od.quantityOrdered * od.priceEach), 2) AS revenue,
       ROUND(SUM(od.quantityOrdered * od.priceEach) * 100
             / SUM(SUM(od.quantityOrdered * od.priceEach)) OVER (), 2) AS pct_of_revenue
FROM orders o
JOIN orderdetails od ON od.orderNumber = o.orderNumber
GROUP BY o.status
ORDER BY revenue DESC;

/* Cancelled revenue by product line */
SELECT p.productLine,
       ROUND(SUM(od.quantityOrdered * od.priceEach), 2) AS cancelled_value
FROM orders o
JOIN orderdetails od ON od.orderNumber = o.orderNumber
JOIN products p      ON p.productCode = od.productCode
WHERE o.status = 'Cancelled'
GROUP BY p.productLine
ORDER BY cancelled_value DESC;

/* Revenue still at risk (On Hold, In Process, Disputed) */
SELECT o.status,
       COUNT(DISTINCT o.orderNumber) AS total_orders,
       ROUND(SUM(od.quantityOrdered * od.priceEach), 2) AS revenue_at_risk
FROM orders o
JOIN orderdetails od ON od.orderNumber = o.orderNumber
WHERE o.status IN ('On Hold', 'In Process', 'Disputed')
GROUP BY o.status;

/* ---------- 3.8 SHIPPING PERFORMANCE ---------- */

/* Average days to ship, and share of late shipments */
SELECT ROUND(AVG(DATEDIFF(shippedDate, orderDate)), 1) AS avg_days_to_ship,
       SUM(shippedDate > requiredDate)                 AS late_shipments,
       ROUND(SUM(shippedDate > requiredDate) * 100
             / COUNT(shippedDate), 2)                  AS late_pct
FROM orders
WHERE shippedDate IS NOT NULL;

/* ---------- 3.9 PAYMENTS ---------- */

/* Payments vs order revenue per year (payments are linked to customers, not orders) */
SELECT YEAR(paymentDate) AS year,
       COUNT(*)          AS payment_count,
       ROUND(SUM(amount), 2) AS total_paid
FROM payments
GROUP BY YEAR(paymentDate)
ORDER BY year;


/* ############################################################
   PART 4. CREATE VIEW FOR POWER BI
   ############################################################ */

CREATE OR REPLACE VIEW vw_sales AS
SELECT
    o.orderNumber,
    o.orderDate,
    o.shippedDate,
    o.status,
    c.customerName,
    c.country,
    COALESCE(c.state, 'N/A') AS state,
    p.productName,
    p.productLine,
    od.quantityOrdered,
    od.priceEach,
    ROUND(od.quantityOrdered * od.priceEach, 2) AS salesAmount,
    ROUND(od.quantityOrdered * (od.priceEach - p.buyPrice), 2) AS profit,
    CONCAT(e.firstName, ' ', e.lastName) AS salesRep
FROM orders o
JOIN orderdetails od ON od.orderNumber = o.orderNumber
JOIN products p      ON p.productCode = od.productCode
JOIN customers c     ON c.customerNumber = o.customerNumber
LEFT JOIN employees e ON e.employeeNumber = c.salesRepEmployeeNumber;


/* ############################################################
   PART 5. VALIDATE THE FINAL VIEW
   ############################################################ */

/* 5.1 Preview */
SELECT * FROM vw_sales LIMIT 10;

/* 5.2 Row count must equal the number of order lines */
SELECT (SELECT COUNT(*) FROM vw_sales)     AS view_rows,
       (SELECT COUNT(*) FROM orderdetails) AS orderdetails_rows;

/* 5.3 Total sales must match the raw calculation */
SELECT (SELECT ROUND(SUM(salesAmount), 2) FROM vw_sales)                    AS view_total,
       (SELECT ROUND(SUM(quantityOrdered * priceEach), 2) FROM orderdetails) AS raw_total;

/* 5.4 Duplicate check on the view (should return no rows) */
SELECT orderNumber, productName, COUNT(*) AS cnt
FROM vw_sales
GROUP BY orderNumber, productName
HAVING COUNT(*) > 1;

/* 5.5 Remaining NULLs in the view */
SELECT COUNT(*)                          AS total_rows,
       SUM(shippedDate IS NULL)          AS null_shippedDate,
       SUM(salesRep IS NULL)             AS null_salesRep,
       SUM(customerName IS NULL)         AS null_customerName,
       SUM(salesAmount IS NULL)          AS null_salesAmount
FROM vw_sales;