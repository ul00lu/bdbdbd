-- Запрос 3: Товары с максимальным спросом 
WITH

order_stats AS (
    SELECT
        oc.clothing_id,
        COUNT(DISTINCT oc.order_id)  AS orders_count,
        SUM(oc.quantity)             AS ordered_qty
    FROM order_clothing oc
    GROUP BY oc.clothing_id
),

receipt_stats AS (
    SELECT
        rc.clothing_id,
        COUNT(DISTINCT rc.receipt_id) AS receipts_count,
        SUM(rc.quantity)              AS receipts_qty
    FROM receipt_clothing rc
    GROUP BY rc.clothing_id
),

paid_delivery_stats AS (
    SELECT
        dnc.clothing_id,
        SUM(dnc.quantity) AS paid_delivery_qty
    FROM delivery_note_clothing dnc
    JOIN delivery_note dn ON dn.id = dnc.delivery_note_id
    WHERE dn.customer_signed = TRUE
    GROUP BY dnc.clothing_id
),

not_picked_stats AS (
    SELECT
        oc.clothing_id,
        SUM(oc.quantity) AS not_picked_qty
    FROM order_clothing oc
    WHERE NOT EXISTS (
        SELECT 1
        FROM delivery_note_clothing dnc
        JOIN delivery_note dn ON dn.id = dnc.delivery_note_id
        WHERE dnc.clothing_id = oc.clothing_id
          AND dn.order_id = oc.order_id
    )
    GROUP BY oc.clothing_id
),

all_clothing AS (
    SELECT
        c.article,
        c.brand || ' ' || c.type || ' ' || c.color || ' ' || c.size AS clothing_name,
        c.brand,
        c.stock_quantity,
        COALESCE(os.orders_count,   0)                                     AS online_orders,
        COALESCE(rs.receipts_count, 0)                                     AS offline_orders,
        COALESCE(os.orders_count, 0) + COALESCE(rs.receipts_count, 0)     AS total_orders,
        COALESCE(os.ordered_qty,  0) + COALESCE(rs.receipts_qty,   0)     AS total_qty,
        COALESCE(pds.paid_delivery_qty, 0) + COALESCE(rs.receipts_qty, 0) AS sold_qty,
        COALESCE(nps.not_picked_qty, 0)                                    AS not_picked_qty
    FROM clothing c
    LEFT JOIN order_stats         os  ON os.clothing_id  = c.id
    LEFT JOIN receipt_stats       rs  ON rs.clothing_id  = c.id
    LEFT JOIN paid_delivery_stats pds ON pds.clothing_id = c.id
    LEFT JOIN not_picked_stats    nps ON nps.clothing_id = c.id
)

-- ТОП 5 ОНЛАЙН
SELECT * FROM (
    SELECT
        'ТОП 5 ОНЛАЙН'  AS "Категория",
        article          AS "Артикул",
        clothing_name    AS "Наименование товара",
        brand            AS "Фирма-производитель",
        stock_quantity   AS "Количество на складе",
        online_orders    AS "Количество заказов",
        total_qty        AS "Суммарное количество в заказах",
        sold_qty         AS "Суммарное количество проданного",
        not_picked_qty   AS "Суммарное количество не выкупленного"
    FROM all_clothing
    ORDER BY online_orders DESC
    LIMIT 5
) t1

UNION ALL

-- ТОП 5 ОФЛАЙН
SELECT * FROM (
    SELECT
        'ТОП 5 ОФЛАЙН',
        article,
        clothing_name,
        brand,
        stock_quantity,
        offline_orders,
        total_qty,
        sold_qty,
        not_picked_qty
    FROM all_clothing
    ORDER BY offline_orders DESC
    LIMIT 5
) t2

UNION ALL

-- ТОП 5 В ЦЕЛОМ
SELECT * FROM (
    SELECT
        'ТОП 5 В ЦЕЛОМ',
        article,
        clothing_name,
        brand,
        stock_quantity,
        total_orders,
        total_qty,
        sold_qty,
        not_picked_qty
    FROM all_clothing
    ORDER BY total_orders DESC
    LIMIT 5
) t3;
