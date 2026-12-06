-- ============================================================
-- INVENTORY MANAGEMENT SYSTEM - ORACLE SQL
-- Modules: Category, Supplier, Product, Purchase, Sales,
-- automatic stock updates, low-stock validation and reports.
-- Run in Oracle SQL Developer / SQL*Plus.
-- ============================================================

SET SERVEROUTPUT ON;

-- 1. TABLES
CREATE TABLE categories (
    category_id NUMBER PRIMARY KEY,
    category_name VARCHAR2(100) NOT NULL UNIQUE,
    description VARCHAR2(250)
);

CREATE TABLE suppliers (
    supplier_id NUMBER PRIMARY KEY,
    supplier_name VARCHAR2(120) NOT NULL,
    phone VARCHAR2(15),
    email VARCHAR2(120),
    address VARCHAR2(250)
);

CREATE TABLE products (
    product_id NUMBER PRIMARY KEY,
    product_name VARCHAR2(120) NOT NULL,
    category_id NUMBER NOT NULL,
    supplier_id NUMBER,
    unit_price NUMBER(10,2) DEFAULT 0 NOT NULL,
    quantity NUMBER DEFAULT 0 NOT NULL,
    reorder_level NUMBER DEFAULT 5 NOT NULL,
    CONSTRAINT fk_product_category FOREIGN KEY (category_id) REFERENCES categories(category_id),
    CONSTRAINT fk_product_supplier FOREIGN KEY (supplier_id) REFERENCES suppliers(supplier_id),
    CONSTRAINT chk_product_price CHECK (unit_price >= 0),
    CONSTRAINT chk_product_quantity CHECK (quantity >= 0),
    CONSTRAINT chk_reorder_level CHECK (reorder_level >= 0)
);

CREATE TABLE purchases (
    purchase_id NUMBER PRIMARY KEY,
    product_id NUMBER NOT NULL,
    supplier_id NUMBER NOT NULL,
    purchase_date DATE DEFAULT SYSDATE NOT NULL,
    quantity NUMBER NOT NULL,
    cost_price NUMBER(10,2) NOT NULL,
    CONSTRAINT fk_purchase_product FOREIGN KEY (product_id) REFERENCES products(product_id),
    CONSTRAINT fk_purchase_supplier FOREIGN KEY (supplier_id) REFERENCES suppliers(supplier_id),
    CONSTRAINT chk_purchase_quantity CHECK (quantity > 0),
    CONSTRAINT chk_purchase_cost CHECK (cost_price >= 0)
);

CREATE TABLE sales (
    sale_id NUMBER PRIMARY KEY,
    product_id NUMBER NOT NULL,
    sale_date DATE DEFAULT SYSDATE NOT NULL,
    quantity NUMBER NOT NULL,
    selling_price NUMBER(10,2) NOT NULL,
    customer_name VARCHAR2(120),
    CONSTRAINT fk_sale_product FOREIGN KEY (product_id) REFERENCES products(product_id),
    CONSTRAINT chk_sale_quantity CHECK (quantity > 0),
    CONSTRAINT chk_sale_price CHECK (selling_price >= 0)
);

-- 2. SEQUENCES
CREATE SEQUENCE seq_category START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_supplier START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_product START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_purchase START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_sale START WITH 1 INCREMENT BY 1 NOCACHE;

-- 3. TRIGGERS: purchase adds stock; sale validates and reduces stock.
CREATE OR REPLACE TRIGGER trg_purchase_stock
AFTER INSERT ON purchases
FOR EACH ROW
BEGIN
    UPDATE products
       SET quantity = quantity + :NEW.quantity
     WHERE product_id = :NEW.product_id;
END;
/

CREATE OR REPLACE TRIGGER trg_sale_stock_check
BEFORE INSERT ON sales
FOR EACH ROW
DECLARE
    v_stock NUMBER;
BEGIN
    SELECT quantity INTO v_stock
      FROM products
     WHERE product_id = :NEW.product_id
       FOR UPDATE;

    IF v_stock < :NEW.quantity THEN
        RAISE_APPLICATION_ERROR(-20001,
            'Insufficient stock. Available quantity: ' || v_stock);
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_sale_stock_update
AFTER INSERT ON sales
FOR EACH ROW
BEGIN
    UPDATE products
       SET quantity = quantity - :NEW.quantity
     WHERE product_id = :NEW.product_id;
END;
/

-- 4. SAMPLE DATA
INSERT INTO categories VALUES (seq_category.NEXTVAL, 'Electronics', 'Electronic items');
INSERT INTO categories VALUES (seq_category.NEXTVAL, 'Stationery', 'Office and study supplies');
INSERT INTO categories VALUES (seq_category.NEXTVAL, 'Furniture', 'Office furniture');

INSERT INTO suppliers VALUES (seq_supplier.NEXTVAL, 'ABC Suppliers', '9876543210', 'abc@example.com', 'Pune, Maharashtra');
INSERT INTO suppliers VALUES (seq_supplier.NEXTVAL, 'XYZ Traders', '9123456780', 'xyz@example.com', 'Mumbai, Maharashtra');

INSERT INTO products (product_id, product_name, category_id, supplier_id, unit_price, quantity, reorder_level)
VALUES (seq_product.NEXTVAL, 'Keyboard', 1, 1, 650, 0, 5);
INSERT INTO products (product_id, product_name, category_id, supplier_id, unit_price, quantity, reorder_level)
VALUES (seq_product.NEXTVAL, 'Mouse', 1, 1, 350, 0, 10);
INSERT INTO products (product_id, product_name, category_id, supplier_id, unit_price, quantity, reorder_level)
VALUES (seq_product.NEXTVAL, 'Notebook', 2, 2, 50, 0, 20);
INSERT INTO products (product_id, product_name, category_id, supplier_id, unit_price, quantity, reorder_level)
VALUES (seq_product.NEXTVAL, 'Office Chair', 3, 2, 2500, 0, 2);

-- Purchase entries increase product quantity through the trigger.
INSERT INTO purchases (purchase_id, product_id, supplier_id, quantity, cost_price)
VALUES (seq_purchase.NEXTVAL, 1, 1, 20, 500);
INSERT INTO purchases (purchase_id, product_id, supplier_id, quantity, cost_price)
VALUES (seq_purchase.NEXTVAL, 2, 1, 30, 250);
INSERT INTO purchases (purchase_id, product_id, supplier_id, quantity, cost_price)
VALUES (seq_purchase.NEXTVAL, 3, 2, 100, 30);
INSERT INTO purchases (purchase_id, product_id, supplier_id, quantity, cost_price)
VALUES (seq_purchase.NEXTVAL, 4, 2, 5, 2000);
COMMIT;

-- 5. VIEW
CREATE OR REPLACE VIEW vw_inventory_details AS
SELECT p.product_id, p.product_name, c.category_name, s.supplier_name,
       p.unit_price, p.quantity, p.reorder_level,
       CASE WHEN p.quantity <= p.reorder_level THEN 'LOW STOCK'
            ELSE 'IN STOCK' END AS stock_status
  FROM products p
  JOIN categories c ON p.category_id = c.category_id
  LEFT JOIN suppliers s ON p.supplier_id = s.supplier_id;

-- 6. REPORT QUERIES
-- A. All product, category, supplier and stock details
SELECT * FROM vw_inventory_details ORDER BY product_id;

-- B. Low-stock products
SELECT product_id, product_name, quantity, reorder_level
  FROM products
 WHERE quantity <= reorder_level
 ORDER BY product_name;

-- C. Purchase history and purchase amount
SELECT pu.purchase_id, p.product_name, s.supplier_name, pu.purchase_date,
       pu.quantity, pu.cost_price, pu.quantity * pu.cost_price AS total_purchase_amount
  FROM purchases pu
  JOIN products p ON pu.product_id = p.product_id
  JOIN suppliers s ON pu.supplier_id = s.supplier_id
 ORDER BY pu.purchase_date DESC;

-- D. Sales history and sales amount
SELECT sa.sale_id, p.product_name, sa.customer_name, sa.sale_date,
       sa.quantity, sa.selling_price, sa.quantity * sa.selling_price AS total_sales_amount
  FROM sales sa
  JOIN products p ON sa.product_id = p.product_id
 ORDER BY sa.sale_date DESC;

-- E. Total quantity in stock
SELECT SUM(quantity) AS total_items_in_stock FROM products;

-- F. Total sales value
SELECT NVL(SUM(quantity * selling_price), 0) AS total_sales FROM sales;

-- G. Category-wise product count
SELECT c.category_name, COUNT(p.product_id) AS total_products
  FROM categories c
  LEFT JOIN products p ON p.category_id = c.category_id
 GROUP BY c.category_name
 ORDER BY c.category_name;

-- H. Product-wise quantity sold
SELECT p.product_name, NVL(SUM(sa.quantity), 0) AS total_quantity_sold
  FROM products p
  LEFT JOIN sales sa ON sa.product_id = p.product_id
 GROUP BY p.product_name
 ORDER BY total_quantity_sold DESC;

-- 7. OPTIONAL TEST SALE (uncomment to execute once)
-- INSERT INTO sales (sale_id, product_id, quantity, selling_price, customer_name)
-- VALUES (seq_sale.NEXTVAL, 1, 2, 650, 'Walk-in Customer');
-- COMMIT;

-- 8. OPTIONAL NEW PRODUCT EXAMPLE
-- INSERT INTO products (product_id, product_name, category_id, supplier_id,
--                       unit_price, quantity, reorder_level)
-- VALUES (seq_product.NEXTVAL, 'USB Drive', 1, 1, 450, 0, 5);
-- COMMIT;

-- END OF INVENTORY MANAGEMENT SYSTEM
