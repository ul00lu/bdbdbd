
WITH


orders_with_customer AS (
    SELECT
        co.id                                                                           AS order_id,
        co.order_date                                                                   AS event_date,
        co.discount_card_id,
        co.employee_id,
        dn.id                                                                           AS note_id,
        dn.customer_signed,
        dn.actual_delivery_at,
        COALESCE(dc.full_name,  dn.customer_full_name)                                  AS customer_name,
        COALESCE(dc.phone,      dn.customer_phone)                                      AS customer_phone,
        dc.email                                                                        AS customer_email,
        COALESCE(co.discount_card_id::TEXT, dn.customer_phone)                          AS customer_key,
        'order'                                                                         AS source
    FROM customer_order co
    JOIN delivery_note   dn ON dn.order_id = co.id
    LEFT JOIN discount_card dc ON dc.id = co.discount_card_id
),


receipts_with_customer AS (
    SELECT
        r.id                        AS order_id,
        r.receipt_date              AS event_date,
        r.discount_card_id,
        r.employee_id,
        NULL::UUID                  AS note_id,
        TRUE                        AS customer_signed,
        r.receipt_date              AS actual_delivery_at,
        dc.full_name                AS customer_name,
        dc.phone                    AS customer_phone,
        dc.email                    AS customer_email,
        r.discount_card_id::TEXT    AS customer_key,
        'receipt'                   AS source
    FROM receipt r
    JOIN discount_card dc ON dc.id = r.discount_card_id
    WHERE r.discount_card_id IS NOT NULL
),

all_events AS (
    SELECT * FROM orders_with_customer
    UNION ALL
    SELECT * FROM receipts_with_customer
),


first_events AS (
    SELECT DISTINCT ON (customer_key)
        customer_key,
        order_id,
        event_date,
        discount_card_id,
        employee_id,
        note_id,
        customer_signed,
        actual_delivery_at,
        customer_name,
        customer_phone,
        customer_email,
        source
    FROM all_events
    ORDER BY customer_key, event_date ASC
),


first_event_clothing AS (
    SELECT
        fe.customer_key,
        CASE fe.source
            WHEN 'order'   THEN SUM(oc.quantity)
            WHEN 'receipt' THEN SUM(rc.quantity)
        END AS total_qty,
        CASE fe.source
            WHEN 'order'   THEN SUM(oc.quantity * oc.price)
            WHEN 'receipt' THEN SUM(rc.quantity * rc.price)
        END AS total_sum,
        COUNT(DISTINCT c.brand) AS brand_count
    FROM first_events fe
    LEFT JOIN order_clothing   oc ON oc.order_id   = fe.order_id AND fe.source = 'order'
    LEFT JOIN receipt_clothing rc ON rc.receipt_id  = fe.order_id AND fe.source = 'receipt'
    LEFT JOIN clothing c ON c.id = COALESCE(oc.clothing_id, rc.clothing_id)
    GROUP BY fe.customer_key, fe.source
)

SELECT
    fe.customer_name                                                        AS "Покупатель",
    fe.customer_phone                                                       AS "Телефон",
    fe.customer_email                                                       AS "Email",
    fe.event_date                                                           AS "Дата обращения",
    COALESCE(fec.total_qty, 0)                                              AS "Количество закупленного товара",
    COALESCE(fec.total_sum, 0)                                              AS "Стоимость закупленного товара",
    COALESCE(fec.brand_count, 0)                                            AS "Количество различных брендов",
    CASE WHEN fe.customer_signed THEN 'Да' ELSE 'Нет' END                  AS "Оплачен полностью",
    fe.actual_delivery_at                                                   AS "Дата оплаты",
    e.last_name || ' ' || e.first_name || ' ' || e.middle_name             AS "ФИО сотрудника",
    EXTRACT(DAY FROM NOW() - fe.event_date)::INT                           AS "Дней с момента оформления"
FROM first_events fe
LEFT JOIN first_event_clothing fec ON fec.customer_key = fe.customer_key
LEFT JOIN employee e ON e.id = fe.employee_id
ORDER BY fe.event_date ASC;
