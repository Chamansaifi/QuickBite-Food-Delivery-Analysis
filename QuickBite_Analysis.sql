-- =========================================
-- QUICKBITE PROJECT - SQL ANALYSIS
-- =========================================

-- 1. Select Database

USE quickbite_db;

-- 2. Import Orders Data

-- LOAD DATA LOCAL INFILE
-- 'C:/Users/chama/OneDrive/Desktop/QuickBite_Project2/quickbite_orders_clean.csv'
-- INTO TABLE orders
-- FIELDS TERMINATED BY ','
-- OPTIONALLY ENCLOSED BY '"'
-- LINES TERMINATED BY '\n'
-- IGNORE 1 ROWS
-- (order_id, customer_id, restaurant_id, rider_id, order_time,
--  order_month, order_hour, promised_minutes, delivered_time,
--  delivery_minutes, is_late, status, cancel_reason, items_count,
--  order_value, discount, delivery_fee, net_revenue, coupon_code,
--  payment_mode, rating);

-- 3. Data Cleaning - Missing Ratings

SET SQL_SAFE_UPDATES = 0;

UPDATE orders
SET rating = NULL
WHERE rating = 0;

-- 4. Data Cleaning - Cancelled Orders

UPDATE orders
SET delivery_minutes = NULL
WHERE status = 'Cancelled';


-- 5. Data Cleaning - Invalid Delivered Records

UPDATE orders
SET delivery_minutes = NULL,
    is_late = NULL
WHERE status = 'Delivered'
AND delivery_minutes = 0;


-- 6. Data Cleaning - Missing Delivered Dates

UPDATE orders
SET delivered_time = NULL
WHERE YEAR(delivered_time) = 0;

-- 7. Verify Total Orders

SELECT COUNT(*) AS total_orders
FROM orders;


-- 8. Verify All Tables

SELECT
    (SELECT COUNT(*) FROM customers) AS customers,
    (SELECT COUNT(*) FROM restaurants) AS restaurants,
    (SELECT COUNT(*) FROM riders) AS riders,
    (SELECT COUNT(*) FROM orders) AS orders;
    
    -- 9. Order Status and Cancellation Rate

SELECT
    status,
    COUNT(*) AS total_orders,
    ROUND(
        COUNT(*) * 100.0 /
        (SELECT COUNT(*) FROM orders), 2
    ) AS percentage
FROM orders
GROUP BY status;

-- 10. Average Delivery Time

SELECT
    ROUND(AVG(delivery_minutes), 2) AS avg_delivery_minutes
FROM orders
WHERE status = 'Delivered'
AND delivery_minutes IS NOT NULL;

-- 11. Overall Late Delivery Rate

SELECT
    COUNT(*) AS measurable_orders,
    SUM(is_late) AS late_orders,
    ROUND(AVG(is_late) * 100, 2) AS late_rate_percent
FROM orders
WHERE is_late IS NOT NULL;

-- 12. Late Delivery Rate by City

SELECT
    r.city,
    COUNT(*) AS total_orders,
    SUM(o.is_late) AS late_orders,
    ROUND(AVG(o.is_late) * 100, 2) AS late_rate_percent
FROM orders o
JOIN restaurants r
    ON o.restaurant_id = r.restaurant_id
WHERE o.is_late IS NOT NULL
GROUP BY r.city
ORDER BY late_rate_percent DESC;

-- 13. Late Delivery Rate by Vehicle Type

SELECT
    r.vehicle_type,
    COUNT(*) AS total_orders,
    SUM(o.is_late) AS late_orders,
    ROUND(AVG(o.is_late) * 100, 2) AS late_rate_percent
FROM orders o
JOIN riders r
    ON o.rider_id = r.rider_id
WHERE o.is_late IS NOT NULL
GROUP BY r.vehicle_type
ORDER BY late_rate_percent DESC;


-- 14. Late Delivery Rate by Order Hour

SELECT
    order_hour,
    COUNT(*) AS total_orders,
    SUM(is_late) AS late_orders,
    ROUND(AVG(is_late) * 100, 2) AS late_rate_percent
FROM orders
WHERE is_late IS NOT NULL
GROUP BY order_hour
ORDER BY order_hour;


-- 15. Restaurant Performance Analysis

SELECT
    r.restaurant_id,
    r.restaurant_name,
    r.city,
    COUNT(o.order_id) AS total_orders,
    SUM(o.net_revenue) AS total_revenue,
    ROUND(AVG(o.rating), 2) AS avg_rating
FROM restaurants r
JOIN orders o
    ON r.restaurant_id = o.restaurant_id
GROUP BY
    r.restaurant_id,
    r.restaurant_name,
    r.city
ORDER BY total_revenue DESC
LIMIT 10;

-- 16. Repeat Customer Analysis

SELECT
    COUNT(*) AS total_customers,
    SUM(CASE WHEN total_orders > 1 THEN 1 ELSE 0 END)
        AS repeat_customers,
    ROUND(
        SUM(CASE WHEN total_orders > 1 THEN 1 ELSE 0 END)
        * 100.0 / COUNT(*), 2
    ) AS repeat_customer_rate
FROM (
    SELECT
        customer_id,
        COUNT(*) AS total_orders
    FROM orders
    WHERE status = 'Delivered'
    GROUP BY customer_id
) AS customer_summary;


-- 17. Coupon Code Analysis

SELECT
    CASE
        WHEN coupon_code = 'QUICK50' THEN 'QUICK50'
        ELSE 'No QUICK50'
    END AS coupon_group,
    COUNT(*) AS total_orders,
    COUNT(DISTINCT customer_id) AS total_customers,
    ROUND(SUM(net_revenue), 2) AS total_revenue,
    ROUND(AVG(net_revenue), 2) AS avg_revenue_per_order
FROM orders
WHERE status = 'Delivered'
GROUP BY coupon_group;


-- 18. Repeat Rate by First Order Coupon

WITH ranked_orders AS (
    SELECT
        customer_id,
        order_id,
        order_time,
        coupon_code,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY order_time, order_id
        ) AS rn
    FROM orders
    WHERE status = 'Delivered'
),
first_orders AS (
    SELECT
        customer_id,
        coupon_code
    FROM ranked_orders
    WHERE rn = 1
),
customer_totals AS (
    SELECT
        customer_id,
        COUNT(*) AS total_orders
    FROM orders
    WHERE status = 'Delivered'
    GROUP BY customer_id
)
SELECT
    CASE
        WHEN f.coupon_code = 'QUICK50' THEN 'QUICK50'
        ELSE 'No QUICK50'
    END AS first_order_coupon,
    COUNT(*) AS total_customers,
    SUM(CASE WHEN c.total_orders > 1 THEN 1 ELSE 0 END)
        AS repeat_customers,
    ROUND(
        SUM(CASE WHEN c.total_orders > 1 THEN 1 ELSE 0 END)
        * 100.0 / COUNT(*), 2
    ) AS repeat_rate
FROM first_orders f
JOIN customer_totals c
    ON f.customer_id = c.customer_id
GROUP BY first_order_coupon;


-- 19. Cancellation Analysis by City and Reason

SELECT
    r.city,
    o.cancel_reason,
    COUNT(*) AS cancelled_orders
FROM orders o
JOIN restaurants r
    ON o.restaurant_id = r.restaurant_id
WHERE o.status = 'Cancelled'
GROUP BY r.city, o.cancel_reason
ORDER BY cancelled_orders DESC;

-- 20. Late Delivery Rate by City and Hour

SELECT
    r.city,
    o.order_hour,
    COUNT(*) AS total_orders,
    SUM(o.is_late) AS late_orders,
    ROUND(AVG(o.is_late) * 100, 2) AS late_rate_percent
FROM orders o
JOIN restaurants r
    ON o.restaurant_id = r.restaurant_id
WHERE o.is_late IS NOT NULL
GROUP BY r.city, o.order_hour
ORDER BY r.city, o.order_hour;


-- 21. Average Rating by Delivery Delay

SELECT
    CASE
        WHEN delivery_minutes - promised_minutes <= 0
            THEN 'On Time'
        WHEN delivery_minutes - promised_minutes <= 10
            THEN '1-10 Minutes Late'
        WHEN delivery_minutes - promised_minutes <= 20
            THEN '11-20 Minutes Late'
        ELSE 'More than 20 Minutes Late'
    END AS delay_category,
    COUNT(*) AS total_orders,
    ROUND(AVG(rating), 2) AS average_rating
FROM orders
WHERE status = 'Delivered'
AND delivery_minutes IS NOT NULL
AND rating IS NOT NULL
GROUP BY delay_category
ORDER BY
    CASE delay_category
        WHEN 'On Time' THEN 1
        WHEN '1-10 Minutes Late' THEN 2
        WHEN '11-20 Minutes Late' THEN 3
        ELSE 4
    END;
    
    
    -- 22. Restaurant-wise Cancellation Rate

SELECT
    r.restaurant_id,
    r.restaurant_name,
    r.city,
    COUNT(o.order_id) AS total_orders,
    SUM(CASE
        WHEN o.status = 'Cancelled' THEN 1
        ELSE 0
    END) AS cancelled_orders,
    ROUND(
        SUM(CASE
            WHEN o.status = 'Cancelled' THEN 1
            ELSE 0
        END) * 100.0 / COUNT(o.order_id), 2
    ) AS cancellation_rate
FROM restaurants r
JOIN orders o
    ON r.restaurant_id = o.restaurant_id
GROUP BY
    r.restaurant_id,
    r.restaurant_name,
    r.city
HAVING COUNT(o.order_id) >= 20
ORDER BY cancellation_rate DESC
LIMIT 10;

-- 23. Overall Business Performance Summary

SELECT
    COUNT(*) AS total_orders,
    SUM(status = 'Delivered') AS delivered_orders,
    SUM(status = 'Cancelled') AS cancelled_orders,
    ROUND(
        SUM(status = 'Cancelled') * 100.0 / COUNT(*), 2
    ) AS cancellation_rate,
    ROUND(AVG(
        CASE
            WHEN status = 'Delivered' THEN delivery_minutes
        END
    ), 2) AS avg_delivery_minutes,
    ROUND(SUM(net_revenue), 2) AS total_net_revenue
FROM orders;