

ALTER TABLE order_clothing
DISABLE TRIGGER ALL;


ALTER TABLE order_clothing
ENABLE TRIGGER ALL;



ANALYZE;


SELECT COUNT(*) FROM order_clothing;
SELECT COUNT(*) FROM receipt_clothing;
SELECT COUNT(*) FROM delivery_note_clothing;



DROP INDEX IF EXISTS idx_delivery_note_signed_year;

DROP INDEX IF EXISTS idx_receipt_with_card;

DROP INDEX IF EXISTS idx_dnc_covering;







EXPLAIN (ANALYZE, BUFFERS, VERBOSE)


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


EXPLAIN (ANALYZE, BUFFERS, VERBOSE)


WITH params AS (
    SELECT 2025 AS year
),


months AS (
    SELECT
        m AS month_num,
        CASE m
            WHEN 1  THEN 'Январь'
            WHEN 2  THEN 'Февраль'
            WHEN 3  THEN 'Март'
            WHEN 4  THEN 'Апрель'
            WHEN 5  THEN 'Май'
            WHEN 6  THEN 'Июнь'
            WHEN 7  THEN 'Июль'
            WHEN 8  THEN 'Август'
            WHEN 9  THEN 'Сентябрь'
            WHEN 10 THEN 'Октябрь'
            WHEN 11 THEN 'Ноябрь'
            WHEN 12 THEN 'Декабрь'
        END AS month_name
    FROM GENERATE_SERIES(1, 12) AS m
),

-- Продажи через доставку (оплаченные)
delivery_sales AS (
    SELECT
        EXTRACT(MONTH FROM dn.actual_delivery_at)::INT          AS month_num,
        dnc.clothing_id,
        c.brand || ' ' || c.type || ' ' || c.color || ' ' || c.size AS clothing_name,
        dnc.quantity,
        dnc.quantity * dnc.price                                AS sale_sum
    FROM delivery_note_clothing dnc
    JOIN delivery_note dn ON dn.id = dnc.delivery_note_id
    JOIN clothing      c  ON c.id  = dnc.clothing_id
    CROSS JOIN params
    WHERE dn.customer_signed = TRUE
      AND EXTRACT(YEAR FROM dn.actual_delivery_at) = params.year
),

-- Продажи через чеки
receipt_sales AS (
    SELECT
        EXTRACT(MONTH FROM r.receipt_date)::INT                 AS month_num,
        rc.clothing_id,
        c.brand || ' ' || c.type || ' ' || c.color || ' ' || c.size AS clothing_name,
        rc.quantity,
        rc.quantity * rc.price                                  AS sale_sum
    FROM receipt_clothing rc
    JOIN receipt  r ON r.id  = rc.receipt_id
    JOIN clothing c ON c.id  = rc.clothing_id
    CROSS JOIN params
    WHERE EXTRACT(YEAR FROM r.receipt_date) = params.year
),

-- Объединяем все продажи
all_sales AS (
    SELECT * FROM delivery_sales
    UNION ALL
    SELECT * FROM receipt_sales
),

-- Итого по месяцам
monthly_totals AS (
    SELECT
        month_num,
        SUM(quantity)               AS total_qty,
        SUM(sale_sum)               AS total_sum,
        COUNT(DISTINCT clothing_id) AS distinct_positions
    FROM all_sales
    GROUP BY month_num
),

-- Статистика по товару в месяце
monthly_clothing AS (
    SELECT
        month_num,
        clothing_id,
        clothing_name,
        SUM(quantity) AS qty,
        SUM(sale_sum) AS sum
    FROM all_sales
    GROUP BY month_num, clothing_id, clothing_name
),

-- Самый популярный товар (по штукам)
most_popular AS (
    SELECT DISTINCT ON (month_num)
        month_num,
        clothing_name AS popular_name,
        qty           AS popular_qty,
        sum           AS popular_sum
    FROM monthly_clothing
    ORDER BY month_num, qty DESC
),

-- Самый прибыльный товар (по сумме)
most_profitable AS (
    SELECT DISTINCT ON (month_num)
        month_num,
        clothing_name AS profitable_name,
        qty           AS profitable_qty,
        sum           AS profitable_sum
    FROM monthly_clothing
    ORDER BY month_num, sum DESC
)

SELECT
    mo.month_name                           AS "Месяц",
    mo.month_num                            AS "Номер месяца",
    COALESCE(mt.total_qty, 0)               AS "Количество проданных товаров",
    COALESCE(mt.total_sum, 0)               AS "Сумма продаж",
    COALESCE(mp.popular_name,     '-')      AS "Самый популярный товар",
    COALESCE(mp.popular_qty,       0)       AS "Кол-во самого популярного",
    COALESCE(mp.popular_sum,       0)       AS "Сумма самого популярного",
    COALESCE(mpr.profitable_name, '-')      AS "Самый прибыльный товар",
    COALESCE(mpr.profitable_qty,   0)       AS "Кол-во самого прибыльного",
    COALESCE(mpr.profitable_sum,   0)       AS "Сумма самого прибыльного",
    COALESCE(mt.distinct_positions, 0)      AS "Разных позиций продано"
FROM months mo
LEFT JOIN monthly_totals  mt  ON mt.month_num  = mo.month_num
LEFT JOIN most_popular    mp  ON mp.month_num  = mo.month_num
LEFT JOIN most_profitable mpr ON mpr.month_num = mo.month_num
ORDER BY mo.month_num;








-- составной индекс

CREATE INDEX idx_delivery_note_signed_year
ON delivery_note
(
    customer_signed,
    (EXTRACT(YEAR FROM actual_delivery_at))
);




-- частичный индекс

CREATE INDEX idx_receipt_with_card
ON receipt(discount_card_id)
WHERE discount_card_id IS NOT NULL;




-- покрывающий индекс

CREATE INDEX idx_dnc_covering
ON delivery_note_clothing(delivery_note_id)
INCLUDE
(
    clothing_id,
    quantity,
    price
);






SELECT
    indexname,
    tablename
FROM pg_indexes
WHERE indexname LIKE 'idx_%';








EXPLAIN (ANALYZE, BUFFERS, VERBOSE)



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


EXPLAIN (ANALYZE, BUFFERS, VERBOSE)




WITH params AS (
    SELECT 2025 AS year
),

-- Генерируем все 12 месяцев
months AS (
    SELECT
        m AS month_num,
        CASE m
            WHEN 1  THEN 'Январь'
            WHEN 2  THEN 'Февраль'
            WHEN 3  THEN 'Март'
            WHEN 4  THEN 'Апрель'
            WHEN 5  THEN 'Май'
            WHEN 6  THEN 'Июнь'
            WHEN 7  THEN 'Июль'
            WHEN 8  THEN 'Август'
            WHEN 9  THEN 'Сентябрь'
            WHEN 10 THEN 'Октябрь'
            WHEN 11 THEN 'Ноябрь'
            WHEN 12 THEN 'Декабрь'
        END AS month_name
    FROM GENERATE_SERIES(1, 12) AS m
),

-- Продажи через доставку (оплаченные)
delivery_sales AS (
    SELECT
        EXTRACT(MONTH FROM dn.actual_delivery_at)::INT          AS month_num,
        dnc.clothing_id,
        c.brand || ' ' || c.type || ' ' || c.color || ' ' || c.size AS clothing_name,
        dnc.quantity,
        dnc.quantity * dnc.price                                AS sale_sum
    FROM delivery_note_clothing dnc
    JOIN delivery_note dn ON dn.id = dnc.delivery_note_id
    JOIN clothing      c  ON c.id  = dnc.clothing_id
    CROSS JOIN params
    WHERE dn.customer_signed = TRUE
      AND EXTRACT(YEAR FROM dn.actual_delivery_at) = params.year
),

-- Продажи через чеки
receipt_sales AS (
    SELECT
        EXTRACT(MONTH FROM r.receipt_date)::INT                 AS month_num,
        rc.clothing_id,
        c.brand || ' ' || c.type || ' ' || c.color || ' ' || c.size AS clothing_name,
        rc.quantity,
        rc.quantity * rc.price                                  AS sale_sum
    FROM receipt_clothing rc
    JOIN receipt  r ON r.id  = rc.receipt_id
    JOIN clothing c ON c.id  = rc.clothing_id
    CROSS JOIN params
    WHERE EXTRACT(YEAR FROM r.receipt_date) = params.year
),

-- Объединяем все продажи
all_sales AS (
    SELECT * FROM delivery_sales
    UNION ALL
    SELECT * FROM receipt_sales
),

-- Итого по месяцам
monthly_totals AS (
    SELECT
        month_num,
        SUM(quantity)               AS total_qty,
        SUM(sale_sum)               AS total_sum,
        COUNT(DISTINCT clothing_id) AS distinct_positions
    FROM all_sales
    GROUP BY month_num
),

-- Статистика по товару в месяце
monthly_clothing AS (
    SELECT
        month_num,
        clothing_id,
        clothing_name,
        SUM(quantity) AS qty,
        SUM(sale_sum) AS sum
    FROM all_sales
    GROUP BY month_num, clothing_id, clothing_name
),

-- Самый популярный товар (по штукам)
most_popular AS (
    SELECT DISTINCT ON (month_num)
        month_num,
        clothing_name AS popular_name,
        qty           AS popular_qty,
        sum           AS popular_sum
    FROM monthly_clothing
    ORDER BY month_num, qty DESC
),

-- Самый прибыльный товар (по сумме)
most_profitable AS (
    SELECT DISTINCT ON (month_num)
        month_num,
        clothing_name AS profitable_name,
        qty           AS profitable_qty,
        sum           AS profitable_sum
    FROM monthly_clothing
    ORDER BY month_num, sum DESC
)

SELECT
    mo.month_name                           AS "Месяц",
    mo.month_num                            AS "Номер месяца",
    COALESCE(mt.total_qty, 0)               AS "Количество проданных товаров",
    COALESCE(mt.total_sum, 0)               AS "Сумма продаж",
    COALESCE(mp.popular_name,     '-')      AS "Самый популярный товар",
    COALESCE(mp.popular_qty,       0)       AS "Кол-во самого популярного",
    COALESCE(mp.popular_sum,       0)       AS "Сумма самого популярного",
    COALESCE(mpr.profitable_name, '-')      AS "Самый прибыльный товар",
    COALESCE(mpr.profitable_qty,   0)       AS "Кол-во самого прибыльного",
    COALESCE(mpr.profitable_sum,   0)       AS "Сумма самого прибыльного",
    COALESCE(mt.distinct_positions, 0)      AS "Разных позиций продано"
FROM months mo
LEFT JOIN monthly_totals  mt  ON mt.month_num  = mo.month_num
LEFT JOIN most_popular    mp  ON mp.month_num  = mo.month_num
LEFT JOIN most_profitable mpr ON mpr.month_num = mo.month_num
ORDER BY mo.month_num;