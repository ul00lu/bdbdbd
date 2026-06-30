
CREATE OR REPLACE PROCEDURE proc_generate_work_schedule(
    p_contract_id        UUID,
    p_date_from          DATE,
    p_date_to            DATE,
    p_schedule_type      VARCHAR,
    p_consider_holidays  BOOLEAN,
    p_work_start         TIME,
    p_work_end           TIME,
    p_has_lunch_break    BOOLEAN,
    p_break_start        TIME,
    p_break_end          TIME
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_employee_id   UUID;
    v_cur_date      DATE;
    v_day_offset    INT;
    v_is_work_day   BOOLEAN;
    v_break_start   TIME;
    v_break_end     TIME;
    v_count         INT := 0;
BEGIN
    IF p_schedule_type NOT IN ('2-2', '5-2') THEN
        RAISE EXCEPTION 'Неизвестный тип графика "%": ожидается "2-2" или "5-2"', p_schedule_type;
    END IF;
 
    IF p_date_to < p_date_from THEN
        RAISE EXCEPTION 'Дата конца периода (%) раньше даты начала (%)', p_date_to, p_date_from;
    END IF;
 
    SELECT employee_id INTO v_employee_id
    FROM employment_contract
    WHERE id = p_contract_id;
 
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Трудовой договор с id=% не найден', p_contract_id;
    END IF;
 
    IF p_has_lunch_break THEN
        v_break_start := p_break_start;
        v_break_end   := p_break_end;
    ELSE
      
        v_break_start := p_work_start;
        v_break_end   := p_work_start;
    END IF;
 
    v_cur_date := p_date_from;
    WHILE v_cur_date <= p_date_to LOOP
 
        IF p_schedule_type = '5-2' THEN
           
            v_is_work_day := EXTRACT(ISODOW FROM v_cur_date) BETWEEN 1 AND 5;
        ELSE 
            v_day_offset  := (v_cur_date - p_date_from) % 4;
            v_is_work_day := v_day_offset IN (0, 1);
        END IF;
 
        IF p_consider_holidays
           AND TO_CHAR(v_cur_date, 'MM-DD') IN ('01-01', '01-07', '05-01', '05-09') THEN
            v_is_work_day := FALSE;
        END IF;
 
        INSERT INTO work_schedule (
            employee_id, contract_id, schedule_date, is_work_day,
            work_start, work_end, break_start, break_end
        ) VALUES (
            v_employee_id, p_contract_id, v_cur_date, v_is_work_day,
            p_work_start, p_work_end, v_break_start, v_break_end
        );
 
        v_count    := v_count + 1;
        v_cur_date := v_cur_date + 1;
    END LOOP;
 
    RAISE NOTICE 'Сформирован график на % дней для сотрудника %', v_count, v_employee_id;
END;
$$;
 
 

CREATE OR REPLACE PROCEDURE proc_change_brand_prices(
    p_percent  NUMERIC,
    p_brand    VARCHAR,
    p_round_to VARCHAR
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_round_base    NUMERIC;
    v_count         INT;
    v_min_new_price NUMERIC;
BEGIN
    IF p_round_to NOT IN ('единицы', 'десятки', 'сотни') THEN
        RAISE EXCEPTION 'Неизвестный режим округления "%": ожидается "единицы", "десятки" или "сотни"', p_round_to;
    END IF;
 
    v_round_base := CASE p_round_to
        WHEN 'единицы' THEN 1
        WHEN 'десятки' THEN 10
        WHEN 'сотни'   THEN 100
    END;
 
    IF NOT EXISTS (SELECT 1 FROM clothing WHERE brand = p_brand) THEN
        RAISE EXCEPTION 'Товары бренда "%" не найдены', p_brand;
    END IF;
 
   
    SELECT MIN(ROUND(sale_price * (1 + p_percent / 100) / v_round_base) * v_round_base)
    INTO v_min_new_price
    FROM clothing
    WHERE brand = p_brand;
 
    IF v_min_new_price < 0 THEN
        RAISE EXCEPTION
            'При проценте изменения = % у товаров бренда "%" цена станет отрицательной',
            p_percent, p_brand;
    END IF;
 
    UPDATE clothing
    SET sale_price = ROUND(sale_price * (1 + p_percent / 100) / v_round_base) * v_round_base,
        updated_at = now()
    WHERE brand = p_brand;
 
    GET DIAGNOSTICS v_count = ROW_COUNT;
 
    RAISE NOTICE 'Изменена цена у % товаров бренда "%"', v_count, p_brand;
END;
$$;
