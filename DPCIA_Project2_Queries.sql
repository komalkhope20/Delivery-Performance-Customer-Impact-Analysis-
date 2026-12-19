/*
===============================================================================
Project: Delivery Performance & Customer Impact Analysis (Olist E-Commerce)
Author:  Komal Khope
Tool:    MySQL 8.0+
Database: project2
Description:
    End-to-end operational and customer impact analysis examining delivery
    delays, seller/route bottlenecks, review score degradation, cancellation
    patterns, and repeat purchase behavior.
===============================================================================
*/

USE project2;

-- ============================================================================
-- 1. EXECUTIVE KPIs & DATA VALIDATION
-- ============================================================================

-- 1.1 Total number of orders
SELECT 
    COUNT(*) AS total_orders
FROM order_dataset_clean;

-- 1.2 Overall late delivery count and rate (delivered orders only)
SELECT 
    COUNT(*) AS total_delivered_orders,
    SUM(is_late) AS late_orders,
    ROUND(SUM(is_late) * 100.0 / COUNT(*), 2) AS late_delivery_pct
FROM order_dataset_clean
WHERE order_status = 'delivered' 
  AND is_late IS NOT NULL;

-- 1.3 Data quality check: verify late flags across order statuses
SELECT 
    order_status,
    COUNT(*) AS total_orders,
    SUM(is_late) AS flagged_late_orders
FROM order_dataset_clean
GROUP BY order_status
ORDER BY total_orders DESC;

-- 1.4 Average delivery delay in days (all delivered vs. late orders only)
SELECT 
    ROUND(AVG(delay_days), 2) AS avg_delay_all_delivered,
    ROUND(AVG(CASE WHEN is_late = 1 THEN delay_days END), 2) AS avg_delay_late_only
FROM order_dataset_clean
WHERE order_status = 'delivered' 
  AND delay_days IS NOT NULL;


-- ============================================================================
-- 2. OPERATIONAL & CATEGORY ANALYSIS
-- ============================================================================

-- 2.1 Product categories with the highest late delivery rates (min. 50 orders)
-- Note: Uses COUNT(DISTINCT order_id) to keep metrics at order grain despite item-level join
SELECT 
    p.product_category_name_english AS category,
    COUNT(DISTINCT o.order_id) AS total_orders,
    COUNT(DISTINCT CASE WHEN o.is_late = 1 THEN o.order_id END) AS late_orders,
    ROUND(
        100.0 * COUNT(DISTINCT CASE WHEN o.is_late = 1 THEN o.order_id END) 
        / COUNT(DISTINCT o.order_id), 2
    ) AS late_delivery_pct
FROM order_items_clean oi
JOIN product_dataset_clean p 
    ON oi.product_id = p.product_id
JOIN order_dataset_clean o 
    ON oi.order_id = o.order_id
WHERE o.order_status = 'delivered'
  AND o.is_late IS NOT NULL
GROUP BY p.product_category_name_english
HAVING total_orders >= 50
ORDER BY late_delivery_pct DESC;

-- 2.2 Sellers with the highest late delivery rates (min. 20 orders)
SELECT 
    s.seller_id,
    s.seller_city,
    s.seller_state,
    COUNT(DISTINCT o.order_id) AS total_orders,
    COUNT(DISTINCT CASE WHEN o.is_late = 1 THEN o.order_id END) AS late_orders,
    ROUND(
        100.0 * COUNT(DISTINCT CASE WHEN o.is_late = 1 THEN o.order_id END) 
        / COUNT(DISTINCT o.order_id), 2
    ) AS late_delivery_rate_pct
FROM order_items_clean oi
JOIN order_dataset_clean o 
    ON oi.order_id = o.order_id
JOIN seller_dataset_clean s 
    ON oi.seller_id = s.seller_id
WHERE o.order_status = 'delivered'
  AND o.is_late IS NOT NULL
GROUP BY s.seller_id, s.seller_city, s.seller_state
HAVING total_orders >= 20
ORDER BY late_delivery_rate_pct DESC, late_orders DESC
LIMIT 15;

-- 2.3 Customer states ranked by late delivery rate
SELECT 
    c.customer_state,
    COUNT(o.order_id) AS total_orders,
    SUM(CASE WHEN o.is_late = 1 THEN 1 ELSE 0 END) AS late_orders,
    ROUND(
        100.0 * SUM(CASE WHEN o.is_late = 1 THEN 1 ELSE 0 END) 
        / COUNT(o.order_id), 2
    ) AS late_delivery_rate_pct
FROM order_dataset_clean o
JOIN customer_dataset_clean c 
    ON o.customer_id = c.customer_id
WHERE o.order_status = 'delivered'
  AND o.is_late IS NOT NULL
GROUP BY c.customer_state
ORDER BY late_delivery_rate_pct DESC;


-- ============================================================================
-- 3. CUSTOMER IMPACT: REVIEWS & REPEAT PURCHASES
-- ============================================================================

-- 3.1 Late delivery rate by customer review score
CREATE OR REPLACE VIEW vw_review_late_summary AS
SELECT 
    re.review_score,
    COUNT(*) AS total_reviews,
    SUM(ord.is_late) AS num_late,
    ROUND(SUM(ord.is_late) * 100.0 / COUNT(*), 2) AS late_pct
FROM order_review_clean AS re
JOIN order_dataset_clean AS ord
    ON re.order_id = ord.order_id
GROUP BY re.review_score
ORDER BY re.review_score ASC;


-- 3.2 Weighted overall average review score
SELECT 
    ROUND(SUM(review_score * total_reviews) / SUM(total_reviews), 2) AS avg_review_score
FROM vw_review_late_summary;

-- 3.3 Repeat purchase rate: First order late vs. on time
WITH customer_orders AS (
    SELECT 
        c.customer_unique_id,
        o.order_id,
        o.order_purchase_timestamp,
        o.is_late,
        ROW_NUMBER() OVER (
            PARTITION BY c.customer_unique_id 
            ORDER BY o.order_purchase_timestamp ASC, o.order_id ASC
        ) AS order_seq,
        COUNT(*) OVER (
            PARTITION BY c.customer_unique_id
        ) AS total_orders
    FROM order_dataset_clean o
    JOIN customer_dataset_clean c 
        ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
      AND o.is_late IS NOT NULL
)
SELECT 
    CASE 
        WHEN is_late = 1 THEN 'First Order Late'
        ELSE 'First Order On Time'
    END AS first_order_status,
    COUNT(*) AS total_customers,
    SUM(CASE WHEN total_orders > 1 THEN 1 ELSE 0 END) AS repeat_customers,
    ROUND(
        100.0 * SUM(CASE WHEN total_orders > 1 THEN 1 ELSE 0 END) 
        / COUNT(*), 2
    ) AS repeat_purchase_rate_pct
FROM customer_orders
WHERE order_seq = 1
GROUP BY first_order_status;


-- ============================================================================
-- 4. CANCELLATION PATTERNS
-- ============================================================================

-- 4.1 Order distribution by status
SELECT 
    order_status,
    COUNT(*) AS total_orders,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS pct_of_orders
FROM order_dataset_clean
GROUP BY order_status
ORDER BY total_orders DESC;

-- 4.2 Cancellation rate by customer state (min. 50 orders)
SELECT 
    c.customer_state,
    COUNT(o.order_id) AS total_orders,
    SUM(CASE WHEN o.order_status = 'canceled' THEN 1 ELSE 0 END) AS canceled_orders,
    ROUND(
        100.0 * SUM(CASE WHEN o.order_status = 'canceled' THEN 1 ELSE 0 END) 
        / COUNT(o.order_id), 2
    ) AS cancel_rate_pct
FROM order_dataset_clean o
JOIN customer_dataset_clean c 
    ON o.customer_id = c.customer_id
GROUP BY c.customer_state
HAVING total_orders >= 50
ORDER BY cancel_rate_pct DESC, canceled_orders DESC;

-- 4.3 Cancellation rate by product category (min. 50 orders)
SELECT 
    p.product_category_name_english AS category,
    COUNT(DISTINCT o.order_id) AS total_orders,
    COUNT(DISTINCT CASE WHEN o.order_status = 'canceled' THEN o.order_id END) AS canceled_orders,
    ROUND(
        100.0 * COUNT(DISTINCT CASE WHEN o.order_status = 'canceled' THEN o.order_id END) 
        / COUNT(DISTINCT o.order_id), 2
    ) AS cancel_rate_pct
FROM order_items_clean oi
JOIN product_dataset_clean p 
    ON oi.product_id = p.product_id
JOIN order_dataset_clean o 
    ON oi.order_id = o.order_id
GROUP BY p.product_category_name_english
HAVING total_orders >= 50
ORDER BY cancel_rate_pct DESC, canceled_orders DESC
LIMIT 15;

-- 4.4 Monthly cancellation trend
SELECT 
    DATE_FORMAT(order_purchase_timestamp, '%Y-%m') AS order_month,
    COUNT(*) AS total_orders,
    SUM(CASE WHEN order_status = 'canceled' THEN 1 ELSE 0 END) AS canceled_orders,
    ROUND(
        100.0 * SUM(CASE WHEN order_status = 'canceled' THEN 1 ELSE 0 END) 
        / COUNT(*), 2
    ) AS cancel_rate_pct
FROM order_dataset_clean
GROUP BY order_month
ORDER BY order_month;


-- ============================================================================
-- 5. BUSINESS PRIORITIZATION (HIGH-VOLUME BOTTLENECKS)
-- ============================================================================

-- 5.1 Top priority sellers by total late order volume (min. 50 orders)
SELECT 
    s.seller_id,
    s.seller_city,
    s.seller_state,
    COUNT(DISTINCT o.order_id) AS total_orders,
    COUNT(DISTINCT CASE WHEN o.is_late = 1 THEN o.order_id END) AS late_orders,
    ROUND(
        100.0 * COUNT(DISTINCT CASE WHEN o.is_late = 1 THEN o.order_id END) 
        / COUNT(DISTINCT o.order_id), 2
    ) AS late_rate_pct,
    ROUND(AVG(DATEDIFF(o.order_delivered_carrier_date, o.order_approved_at)), 2) AS avg_handling_days
FROM order_items_clean oi
JOIN order_dataset_clean o 
    ON oi.order_id = o.order_id
JOIN seller_dataset_clean s 
    ON oi.seller_id = s.seller_id
WHERE o.order_status = 'delivered'
  AND o.is_late IS NOT NULL
GROUP BY s.seller_id, s.seller_city, s.seller_state
HAVING total_orders >= 50
ORDER BY late_orders DESC, late_rate_pct DESC
LIMIT 10;

-- 5.2 Top priority shipping routes by total late order volume (min. 100 orders)
SELECT 
    s.seller_state,
    c.customer_state,
    COUNT(DISTINCT o.order_id) AS total_orders,
    COUNT(DISTINCT CASE WHEN o.is_late = 1 THEN o.order_id END) AS late_orders,
    ROUND(
        100.0 * COUNT(DISTINCT CASE WHEN o.is_late = 1 THEN o.order_id END) 
        / COUNT(DISTINCT o.order_id), 2
    ) AS late_rate_pct
FROM order_items_clean oi
JOIN order_dataset_clean o 
    ON oi.order_id = o.order_id
JOIN seller_dataset_clean s 
    ON oi.seller_id = s.seller_id
JOIN customer_dataset_clean c 
    ON o.customer_id = c.customer_id
WHERE o.order_status = 'delivered'
  AND o.is_late IS NOT NULL
GROUP BY s.seller_state, c.customer_state
HAVING total_orders >= 100
ORDER BY late_orders DESC, late_rate_pct DESC
LIMIT 15;
