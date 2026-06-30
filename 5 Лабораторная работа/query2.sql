-- Запрос 2: Покупатели превысившие среднее количество заказов
WITH

-- Заказы с доставкой
orders_with_customer AS (
    SELECT
        co.id                                                                           AS order_id,
        co.order_date                                                                   AS event_date,
        co.discount_card_id,
        dn.id                                                                           AS note_id,
        dn.customer_signed,
        COALESCE(dc.full_name,  dn.customer_full_name)                                  AS customer_name,
        COALESCE(dc.phone,      dn.customer_phone)                                      AS customer_phone,
        dc.email                                                                        AS customer_email,
        COALESCE(co.discount_card_id::TEXT, dn.customer_phone)                          AS customer_key
    FROM customer_order co
    JOIN delivery_note   dn ON dn.order_id = co.id
    LEFT JOIN discount_card dc ON dc.id = co.discount_card_id
),

-- Чеки для покупателей с дисконтной картой
receipts_with_customer AS (
    SELECT
        r.id                        AS receipt_id,
        r.receipt_date              AS event_date,
        r.discount_card_id::TEXT    AS customer_key,
        dc.full_name                AS customer_name,
        dc.phone                    AS customer_phone,
        dc.email                    AS customer_email
    FROM receipt r
    JOIN discount_card dc ON dc.id = r.discount_card_id
    WHERE r.discount_card_id IS NOT NULL
),

-- Статистика по каждому покупателю
customer_stats AS (
    SELECT
        owc.customer_key,
        owc.customer_name,
        owc.customer_phone,
        owc.customer_email,
        COUNT(DISTINCT owc.order_id)                                                    AS delivery_orders,
        COUNT(DISTINCT rwc.receipt_id)                                                  AS receipt_orders,
        COUNT(DISTINCT owc.order_id) + COUNT(DISTINCT rwc.receipt_id)                  AS total_orders,
        COUNT(DISTINCT owc.order_id) FILTER (WHERE owc.customer_signed = TRUE)         AS paid_delivery_orders,
        MAX(GREATEST(owc.event_date, COALESCE(rwc.event_date, '1900-01-01')))          AS last_order_date
    FROM orders_with_customer owc
    LEFT JOIN receipts_with_customer rwc ON rwc.customer_key = owc.customer_key
    GROUP BY owc.customer_key, owc.customer_name, owc.customer_phone, owc.customer_email
),

-- Сумма оплаченных заказов с доставкой
paid_delivery_sums AS (
    SELECT
        owc.customer_key,
        SUM(dnc.quantity * dnc.price) AS paid_delivery_sum
    FROM orders_with_customer owc
    JOIN delivery_note_clothing dnc ON dnc.delivery_note_id = owc.note_id
    WHERE owc.customer_signed = TRUE
    GROUP BY owc.customer_key
),

-- Сумма чеков
receipt_sums AS (
    SELECT
        rwc.customer_key,
        SUM(rc.quantity * rc.price) AS receipt_sum
    FROM receipts_with_customer rwc
    JOIN receipt_clothing rc ON rc.receipt_id = rwc.receipt_id
    GROUP BY rwc.customer_key
),

-- Среднее количество заказов по всем покупателям
avg_orders AS (
    SELECT AVG(total_orders) AS avg_count
    FROM customer_stats
)

SELECT
    cs.customer_name                                                            AS "Покупатель",
    cs.customer_phone                                                           AS "Телефон",
    cs.customer_email                                                           AS "Email",
    cs.total_orders                                                             AS "Количество заказов",
    ROUND((cs.total_orders - ao.avg_count) / ao.avg_count * 100, 2)            AS "Превышение над средним %",
    cs.paid_delivery_orders + CASE WHEN rs.receipt_sum IS NOT NULL THEN 1 ELSE 0 END AS "Оплаченных заказов",
    COALESCE(pds.paid_delivery_sum, 0) + COALESCE(rs.receipt_sum, 0)           AS "Общая сумма оплаченных",
    cs.last_order_date                                                          AS "Дата последнего заказа"
FROM customer_stats cs
CROSS JOIN avg_orders ao
LEFT JOIN paid_delivery_sums pds ON pds.customer_key = cs.customer_key
LEFT JOIN receipt_sums       rs  ON rs.customer_key  = cs.customer_key
WHERE cs.total_orders > ao.avg_count
ORDER BY cs.total_orders DESC;
