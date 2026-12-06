/*
PROJECT: Inventory Management System
DATABASE: Oracle SQL
PURPOSE: Manage categories, suppliers, products, purchases, sales and stock.

HOW TO RUN:
1. Open Oracle SQL Developer.
2. Open this file.
3. Use F5 (Run Script), not Ctrl+Enter.
4. Run this script only once in a fresh schema.

NOTE:
This beginner version updates stock when new purchase/sales rows are inserted.
It does not automatically adjust stock if purchase or sales records are later
updated or deleted.
*/

-- =====================================================
-- 1. CREATE TABLES
-- =====================================================

CREATE TABLE Category (
    Category_ID NUMBER PRIMARY KEY,
    Category_Name VARCHAR2(50) NOT NULL UNIQUE
);

CREATE TABLE Supplier (
    Supplier_ID NUMBER PRIMARY KEY,
    Supplier_Name VARCHAR2(100) NOT NULL,
    Phone VARCHAR2(15),
    City VARCHAR2(50)
);

CREATE TABLE Product (
    Product_ID NUMBER PRIMARY KEY,
    Product_Name VARCHAR2(100) NOT NULL,
    Price NUMBER(10,2) NOT NULL CHECK (Price > 0),
    Stock NUMBER DEFAULT 0 NOT NULL CHECK (Stock >= 0),
    Category_ID NUMBER,
    CONSTRAINT fk_product_category
        FOREIGN KEY (Category_ID) REFERENCES Category(Category_ID)
);

CREATE TABLE Purchase (
    Purchase_ID NUMBER PRIMARY KEY,
    Product_ID NUMBER NOT NULL,
    Supplier_ID NUMBER NOT NULL,
    Quantity NUMBER NOT NULL CHECK (Quantity > 0),
    Purchase_Date DATE DEFAULT SYSDATE,
    CONSTRAINT fk_purchase_product
        FOREIGN KEY (Product_ID) REFERENCES Product(Product_ID),
    CONSTRAINT fk_purchase_supplier
        FOREIGN KEY (Supplier_ID) REFERENCES Supplier(Supplier_ID)
);

CREATE TABLE Sales (
    Sales_ID NUMBER PRIMARY KEY,
    Product_ID NUMBER NOT NULL,
    Quantity NUMBER NOT NULL CHECK (Quantity > 0),
    Unit_Price NUMBER(10,2) NOT NULL CHECK (Unit_Price > 0),
    Sale_Date DATE DEFAULT SYSDATE,
    CONSTRAINT fk_sales_product
        FOREIGN KEY (Product_ID) REFERENCES Product(Product_ID)
);

-- =====================================================
-- 2. INSERT SAMPLE MASTER DATA
-- =====================================================

INSERT INTO Category VALUES (1, 'Electronics');
INSERT INTO Category VALUES (2, 'Accessories');
INSERT INTO Category VALUES (3, 'Computer Parts');

INSERT INTO Supplier VALUES (1, 'ABC Traders', '9876543210', 'Pune');
INSERT INTO Supplier VALUES (2, 'XYZ Suppliers', '9876501234', 'Mumbai');

INSERT INTO Product VALUES (101, 'Laptop', 40000, 0, 1);
INSERT INTO Product VALUES (102, 'Mouse', 300, 0, 2);
INSERT INTO Product VALUES (103, 'Keyboard', 500, 0, 2);
INSERT INTO Product VALUES (104, 'Monitor', 8000, 0, 1);

-- =====================================================
-- 3. TRIGGER: ADD STOCK AFTER A PURCHASE
-- =====================================================

CREATE OR REPLACE TRIGGER trg_purchase_stock
AFTER INSERT ON Purchase
FOR EACH ROW
BEGIN
    UPDATE Product
    SET Stock = Stock + :NEW.Quantity
    WHERE Product_ID = :NEW.Product_ID;
END;
/

-- =====================================================
-- 4. TRIGGER: CHECK STOCK BEFORE A SALE
-- =====================================================

CREATE OR REPLACE TRIGGER trg_check_stock
BEFORE INSERT ON Sales
FOR EACH ROW
DECLARE
    v_stock Product.Stock%TYPE;
BEGIN
    SELECT Stock
    INTO v_stock
    FROM Product
    WHERE Product_ID = :NEW.Product_ID;

    IF v_stock < :NEW.Quantity THEN
        RAISE_APPLICATION_ERROR(-20001, 'Insufficient Stock');
    END IF;
END;
/

-- =====================================================
-- 5. TRIGGER: REDUCE STOCK AFTER A SALE
-- =====================================================

CREATE OR REPLACE TRIGGER trg_sales_stock
AFTER INSERT ON Sales
FOR EACH ROW
BEGIN
    UPDATE Product
    SET Stock = Stock - :NEW.Quantity
    WHERE Product_ID = :NEW.Product_ID;
END;
/

-- =====================================================
-- 6. INSERT PURCHASE RECORDS
-- Purchase trigger automatically increases product stock.
-- =====================================================

INSERT INTO Purchase (Purchase_ID, Product_ID, Supplier_ID, Quantity)
VALUES (1, 101, 1, 10);

INSERT INTO Purchase (Purchase_ID, Product_ID, Supplier_ID, Quantity)
VALUES (2, 102, 1, 30);

INSERT INTO Purchase (Purchase_ID, Product_ID, Supplier_ID, Quantity)
VALUES (3, 103, 2, 25);

INSERT INTO Purchase (Purchase_ID, Product_ID, Supplier_ID, Quantity)
VALUES (4, 104, 2, 15);

-- =====================================================
-- 7. INSERT SALES RECORDS
-- Sales triggers check and automatically reduce stock.
-- =====================================================

INSERT INTO Sales (Sales_ID, Product_ID, Quantity, Unit_Price)
VALUES (1, 101, 2, 40000);

INSERT INTO Sales (Sales_ID, Product_ID, Quantity, Unit_Price)
VALUES (2, 102, 5, 300);

INSERT INTO Sales (Sales_ID, Product_ID, Quantity, Unit_Price)
VALUES (3, 103, 3, 500);

COMMIT;

-- =====================================================
-- 8. REPORTS
-- =====================================================

-- 8.1 Display all products with current stock
SELECT * FROM Product;

-- 8.2 Display products with their category names
SELECT p.Product_ID, p.Product_Name, p.Price, p.Stock,
       c.Category_Name
FROM Product p
JOIN Category c ON p.Category_ID = c.Category_ID;

-- 8.3 Display purchase details with supplier and product names
SELECT pu.Purchase_ID, p.Product_Name, s.Supplier_Name,
       pu.Quantity, pu.Purchase_Date
FROM Purchase pu
JOIN Product p ON pu.Product_ID = p.Product_ID
JOIN Supplier s ON pu.Supplier_ID = s.Supplier_ID;

-- 8.4 Display sales details and sale amount
SELECT sa.Sales_ID, p.Product_Name, sa.Quantity,
       sa.Unit_Price, sa.Quantity * sa.Unit_Price AS Sale_Amount,
       sa.Sale_Date
FROM Sales sa
JOIN Product p ON sa.Product_ID = p.Product_ID;

-- 8.5 Display products with low stock (less than 5)
SELECT Product_ID, Product_Name, Stock
FROM Product
WHERE Stock < 5;

-- 8.6 Calculate total sales amount
SELECT SUM(Quantity * Unit_Price) AS Total_Sales
FROM Sales;

-- 8.7 Find the most sold product (all products tied at the maximum are shown)
SELECT p.Product_ID, p.Product_Name, SUM(sa.Quantity) AS Total_Quantity_Sold
FROM Product p
JOIN Sales sa ON p.Product_ID = sa.Product_ID
GROUP BY p.Product_ID, p.Product_Name
HAVING SUM(sa.Quantity) = (
    SELECT MAX(total_quantity)
    FROM (
        SELECT SUM(Quantity) AS total_quantity
        FROM Sales
        GROUP BY Product_ID
    )
);

-- =====================================================
-- 9. CREATE A VIEW FOR CURRENT PRODUCT STOCK
-- =====================================================

CREATE OR REPLACE VIEW Product_Stock_View AS
SELECT Product_ID, Product_Name, Stock
FROM Product;

SELECT * FROM Product_Stock_View;

-- =====================================================
-- 10. FINAL TABLE CHECK
-- =====================================================

SELECT * FROM Category;
SELECT * FROM Supplier;
SELECT * FROM Product;
SELECT * FROM Purchase;
SELECT * FROM Sales;
