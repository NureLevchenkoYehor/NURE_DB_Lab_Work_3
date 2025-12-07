-- CLEANUP


DROP SCHEMA IF EXISTS public CASCADE;
CREATE SCHEMA public;


-- DOMAIN TABLES


CREATE TABLE categories (
    category_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    deleted_at TIMESTAMPTZ DEFAULT NULL
);

CREATE TABLE products (
    product_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    "name" VARCHAR(100) NOT NULL,
    price NUMERIC(10, 2) NOT NULL CHECK (price > 0),
    category_id BIGINT NOT NULL,
    
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    deleted_at TIMESTAMPTZ DEFAULT NULL,
    
    CONSTRAINT fk_product_category 
        FOREIGN KEY (category_id) 
        REFERENCES categories(category_id) 
        ON DELETE RESTRICT
);

CREATE TABLE customers (
    customer_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    email VARCHAR(100) NOT NULL UNIQUE,
    "address" VARCHAR(255) NOT NULL,
    
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    deleted_at TIMESTAMPTZ DEFAULT NULL
);

CREATE TABLE orders (
    order_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    customer_id BIGINT NOT NULL,
    order_date DATE DEFAULT CURRENT_DATE NOT NULL,
    total_amount NUMERIC(12, 2) DEFAULT 0.00 NOT NULL,
    
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    deleted_at TIMESTAMPTZ DEFAULT NULL,
    
    CONSTRAINT fk_order_customer 
        FOREIGN KEY (customer_id) 
        REFERENCES customers(customer_id) 
        ON DELETE RESTRICT
);

CREATE TABLE order_details (
    order_id BIGINT NOT NULL,
    product_id BIGINT NOT NULL,
    quantity INT NOT NULL CHECK (quantity > 0),
    price_at_purchase NUMERIC(10, 2) NOT NULL,
    
    PRIMARY KEY (order_id, product_id),
    
    CONSTRAINT fk_detail_order 
        FOREIGN KEY (order_id) 
        REFERENCES orders(order_id) 
        ON DELETE CASCADE,
        
    CONSTRAINT fk_detail_product 
        FOREIGN KEY (product_id) 
        REFERENCES products(product_id) 
        ON DELETE RESTRICT
);


-- INDEXES


-- FK Indexes
CREATE INDEX idx_product_category_id ON products(category_id);
CREATE INDEX idx_order_customer_id ON orders(customer_id);
CREATE INDEX idx_order_detail_product_id ON order_details(product_id);

-- Soft Delete Indexes (some works as partial)
CREATE INDEX idx_category_active ON categories(category_id) WHERE deleted_at IS NULL;
CREATE INDEX idx_product_active ON products(product_id) WHERE deleted_at IS NULL;
CREATE INDEX idx_customer_active ON customers(customer_id) WHERE deleted_at IS NULL;
CREATE INDEX idx_order_active ON orders(order_id) WHERE deleted_at IS NULL;


-- UTILITY TRIGGERS


CREATE OR REPLACE FUNCTION fn_trg_update_timestamp()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;


CREATE TRIGGER trg_category_timestamp BEFORE UPDATE ON categories FOR EACH ROW EXECUTE FUNCTION fn_trg_update_timestamp();
CREATE TRIGGER trg_product_timestamp BEFORE UPDATE ON products FOR EACH ROW EXECUTE FUNCTION fn_trg_update_timestamp();
CREATE TRIGGER trg_customer_timestamp BEFORE UPDATE ON customers FOR EACH ROW EXECUTE FUNCTION fn_trg_update_timestamp();
CREATE TRIGGER trg_order_timestamp BEFORE UPDATE ON orders FOR EACH ROW EXECUTE FUNCTION fn_trg_update_timestamp();


CREATE OR REPLACE FUNCTION fn_trg_protect_soft_deleted()
RETURNS TRIGGER AS $$
BEGIN
    IF (OLD.deleted_at IS NOT NULL AND NEW.deleted_at IS NOT NULL) THEN
       RAISE EXCEPTION 'Неможливо змінити видалений запис (ID: %). Спочатку відновіть його.', OLD.id;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;


CREATE TRIGGER trg_category_protect BEFORE UPDATE ON categories FOR EACH ROW EXECUTE FUNCTION fn_trg_protect_soft_deleted();
CREATE TRIGGER trg_product_protect BEFORE UPDATE ON products FOR EACH ROW EXECUTE FUNCTION fn_trg_protect_soft_deleted();
CREATE TRIGGER trg_customer_protect BEFORE UPDATE ON customers FOR EACH ROW EXECUTE FUNCTION fn_trg_protect_soft_deleted();
CREATE TRIGGER trg_order_protect BEFORE UPDATE ON orders FOR EACH ROW EXECUTE FUNCTION fn_trg_protect_soft_deleted();


-- BUSINESS LOGIC TRIGGERS


CREATE OR REPLACE FUNCTION fn_trg_calculate_order_total()
RETURNS TRIGGER AS $$
DECLARE
    target_order_id BIGINT;
BEGIN
    IF (TG_OP = 'DELETE') THEN
        target_order_id := OLD.order_id;
    ELSE
        target_order_id := NEW.order_id;
    END IF;

    UPDATE orders
    SET total_amount = (
        SELECT COALESCE(SUM(quantity * price_at_purchase), 0)
        FROM order_details
        WHERE order_id = target_order_id
    )
    WHERE order_id = target_order_id;
    
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_calculate_order_total
    AFTER INSERT OR UPDATE OR DELETE ON order_details
    FOR EACH ROW
    EXECUTE FUNCTION fn_trg_calculate_order_total();


-- SAVED PROCEDURES


CREATE OR REPLACE PROCEDURE sp_soft_delete_product(p_product_id BIGINT)
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE products
    SET deleted_at = NOW()
    WHERE product_id = p_product_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Продукт з ID % не знайдено.', p_product_id;
    END IF;
    
    RAISE NOTICE 'Продукт з ID % було м''яко видалено.', p_product_id;
END;
$$;


CREATE OR REPLACE PROCEDURE sp_restore_product(p_product_id BIGINT)
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE products
    SET deleted_at = NULL
    WHERE product_id = p_product_id;
    
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Продукт з ID % не знайдено.', p_product_id;
    END IF;
    
    RAISE NOTICE 'Продукт з ID % було відновлено.', p_product_id;
END;
$$;


CREATE OR REPLACE PROCEDURE sp_update_product_price(
    p_product_id BIGINT, 
    p_new_price NUMERIC
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_old_price NUMERIC;
BEGIN
    SELECT price INTO v_old_price FROM products WHERE product_id = p_product_id;
    
    IF v_old_price IS NULL THEN
         RAISE EXCEPTION 'Продукт з ID % не знайдено.', p_product_id;
    END IF;

    IF p_new_price > (v_old_price * 2) THEN
        RAISE EXCEPTION 'Максимально допустиме підвищення: %. Нове: %.', (v_old_price * 2), p_new_price;
    END IF;

    UPDATE products 
    SET price = p_new_price 
    WHERE product_id = p_product_id;
END;
$$;


CREATE OR REPLACE PROCEDURE sp_create_full_order(
    p_customer_id BIGINT,
    p_items JSONB
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_order_id BIGINT;
    v_item JSONB;
    v_prod_id BIGINT;
    v_qty INT;
    v_current_price NUMERIC;
BEGIN
    INSERT INTO orders (customer_id, order_date)
    VALUES (p_customer_id, DEFAULT)
    RETURNING order_id INTO v_order_id;

    FOR v_item IN SELECT * FROM jsonb_array_elements(p_items)
    LOOP
        v_prod_id := (v_item->>'product_id')::BIGINT;
        v_qty := (v_item->>'quantity')::INT;

        SELECT price INTO v_current_price
        FROM products
        WHERE product_id = v_prod_id
        AND deleted_at IS NULL;

        IF v_current_price IS NULL THEN
            RAISE EXCEPTION 'Продукт з ID % не знайдено.', v_prod_id;
        END IF;

        INSERT INTO order_details (order_id, product_id, quantity, price_at_purchase)
        VALUES (v_order_id, v_prod_id, v_qty, v_current_price);
    END LOOP;
    
    RAISE NOTICE 'Замовлення з ID % створено успішно.', v_order_id;
END;
$$;


CREATE OR REPLACE PROCEDURE sp_apply_category_discount(
    p_category_id BIGINT,
    p_discount_percent NUMERIC
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_discount_percent < 0 OR p_discount_percent > 100 THEN
        RAISE EXCEPTION 'Недійсний відсоток знижки: %.', p_discount_percent;
    END IF;

    UPDATE products
    SET price = price * (1 - p_discount_percent / 100.0)
    WHERE category_id = p_category_id
      AND deleted_at IS NULL;
END;
$$;


-- CURSORS


CREATE OR REPLACE FUNCTION fn_get_every_nth_product_sale(p_category_name VARCHAR, p_multiple INT)
RETURNS TABLE(
    category_name VARCHAR,
    product_name VARCHAR,
    total_ordered NUMERIC
) AS $$
DECLARE
  cur CURSOR(category_name_arg VARCHAR) FOR
    WITH ranked_products AS (
      SELECT
        p.name,
        c.name,
        SUM(od.quantity) AS total_ordered,
        ROW_NUMBER() OVER(ORDER BY p.name) AS rn
      FROM categories c
      JOIN products p ON p.category_id = c.category_id
      JOIN orderdetails od ON od.product_id = p.product_id
      WHERE c.name = category_name_arg
      GROUP BY c.name, p.name
    )
    SELECT category_name, product_name, total_ordered
    FROM ranked_products
    -- Якщо треба щоб виводило починаючи з першого,
    -- достатньо замінити на rn % p_multiple = 1;
    WHERE rn % p_multiple = 0;
BEGIN
  FOR rec in cur(p_category_name) LOOP
    category_name := rec.category_name;
    product_name  := rec.product_name;
    total_ordered := rec.total_ordered;
    RETURN NEXT;
  END LOOP;
END;
$$ LANGUAGE plpgsql;


-- ANALYTICS


-- Рахує Lifetime Value клієнта
CREATE OR REPLACE FUNCTION fn_get_customer_ltv(p_customer_id BIGINT)
RETURNS NUMERIC
LANGUAGE plpgsql
AS $$
DECLARE
    v_ltv NUMERIC;
BEGIN
    SELECT COALESCE(SUM(total_amount), 0)
    INTO v_ltv
    FROM orders
    WHERE customer_id = p_customer_id
      AND deleted_at IS NULL;
      
    RETURN v_ltv;
END;
$$;


-- Повертає статистику по днях за вказаний місяць
CREATE OR REPLACE FUNCTION fn_get_monthly_revenue_report(p_year INT, p_month INT)
RETURNS TABLE (
    report_date DATE,
    order_count INT,
    daily_revenue NUMERIC
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT
        o.order_date,
        COUNT(o.order_id)::INT,
        COALESCE(SUM(o.total_amount), 0)
    FROM orders o
    WHERE EXTRACT(YEAR FROM o.order_date) = p_year
      AND EXTRACT(MONTH FROM o.order_date) = p_month
      AND o.deleted_at IS NULL
    GROUP BY o.order_date
    ORDER BY o.order_date;
END;
$$;