-


--ТРИГГЕР 1: заказ покупателя 

DELETE FROM customer_order WHERE comment LIKE 'ТЕСТ%';


SELECT * FROM customer_order WHERE comment LIKE 'ТЕСТ%';

--курьер вместо продавца
INSERT INTO customer_order (shop_id, employee_id, order_date, comment)
SELECT (SELECT id FROM shop LIMIT 1),
       (SELECT id FROM employee WHERE position_id = '11111111-0000-0000-0000-000000000001' LIMIT 1), 
       now(),
       'ТЕСТ_курьер';

-- продавец
INSERT INTO customer_order (shop_id, employee_id, order_date, comment)
SELECT (SELECT id FROM shop LIMIT 1),
       (SELECT id FROM employee WHERE position_id = '11111111-0000-0000-0000-000000000002' LIMIT 1),
       now(),
       'ТЕСТ_продавец';


SELECT * FROM customer_order WHERE comment LIKE 'ТЕСТ%';

DELETE FROM customer_order WHERE comment LIKE 'ТЕСТ%';


-- 1: трудовой догово

DELETE FROM employment_contract WHERE notes LIKE 'ТЕСТ%';


SELECT * FROM employment_contract WHERE notes LIKE 'ТЕСТ%';

-- продавец вместо админа
INSERT INTO employment_contract (shop_id, employee_id, position_id, admin_employee_id, start_date, end_date, salary, notes, admin_signature)
SELECT (SELECT id FROM shop LIMIT 1),
       (SELECT id FROM employee WHERE position_id = '11111111-0000-0000-0000-000000000001' LIMIT 1),
       '11111111-0000-0000-0000-000000000001',
       (SELECT id FROM employee WHERE position_id = '11111111-0000-0000-0000-000000000002' LIMIT 1), 
       CURRENT_DATE, CURRENT_DATE + 365, 40000,
       'ТЕСТ_продавец_как_админ',
       'Тестовый';

-- админ
INSERT INTO employment_contract (shop_id, employee_id, position_id, admin_employee_id, start_date, end_date, salary, notes, admin_signature)
SELECT (SELECT id FROM shop LIMIT 1),
       (SELECT id FROM employee WHERE position_id = '11111111-0000-0000-0000-000000000001' LIMIT 1),
       '11111111-0000-0000-0000-000000000001',
       (SELECT id FROM employee WHERE position_id = '11111111-0000-0000-0000-000000000003' LIMIT 1), -- настоящий админ
       CURRENT_DATE, CURRENT_DATE + 365, 40000,
       'ТЕСТ_админ_ок',
       'Тестовый';


SELECT * FROM employment_contract WHERE notes LIKE 'ТЕСТ%';

DELETE FROM employment_contract WHERE notes LIKE 'ТЕСТ%';


--  ТРИГГЕР 2: остаток на складе

DELETE FROM order_clothing oc USING customer_order co
    WHERE oc.order_id = co.id AND co.comment LIKE 'ТЕСТ%';
DELETE FROM customer_order WHERE comment LIKE 'ТЕСТ%';
DELETE FROM clothing WHERE article = 'TEST-ODEZHDA';

INSERT INTO clothing (id, article, type, color, size, kind, purchase_price, sale_price, stock_quantity, brand)
VALUES (uuid_generate_v4(), 'TEST-ODEZHDA', 'футболка', 'белый', 'M', 'мужская', 500, 1500, 50, 'Zara');


SELECT * FROM clothing WHERE article = 'TEST-ODEZHDA';

-- тестовый заказ
INSERT INTO customer_order (shop_id, employee_id, order_date, comment)
SELECT (SELECT id FROM shop LIMIT 1),
       (SELECT id FROM employee WHERE position_id = '11111111-0000-0000-0000-000000000002' LIMIT 1),
       now(), 'ТЕСТ_заказ_склад';

-- 10 шт 
INSERT INTO order_clothing (order_id, clothing_id, quantity, price)
SELECT (SELECT id FROM customer_order WHERE comment = 'ТЕСТ_заказ_склад'),
       (SELECT id FROM clothing WHERE article = 'TEST-ODEZHDA'),
       10, 1500;


SELECT * FROM clothing WHERE article = 'TEST-ODEZHDA';

-- UPDATE 
UPDATE order_clothing oc SET quantity = 20
FROM customer_order co
WHERE oc.order_id = co.id AND co.comment = 'ТЕСТ_заказ_склад'
  AND oc.clothing_id = (SELECT id FROM clothing WHERE article = 'TEST-ODEZHDA');


SELECT * FROM clothing WHERE article = 'TEST-ODEZHDA';

-- UPDATE уменьшение
UPDATE order_clothing oc SET quantity = 5
FROM customer_order co
WHERE oc.order_id = co.id AND co.comment = 'ТЕСТ_заказ_склад'
  AND oc.clothing_id = (SELECT id FROM clothing WHERE article = 'TEST-ODEZHDA');


SELECT * FROM clothing WHERE article = 'TEST-ODEZHDA';

--ломаем
UPDATE order_clothing oc SET quantity = 9999
FROM customer_order co
WHERE oc.order_id = co.id AND co.comment = 'ТЕСТ_заказ_склад'
  AND oc.clothing_id = (SELECT id FROM clothing WHERE article = 'TEST-ODEZHDA');


SELECT * FROM clothing WHERE article = 'TEST-ODEZHDA';

-- удаляем строку заказа 
DELETE FROM order_clothing oc USING customer_order co
WHERE oc.order_id = co.id AND co.comment = 'ТЕСТ_заказ_склад'
  AND oc.clothing_id = (SELECT id FROM clothing WHERE article = 'TEST-ODEZHDA');

-- финальный остаток
SELECT * FROM clothing WHERE article = 'TEST-ODEZHDA';

DELETE FROM customer_order WHERE comment LIKE 'ТЕСТ%';
DELETE FROM clothing WHERE article = 'TEST-ODEZHDA';


