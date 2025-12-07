-- CLEAN UP


TRUNCATE TABLE order_details CASCADE;
TRUNCATE TABLE orders CASCADE;
TRUNCATE TABLE customers CASCADE;
TRUNCATE TABLE products CASCADE;
TRUNCATE TABLE categories CASCADE;

ALTER TABLE categories ALTER COLUMN category_id RESTART WITH 1;
ALTER TABLE products ALTER COLUMN product_id RESTART WITH 1;
ALTER TABLE customers ALTER COLUMN customer_id RESTART WITH 1;
ALTER TABLE orders ALTER COLUMN order_id RESTART WITH 1;


-- SEEDING


INSERT INTO categories (name) VALUES 
('Electronics'),
('Books'),
('Clothing'),
('Home & Garden');


INSERT INTO products (name, price, category_id) VALUES 
-- Electronics
('Laptop Dell XPS 15', 1500.00, 1),
('iPhone 14 Pro', 999.00, 1),
('Sony Headphones', 150.00, 1),
('Mechanical Keyboard', 120.00, 1),
-- Books
('Harry Potter & Stone', 25.00, 2),
('Dune', 30.00, 2),
('Design Patterns', 55.00, 2),
-- Clothing
('Men T-Shirt Black', 15.00, 3),
('Jeans Levis', 60.00, 3),
('Winter Jacket', 120.00, 3);


INSERT INTO customers (first_name, last_name, email, address) VALUES 
('John', 'Doe', 'john@example.com', '123 Main St, New York'),
('Alice', 'Smith', 'alice@example.com', '456 Baker St, London'),
('Bob', 'Brown', 'bob@example.com', '789 Elm St, Toronto'),
('Igor', 'Petrenko', 'igor@example.com', '10 Shevchenka Ave, Kyiv');


INSERT INTO orders (customer_id, order_date) VALUES (1, CURRENT_DATE - INTERVAL '2 days');
INSERT INTO order_details (order_id, product_id, quantity, price_at_purchase) VALUES 
(1, 2, 1, 999.00), -- iPhone
(1, 3, 1, 150.00); -- Headphones

INSERT INTO orders (customer_id, order_date) VALUES (2, CURRENT_DATE - INTERVAL '1 day');
INSERT INTO order_details (order_id, product_id, quantity, price_at_purchase) VALUES 
(2, 5, 1, 25.00), -- Harry Potter
(2, 6, 1, 30.00); -- Dune

INSERT INTO orders (customer_id, order_date) VALUES (3, CURRENT_DATE);
INSERT INTO order_details (order_id, product_id, quantity, price_at_purchase) VALUES 
(3, 8, 5, 15.00); -- 5 T-Shirt


-- SOFT DELETE


UPDATE products SET deleted_at = NOW() WHERE name = 'Winter Jacket';