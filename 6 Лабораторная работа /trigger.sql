
--1
CREATE OR REPLACE FUNCTION trg_check_employee_role()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_employee_id   UUID;
    v_required_role VARCHAR(50);
    v_actual_role   VARCHAR(50);
BEGIN
    IF TG_TABLE_NAME = 'customer_order' THEN
        v_employee_id   := NEW.employee_id;
        v_required_role := 'продавец-консультант';
    ELSIF TG_TABLE_NAME = 'employment_contract' THEN
        v_employee_id   := NEW.admin_employee_id;
        v_required_role := 'администратор';
    ELSE
        RAISE EXCEPTION 'Триггер trg_check_employee_role не настроен для таблицы %', TG_TABLE_NAME;
    END IF;
 
    SELECT p.name INTO v_actual_role
    FROM employee e
    JOIN position p ON p.id = e.position_id
    WHERE e.id = v_employee_id;
 
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Сотрудник с id=% не найден', v_employee_id;
    END IF;
 
    IF v_actual_role <> v_required_role THEN
        RAISE EXCEPTION
            'Некорректная роль сотрудника (id=%): требуется "%", а у него "%"',
            v_employee_id, v_required_role, v_actual_role;
    END IF;
 
    RETURN NEW;
END;
$$;
 
CREATE TRIGGER trg_order_employee_role
    BEFORE INSERT OR UPDATE OF employee_id ON customer_order
    FOR EACH ROW
    EXECUTE FUNCTION trg_check_employee_role();
 
CREATE TRIGGER trg_contract_admin_role
    BEFORE INSERT OR UPDATE OF admin_employee_id ON employment_contract
    FOR EACH ROW
    EXECUTE FUNCTION trg_check_employee_role();
 
 

-- 2
CREATE OR REPLACE FUNCTION trg_order_clothing_stock()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_available NUMERIC;
BEGIN
    IF TG_OP = 'DELETE' THEN
        UPDATE clothing
        SET stock_quantity = stock_quantity + OLD.quantity,
            updated_at     = now()
        WHERE id = OLD.clothing_id;
        RETURN OLD;
    END IF;
 

    IF TG_OP = 'INSERT' THEN
        SELECT stock_quantity INTO v_available
        FROM clothing WHERE id = NEW.clothing_id
        FOR UPDATE;
 
        IF NOT FOUND THEN
            RAISE EXCEPTION 'Товар с id=% не найден', NEW.clothing_id;
        END IF;
 
        IF v_available < NEW.quantity THEN
            RAISE EXCEPTION
                'Недостаточно товара на складе (clothing_id=%): доступно %, требуется %',
                NEW.clothing_id, v_available, NEW.quantity;
        END IF;
 
        UPDATE clothing
        SET stock_quantity = stock_quantity - NEW.quantity,
            updated_at     = now()
        WHERE id = NEW.clothing_id;
 
        RETURN NEW;
    END IF;
 
  
    IF TG_OP = 'UPDATE' THEN
        IF NEW.clothing_id <> OLD.clothing_id THEN
            UPDATE clothing
            SET stock_quantity = stock_quantity + OLD.quantity,
                updated_at     = now()
            WHERE id = OLD.clothing_id;
 
            SELECT stock_quantity INTO v_available
            FROM clothing WHERE id = NEW.clothing_id
            FOR UPDATE;
 
            IF NOT FOUND THEN
                RAISE EXCEPTION 'Товар с id=% не найден', NEW.clothing_id;
            END IF;
 
            IF v_available < NEW.quantity THEN
                RAISE EXCEPTION
                    'Недостаточно товара на складе (clothing_id=%): доступно %, требуется %',
                    NEW.clothing_id, v_available, NEW.quantity;
            END IF;
 
            UPDATE clothing
            SET stock_quantity = stock_quantity - NEW.quantity,
                updated_at     = now()
            WHERE id = NEW.clothing_id;
        ELSE
    
            IF NEW.quantity > OLD.quantity THEN
                SELECT stock_quantity INTO v_available
                FROM clothing WHERE id = NEW.clothing_id
                FOR UPDATE;
 
                IF v_available < (NEW.quantity - OLD.quantity) THEN
                    RAISE EXCEPTION
                        'Недостаточно товара на складе (clothing_id=%): доступно %, требуется дополнительно %',
                        NEW.clothing_id, v_available, (NEW.quantity - OLD.quantity);
                END IF;
            END IF;
 
            UPDATE clothing
            SET stock_quantity = stock_quantity - (NEW.quantity - OLD.quantity),
                updated_at     = now()
            WHERE id = NEW.clothing_id;
        END IF;
 
        RETURN NEW;
    END IF;
 
    RETURN NULL;
END;
$$;
 
CREATE TRIGGER trg_order_clothing_stock_change
    BEFORE INSERT OR UPDATE OR DELETE ON order_clothing
    FOR EACH ROW
    EXECUTE FUNCTION trg_order_clothing_stock();


