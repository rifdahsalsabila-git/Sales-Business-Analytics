/* Preview setiap dataset */
select * from customers;
select * from employees;
select * from offices;
select * from orderdetails;
select * from orders;
select * from payments;
select * from productlines;
select * from products;

/* Extract dataset yg dibutuhkan untuk EDA dan preprocessing lanjut di Python */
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

SELECT * FROM ecommerce;