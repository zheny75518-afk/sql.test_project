--соответсвие количества синтетических данных--

SELECT 'customers' AS table_name, COUNT(*) AS row_count
FROM customers

UNION ALL

SELECT 'orders', COUNT(*) 
FROM orders

UNION ALL

SELECT 'products', COUNT(*)
FROM products

UNION ALL

SELECT 'order_items', COUNT(*)
FROM order_items;

--актуальность дат заказов относительно дат регистрации--

SELECT o.order_id, c.customer_id, c.registration_date, o.order_date
FROM customers c
INNER JOIN orders o
ON c.customer_id = o.customer_id
WHERE c.registration_date > o.order_date;

--разрешенные статусы заказов--

SELECT * FROM orders
WHERE 
status NOT IN ('completed','cancelled','pending');

--проверка наличий позиций в заказах--

SELECT o.order_id FROM orders o
LEFT JOIN order_items oi
ON o.order_id = oi.order_id
WHERE oi.order_id IS NULL;
