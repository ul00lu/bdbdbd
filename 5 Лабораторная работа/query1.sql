-- Запрос 1: Информация об обслуживании клиентов
WITH 

-- Заказы с доставкой
orders_with_customer AS (
    SELECT
        co.id                                                                           AS order_id,
        co.discount_card_id,
        co.order_date,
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

-- Все товары в заказах
order_totals AS (
    SELECT
        owc.customer_key,
        SUM(oc.quantity)            AS total_qty,
        SUM(oc.quantity * oc.price) AS total_sum
    FROM orders_with_customer owc
    JOIN order_clothing oc ON oc.order_id = owc.order_id
    GROUP BY owc.customer_key
),

-- Оплаченные заказы (customer_signed = TRUE)
paid_totals AS (
    SELECT
        owc.customer_key,
        COUNT(DISTINCT owc.order_id)    AS paid_orders_count,
        SUM(dnc.quantity * dnc.price)   AS paid_sum
    FROM orders_with_customer owc
    JOIN delivery_note_clothing dnc ON dnc.delivery_note_id = owc.note_id
    WHERE owc.customer_signed = TRUE
    GROUP BY owc.customer_key
),

-- Покупки в магазине через чек (только для покупателей с дисконтной картой)
receipt_totals AS (
    SELECT
        r.discount_card_id::TEXT        AS customer_key,
        COUNT(DISTINCT r.id)            AS receipt_count,
        SUM(rc.quantity * rc.price)     AS receipt_sum
    FROM receipt r
    JOIN receipt_clothing rc ON rc.receipt_id = r.id
    WHERE r.discount_card_id IS NOT NULL
    GROUP BY r.discount_card_id
),

-- Неоплаченные заказы
unpaid_totals AS (
    SELECT
        owc.customer_key,
        SUM(oc.quantity)            AS unpaid_qty,
        SUM(oc.quantity * oc.price) AS unpaid_sum
    FROM orders_with_customer owc
    JOIN order_clothing oc ON oc.order_id = owc.order_id
    WHERE owc.customer_signed = FALSE
    GROUP BY owc.customer_key
),

-- Не выкупленные товары
not_picked_totals AS (
    SELECT
        owc.customer_key,
        SUM(oc.quantity)            AS not_picked_qty,
        SUM(oc.quantity * oc.price) AS not_picked_sum
    FROM orders_with_customer owc
    JOIN order_clothing oc ON oc.order_id = owc.order_id
    WHERE NOT EXISTS (
        SELECT 1
        FROM delivery_note_clothing dnc
        WHERE dnc.delivery_note_id = owc.note_id
          AND dnc.clothing_id = oc.clothing_id
    )
    GROUP BY owc.customer_key
)

SELECT
    owc.customer_name                                                   AS "Покупатель",
    owc.customer_phone                                                  AS "Телефон",
    owc.customer_email                                                  AS "Email",
    COUNT(DISTINCT owc.order_id)
        + COALESCE(rt.receipt_count, 0)                                 AS "Всего обращений (заказы + чеки)",
    COUNT(DISTINCT owc.order_id)                                        AS "Заказов с доставкой",
    COALESCE(rt.receipt_count, 0)                                       AS "Покупок в магазине",
    COALESCE(ot.total_qty,  0)                                          AS "Кол-во товаров в заказах",
    COALESCE(ot.total_sum,  0)                                          AS "Сумма товаров в заказах",
    COALESCE(pt.paid_orders_count, 0)                                   AS "Оплаченных заказов",
    COALESCE(pt.paid_sum,   0)
        + COALESCE(rt.receipt_sum, 0)                                   AS "Доход от покупателя",
    COALESCE(upt.unpaid_qty,  0)                                        AS "Кол-во товаров в неоплаченных",
    COALESCE(upt.unpaid_sum,  0)                                        AS "Сумма товаров в неоплаченных",
    COALESCE(npt.not_picked_qty, 0)                                     AS "Кол-во не выкупленных товаров",
    COALESCE(npt.not_picked_sum, 0)                                     AS "Сумма не выкупленных товаров"
FROM orders_with_customer owc
LEFT JOIN order_totals      ot  ON ot.customer_key  = owc.customer_key
LEFT JOIN paid_totals       pt  ON pt.customer_key  = owc.customer_key
LEFT JOIN receipt_totals    rt  ON rt.customer_key  = owc.customer_key
LEFT JOIN unpaid_totals     upt ON upt.customer_key = owc.customer_key
LEFT JOIN not_picked_totals npt ON npt.customer_key = owc.customer_key
GROUP BY
    owc.customer_key,
    owc.customer_name,
    owc.customer_phone,
    owc.customer_email,
    ot.total_qty,
    ot.total_sum,
    pt.paid_orders_count,
    pt.paid_sum,
    rt.receipt_count,
    rt.receipt_sum,
    upt.unpaid_qty,
    upt.unpaid_sum,
    npt.not_picked_qty,
    npt.not_picked_sum
ORDER BY COUNT(DISTINCT owc.order_id) + COALESCE(rt.receipt_count, 0) DESC;
