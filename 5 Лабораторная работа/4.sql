-- Запрос 4: Статистика продаж за год по месяцам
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
