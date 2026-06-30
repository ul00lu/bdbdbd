-- ПРОЦЕДУРА 1: график работы

DELETE FROM work_schedule WHERE schedule_date >= '2030-01-01';


DO $$
DECLARE
    v_contract UUID;
BEGIN
    SELECT id INTO v_contract FROM employment_contract LIMIT 1;
    CALL proc_generate_work_schedule(v_contract, '2030-01-01', '2030-01-06', '2-2', FALSE, '09:00', '18:00', FALSE, '13:00', '14:00');
END;
$$;


SELECT * FROM work_schedule WHERE schedule_date BETWEEN '2030-01-01' AND '2030-01-06' ORDER BY schedule_date;


DO $$
DECLARE
    v_contract UUID;
BEGIN
    SELECT id INTO v_contract FROM employment_contract LIMIT 1;
    CALL proc_generate_work_schedule(v_contract, '2030-02-01', '2030-02-06', '3-3', FALSE, '09:00', '18:00', FALSE, '13:00', '14:00');
END;
$$;

DELETE FROM work_schedule WHERE schedule_date >= '2030-01-01';

-- ПРОЦЕДУРА 1 : график 5-2 + праздники 
DELETE FROM work_schedule WHERE schedule_date >= '2030-01-01';


DO $$
DECLARE
    v_contract UUID;
BEGIN
    SELECT id INTO v_contract FROM employment_contract LIMIT 1;
    CALL proc_generate_work_schedule(v_contract, '2030-12-29', '2031-01-08', '5-2', TRUE, '10:00', '19:00', TRUE, '13:00', '14:00');
END;
$$;


SELECT schedule_date, to_char(schedule_date, 'Dy') AS день_недели, is_work_day, break_start, break_end
FROM work_schedule
WHERE schedule_date BETWEEN '2030-12-29' AND '2031-01-08'
ORDER BY schedule_date;

DELETE FROM work_schedule WHERE schedule_date >= '2030-01-01';

ПРОЦЕДУРА 2: изменение цен 


SELECT * FROM clothing WHERE brand = 'Mango';


CALL proc_change_brand_prices(10, 'Mango', 'десятки');


SELECT * FROM clothing WHERE brand = 'Mango';

-- несуществующий бренд
CALL proc_change_brand_prices(10, 'НесуществующийБренд', 'десятки');