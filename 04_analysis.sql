-- №1. Основные показатели магазина

SELECT
    COUNT(DISTINCT o.order_id) AS total_orders,
    COUNT(DISTINCT o.customer_id) AS total_customers,
    SUM(oi.quantity) AS total_units,
    SUM(oi.unit_price * oi.quantity) AS total_revenue,
    ROUND(SUM(oi.unit_price * oi.quantity) /
        NULLIF(COUNT(DISTINCT o.order_id), 0), 2) AS avg_order_value
FROM orders o
INNER JOIN order_items oi
    ON o.order_id = oi.order_id
WHERE o.status = 'completed';


-- №2. Динамика продаж по месяцам

SELECT
    DATE_TRUNC('month', order_date) AS month,
    COUNT(DISTINCT o.order_id) AS total_orders,
    COUNT(DISTINCT o.customer_id) AS total_clients,
    SUM(oi.unit_price * oi.quantity) AS revenue,
    ROUND(SUM(oi.unit_price * oi.quantity) /
        NULLIF(COUNT(DISTINCT o.order_id), 0), 2) AS avg_order_value
FROM orders o
INNER JOIN order_items oi
    ON o.order_id = oi.order_id
    AND o.status = 'completed'
GROUP BY DATE_TRUNC('month', order_date)
ORDER BY month;


-- №3. Эффективность продаж по городам

SELECT
    c.city,
    COUNT(DISTINCT c.customer_id) AS total_customers,
    COUNT(DISTINCT o.customer_id) AS active_customers,
    ROUND(COUNT(DISTINCT o.customer_id)::NUMERIC /
        NULLIF(COUNT(DISTINCT c.customer_id), 0), 2) AS conversion_rate,
    COUNT(DISTINCT o.order_id) AS total_orders,
    COALESCE(SUM(oi.unit_price * oi.quantity), 0) AS total_revenue,
    ROUND(SUM(oi.unit_price * oi.quantity) /
        NULLIF(COUNT(DISTINCT o.order_id), 0), 2) AS avg_order_value
FROM customers c
LEFT JOIN orders o
    ON o.customer_id = c.customer_id
    AND o.status = 'completed'
LEFT JOIN order_items oi
    ON o.order_id = oi.order_id
GROUP BY c.city
ORDER BY total_revenue DESC;

-- №4. Эффективность товарных категорий

SELECT
    p.category,
    COUNT(DISTINCT p.product_id) AS total_products,
    COUNT(DISTINCT CASE
        WHEN o.status = 'completed' THEN oi.product_id
    END) AS sold_products,
    COALESCE(SUM(CASE
        WHEN o.status = 'completed' THEN oi.quantity
    END), 0) AS total_units,
    COUNT(DISTINCT o.order_id) AS total_orders,
    COALESCE(SUM(CASE
        WHEN o.status = 'completed' THEN oi.quantity * oi.unit_price
    END), 0) AS total_revenue
FROM products p
LEFT JOIN order_items oi
    ON p.product_id = oi.product_id
LEFT JOIN orders o
    ON oi.order_id = o.order_id
    AND o.status = 'completed'
GROUP BY p.category
ORDER BY total_revenue DESC;

-- №5. Рейтинг товаров внутри категорий 

WITH product_stats AS (
    SELECT
        p.category,
        p.product_name,
        SUM(oi.quantity) AS total_units,
        SUM(oi.quantity * oi.unit_price) AS total_revenue,
        DENSE_RANK() OVER (
            PARTITION BY p.category
            ORDER BY SUM(oi.quantity * oi.unit_price) DESC
        ) AS revenue_rank
    FROM products p
    INNER JOIN order_items oi
        ON oi.product_id = p.product_id
    INNER JOIN orders o
        ON o.order_id = oi.order_id
        AND o.status = 'completed'
    GROUP BY p.category, p.product_id, p.product_name
)
SELECT *
FROM product_stats
WHERE revenue_rank <= 3
ORDER BY category, revenue_rank;

-- №6. Анализ повторных покупок

WITH stats_by_client AS (
    SELECT
        c.customer_id,
        COUNT(CASE
            WHEN o.status = 'completed' THEN 1
        END) AS orders_count
    FROM customers c
    LEFT JOIN orders o
        ON o.customer_id = c.customer_id
    GROUP BY c.customer_id
)
SELECT
    COUNT(customer_id) AS total_customers,
    COUNT(CASE
        WHEN orders_count >= 1 THEN 1
    END) AS active_customers,
    COUNT(CASE
        WHEN orders_count = 1 THEN 1
    END) AS one_time_customers,
    COUNT(CASE
        WHEN orders_count >= 2 THEN 1
    END) AS repeat_customers,
    COUNT(CASE
        WHEN orders_count = 0 THEN 1
    END) AS inactive_customers,
    ROUND(
        COUNT(CASE WHEN orders_count >= 2 THEN 1 END)::NUMERIC
        / NULLIF(COUNT(CASE WHEN orders_count >= 1 THEN 1 END), 0),
        2
    ) AS repeat_purchase_rate
FROM stats_by_client;

-- №7. Динамика выручки по месяцам (MoM)

WITH monthly_stats AS (
    SELECT
        DATE_TRUNC('month', o.order_date) AS month,
        SUM(oi.unit_price * oi.quantity) AS total_revenue
    FROM orders o
    INNER JOIN order_items oi
        ON oi.order_id = o.order_id
        AND o.status = 'completed'
    GROUP BY month
),
revenue_stats AS (
    SELECT
        month,
        total_revenue,
        LAG(total_revenue, 1) OVER (
            ORDER BY month
        ) AS previous_revenue
    FROM monthly_stats
)
SELECT
    month,
    total_revenue,
    previous_revenue,
    total_revenue - previous_revenue AS revenue_change,
    ROUND(
        (total_revenue - previous_revenue)
        / NULLIF(previous_revenue, 0),
        2
    ) AS growth_rate
FROM revenue_stats
ORDER BY month;

-- №8. Накопительная выручка

WITH monthly_stats AS (
    SELECT
        DATE_TRUNC('month', o.order_date) AS month,
        SUM(oi.unit_price * oi.quantity) AS total_revenue
    FROM orders o
    INNER JOIN order_items oi
        ON oi.order_id = o.order_id
        AND o.status = 'completed'
    GROUP BY month
)
SELECT
    month,
    total_revenue,
    SUM(total_revenue) OVER (
        ORDER BY month
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS cumulative_revenue,
    ROUND(
        total_revenue / NULLIF(SUM(total_revenue) OVER(), 0),
        4
    ) AS revenue_share,
    ROUND(
        SUM(total_revenue) OVER (
            ORDER BY month
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) / NULLIF(SUM(total_revenue) OVER(), 0),
        4
    ) AS cumulative_share
FROM monthly_stats
ORDER BY month;

-- №9. ABC-анализ клиентов

WITH customer_stats AS (
    SELECT
        c.customer_id,
        c.name,
        SUM(oi.quantity * oi.unit_price) AS total_revenue
    FROM customers c
    INNER JOIN orders o
        ON o.customer_id = c.customer_id
        AND o.status = 'completed'
    INNER JOIN order_items oi
        ON oi.order_id = o.order_id
    GROUP BY c.customer_id, c.name
),
revenue_stats AS (
    SELECT
        customer_id,
        name,
        total_revenue,
        total_revenue
            / NULLIF(SUM(total_revenue) OVER(), 0)
            AS revenue_share,
        SUM(total_revenue) OVER (
            ORDER BY total_revenue DESC, customer_id
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) / NULLIF(SUM(total_revenue) OVER(), 0)
            AS cumulative_share
    FROM customer_stats
)
SELECT
    customer_id,
    name,
    total_revenue,
    ROUND(revenue_share, 4) AS revenue_share,
    ROUND(cumulative_share, 4) AS cumulative_share,
    CASE
        WHEN cumulative_share IS NULL THEN NULL
        WHEN cumulative_share <= 0.80 THEN 'A'
        WHEN cumulative_share <= 0.95 THEN 'B'
        ELSE 'C'
    END AS abc_segment
FROM revenue_stats
ORDER BY total_revenue DESC, customer_id;

-- №10. Анализ клиентской активности (Recency)

WITH customer_activity AS (
    SELECT
        c.customer_id,
        c.name,
        MAX(o.order_date) AS last_order_date,
        COUNT(o.order_id) AS total_orders
    FROM customers c
    LEFT JOIN orders o
        ON o.customer_id = c.customer_id
        AND o.status = 'completed'
    GROUP BY c.customer_id, c.name
),
recency_stats AS (
    SELECT
        *,
        DATE '2026-11-30' - last_order_date
            AS days_since_last_order
    FROM customer_activity
)
SELECT
    customer_id,
    name,
    last_order_date,
    total_orders,
    days_since_last_order,
    CASE
        WHEN total_orders = 0 THEN 'Never purchased'
        WHEN days_since_last_order <= 30 THEN 'Active'
        WHEN days_since_last_order <= 60 THEN 'At risk'
        ELSE 'Inactive'
    END AS activity_segment
FROM recency_stats
ORDER BY days_since_last_order DESC NULLS LAST,
         customer_id;