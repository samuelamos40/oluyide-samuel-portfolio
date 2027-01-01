-- =========================================================
-- SQL FOR DATA ANALYSIS: PRACTICE EXERCISE
-- Scenario: Lagos Mart (an online retail store)
-- You are the data analyst. Management will ask you questions.
-- Write your query under each question and run it.
-- =========================================================

-- ---------------------------------------------------------
-- STEP 1: Run this setup script ONCE
-- ---------------------------------------------------------
CREATE DATABASE IF NOT EXISTS lagos_mart;
USE lagos_mart;

DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS products;
DROP TABLE IF EXISTS customers;

CREATE TABLE customers (
    customer_id    INT PRIMARY KEY,
    customer_name  VARCHAR(50) NOT NULL,
    gender         CHAR(1),
    city           VARCHAR(50),
    signup_date    DATE
);

CREATE TABLE products (
    product_id     INT PRIMARY KEY,
    product_name   VARCHAR(50) NOT NULL,
    category       VARCHAR(50),
    unit_price     INT NOT NULL
);

CREATE TABLE orders (
    order_id       INT PRIMARY KEY,
    customer_id    INT,
    product_id     INT,
    quantity       INT NOT NULL,
    order_date     DATE,
    status         VARCHAR(20),   -- Delivered, Pending, Cancelled
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id),
    FOREIGN KEY (product_id)  REFERENCES products(product_id)
);

INSERT INTO customers VALUES
(1,  'Adaeze Nwankwo',  'F', 'Lagos',         '2024-01-10'),
(2,  'Bola Ahmed',      'M', 'Abuja',         '2024-02-15'),
(3,  'Chinedu Okoro',   'M', 'Lagos',         '2024-03-01'),
(4,  'Damilola Ajayi',  'F', 'Ibadan',        '2024-03-20'),
(5,  'Emmanuel Udo',    'M', 'Port Harcourt', '2024-04-05'),
(6,  'Fatima Yusuf',    'F', 'Kano',          '2024-04-18'),
(7,  'Gbenga Adeleke',  'M', 'Lagos',         '2024-05-09'),
(8,  'Hauwa Garba',     'F', 'Abuja',         '2024-06-02'),
(9,  'Ikechukwu Obi',   'M', 'Enugu',         '2024-06-21'),
(10, 'Joke Balogun',    'F', 'Lagos',         '2024-07-11');

INSERT INTO products VALUES
(1, 'Laptop',      'Electronics', 450000),
(2, 'Smartphone',  'Electronics', 280000),
(3, 'Office Chair','Furniture',    65000),
(4, 'Desk',        'Furniture',    90000),
(5, 'T-Shirt',     'Clothing',      8000),
(6, 'Sneakers',    'Clothing',     35000),
(7, 'Blender',     'Appliances',   40000),
(8, 'Microwave',   'Appliances',   75000);

INSERT INTO orders VALUES
(1,  1, 1, 1, '2025-01-05', 'Delivered'),
(2,  2, 2, 1, '2025-01-07', 'Delivered'),
(3,  3, 5, 3, '2025-01-09', 'Delivered'),
(4,  1, 6, 2, '2025-01-12', 'Delivered'),
(5,  5, 3, 1, '2025-01-15', 'Cancelled'),
(6,  6, 7, 2, '2025-01-18', 'Delivered'),
(7,  7, 2, 1, '2025-02-02', 'Pending'),
(8,  3, 1, 1, '2025-02-05', 'Delivered'),
(9,  2, 4, 1, '2025-02-10', 'Delivered'),
(10, 8, 5, 4, '2025-02-14', 'Delivered'),
(11, 1, 3, 2, '2025-02-20', 'Delivered'),
(12, 4, 6, 1, '2025-03-01', 'Delivered'),
(13, 9, 7, 1, '2025-03-04', 'Cancelled'),
(14, 7, 1, 1, '2025-03-10', 'Delivered'),
(15, 5, 5, 2, '2025-03-15', 'Delivered'),
(16, 6, 4, 1, '2025-03-22', 'Pending'),
(17, 8, 2, 1, '2025-04-01', 'Delivered'),
(18, 3, 6, 3, '2025-04-08', 'Delivered'),
(19, 2, 5, 5, '2025-04-15', 'Delivered'),
(20, 1, 7, 1, '2025-04-20', 'Delivered');

SELECT * FROM customers;
SELECT * FROM products;
SELECT * FROM orders;

-- NOTE: revenue of an order = quantity * unit_price
-- (unit_price is in the products table, so you will need a JOIN)

-- =========================================================
-- SECTION A: SELECT, WHERE, LIKE, IN, ORDER BY
-- =========================================================

-- Q1. Show all columns for every customer.

SELECT * FROM customers;

-- Q2. Show the name and city of customers who live in Lagos.

SELECT customer_name, city
FROM customers
WHERE city = 'Lagos';


-- Q3. Show product_name and unit_price for products costing more than 50,000,
--     from the most expensive to the cheapest.

SELECT product_name, unit_price
FROM products
WHERE unit_price > 50000
ORDER BY unit_price DESC;


-- Q4. Find all customers whose name starts with the letter 'C'.

SELECT *
FROM customers
WHERE customer_name LIKE 'C%';


-- Q5. Find all customers who live in Lagos, Abuja or Kano (use IN).

SELECT *
FROM customers
WHERE city IN ('Lagos', 'Abuja', 'Kano');


-- Q6. Find all orders that are NOT Delivered.

SELECT *
FROM orders
WHERE status <> 'Delivered'; 


-- =========================================================
-- SECTION B: Aggregation and GROUP BY
-- =========================================================

-- Q7. How many orders have been placed in total?

SELECT COUNT(*) AS total_orders
FROM orders;

-- Q8. What is the total quantity sold for each product_id?

SELECT product_id, SUM(quantity) AS total_quantity
FROM orders
GROUP BY product_id;


-- Q9. How many customers do we have in each city?
--     Show the city with the most customers first.

SELECT city, COUNT(*) AS customer_count
FROM customers
GROUP BY city
ORDER BY customer_count DESC;

-- Q10. What is the average unit_price in each product category?

SELECT category, AVG(unit_price) AS avg_unit_price
FROM products
GROUP BY category;

-- Q11. Show the 3 most expensive products.

SELECT product_name, unit_price
FROM products
ORDER BY unit_price DESC
LIMIT 3;

-- =========================================================
-- SECTION C: JOINS
-- =========================================================

-- Q12. Show order_id, customer_name, product_name and quantity for every order.
--      (3-table join)

SELECT o.order_id, c.customer_name, p.product_name, o.quanitity 
FROM orders o 
JOIN customers c ON o.customer_id = c.customer_id 
JOIN products  p ON o.product_id  = p.product_id;



-- Q13. What is the total revenue for each product category?
--      Call it total_revenue.

SELECT p.catergory, SUM(o.quanitity * p_unit_price) AS 	total_revenue
FROM orders o 
JOIN  products p ON o.product_id = p.product_id
GROUP BY p.category;


-- Q14. Repeat Q13 but count ONLY Delivered orders.
--      Show the category with the highest revenue first.

SELECT p.category, SUM(o.quantity * p.unit_price) AS total_revenue
FROM orders o
JOIN products p ON o.product_id = p.product_id
WHERE o.status = 'Delivered'
GROUP BY p.category
ORDER BY total_revenue DESC;


-- Q15. Which customers have never placed an order?


SELECT c.customer_id, c.customer_name
FROM customers c
LEFT JOIN orders o ON c.customer_id = o.customer_id
WHERE o.order_id IS NULL;


-- Q16. Which products have never been ordered?

SELECT p.product_id, p.product_name
FROM products p
LEFT JOIN orders o ON p.product_id = o.product_id
WHERE o.order_id IS NULL;




-- Q17. Show every customer and how much they have spent in total.
--      Customers with no orders must still appear, showing 0 (not NULL).
--      Hint: LEFT JOIN + COALESCE
  


-- =========================================================
-- SECTION D: SUBQUERIES
-- =========================================================

-- Q18. List products priced above the average product price.


-- Q19. List the orders whose quantity is above the average order quantity.


-- Q20. Using a subquery with IN, list the names of customers
--      who have at least one Delivered order.


-- =========================================================
-- SECTION E: WINDOW FUNCTIONS
-- =========================================================

-- Q21. Show every order (order_id, customer_id, quantity) together with the
--      TOTAL quantity that customer has ordered, next to each row.


-- Q22. Rank the products by unit_price within each category
--      (most expensive = rank 1).


-- Q23. Rank customers by total amount spent (highest spender = rank 1).
--      Show customer_name, total_spent, spend_rank.


-- =========================================================
-- SECTION F: CHALLENGE (the manager's report)
-- =========================================================

-- Q24. For each city, show:
--        number of customers, number of orders, total revenue.
--      Include cities with no orders (revenue = 0).
--      Order by total revenue, highest first.
--      Use clear aliases.


-- =========================================================
-- BONUS (think before you code)
-- =========================================================
-- B1. Why does Q15 use LEFT JOIN + IS NULL and not INNER JOIN?
-- B2. Why can't you write WHERE unit_price > AVG(unit_price)?
-- B3. What is the difference between GROUP BY and PARTITION BY?
