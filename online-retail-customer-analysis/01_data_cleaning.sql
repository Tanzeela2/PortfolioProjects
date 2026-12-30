SHOW DATABASES;
-- ONLINE RETAIL PROJECT: DATA CHECKING AND CLEANING
USE online_retail;
 -- 1. INITIAL DATA QUALITY CHECK
SELECT COUNT(*) AS total_rows,
       SUM(customer_id IS NULL) AS missing_customers,
       SUM(invoice LIKE 'C%') AS cancelled_lines,
       SUM(quantity <= 0) AS non_positive_qty,
       SUM(price <= 0) AS non_positive_price
FROM raw_sales;
-- 2. DUPLICATE CHECK
SELECT COUNT(*) AS extra_copies
FROM (
  SELECT ROW_NUMBER() OVER (
           PARTITION BY invoice, stock_code, description, quantity,
                        invoice_date, price, customer_id, country
           ORDER BY invoice) AS copy_no
  FROM raw_sales
) AS t
WHERE copy_no > 1;
 -- 3. CREATE CLEAN TABLE
SELECT
  SUM(invoice_date >= '2010-12-01' AND invoice_date < '2010-12-10') AS in_overlap,
  COUNT(*) AS all_copies
FROM (
  SELECT invoice_date,
         ROW_NUMBER() OVER (
           PARTITION BY invoice, stock_code, description, quantity,
                        invoice_date, price, customer_id, country
           ORDER BY invoice) AS copy_no
  FROM raw_sales
) AS t
WHERE copy_no > 1;

CREATE TABLE sales_clean AS
SELECT DISTINCT *
FROM raw_sales;

SELECT COUNT(*) AS clean_rows
FROM sales_clean;

USE online_retail;

SELECT COUNT(*) AS clean_rows
FROM sales_clean;
-- 4. NON-PRODUCT CODES
SELECT stock_code, description, COUNT(*) AS line_count  
FROM sales_clean                                        
WHERE stock_code NOT REGEXP '^[0-9]'                    
GROUP BY stock_code, description                        
ORDER BY line_count DESC                                
LIMIT 40;                                             

-- -----------------------------------------------------
-- 5. PRODUCT SALES VIEW (non-products excluded)
-- -----------------------------------------------------
CREATE OR REPLACE VIEW product_sales AS                 
SELECT *                                                
FROM sales_clean                                       
WHERE stock_code NOT IN ('POST', 'DOT', 'C2',           
                         'M', 'D', 'S', 'B',            
                         'BANK CHARGES', 'AMAZONFEE',   
                         'ADJUST', 'ADJUST2','CRUK')           
  AND stock_code NOT LIKE 'gift%'                       
  AND stock_code NOT LIKE 'TEST%'                      
  AND price > 0;                                       

SELECT COUNT(*) AS product_rows                        
FROM product_sales;      

-- -----------------------------------------------------
-- 6. MOST RETURNED PRODUCTS
-- -----------------------------------------------------
SELECT stock_code,                                      
       MAX(description) AS product_name,                
       SUM(CASE WHEN quantity > 0
                THEN quantity ELSE 0 END) AS units_sold, 
       SUM(CASE WHEN invoice LIKE 'C%'
                THEN -quantity ELSE 0 END) AS units_returned,
       ROUND(SUM(CASE WHEN invoice LIKE 'C%'
                THEN -quantity * price ELSE 0 END), 2) AS returned_value 
FROM product_sales                                       
GROUP BY stock_code                                      
ORDER BY returned_value DESC                             
LIMIT 10;     
-- 7. LARGE ORDERS AND CANCELLATIONS CHECK
SELECT stock_code, invoice, customer_id,
       quantity, price, invoice_date
FROM product_sales
WHERE stock_code IN ('23843', '23166')
  AND ABS(quantity) > 1000
ORDER BY stock_code, invoice_date;    

-- 8. CUSTOMER VALUE BEFORE AND AFTER CANCELLATIONS
SELECT customer_id,
       ROUND(SUM(CASE WHEN quantity > 0 THEN quantity * price ELSE 0 END), 2) AS gross_sales,
       ROUND(SUM(quantity * price), 2) AS net_sales,
       RANK() OVER (ORDER BY SUM(CASE WHEN quantity > 0 THEN quantity * price ELSE 0 END) DESC) AS gross_rank,
       RANK() OVER (ORDER BY SUM(quantity * price) DESC) AS net_rank
FROM product_sales
WHERE customer_id IS NOT NULL
GROUP BY customer_id
ORDER BY gross_sales DESC
LIMIT 20;

-- 9 how does the top 500 change 
WITH customer_value AS (
    SELECT customer_id,
           SUM(CASE WHEN quantity > 0 THEN quantity * price ELSE 0 END) AS gross_sales,
           SUM(quantity * price) AS net_sales
    FROM product_sales
    WHERE customer_id IS NOT NULL
    GROUP BY customer_id
),
ranked AS (
    SELECT customer_id,
           RANK() OVER (ORDER BY gross_sales DESC) AS gross_rank,
           RANK() OVER (ORDER BY net_sales DESC) AS net_rank
    FROM customer_value
)
SELECT COUNT(*) AS dropped_from_top_500
FROM ranked
WHERE gross_rank <= 500
  AND net_rank > 500;
													
-- .10 Customer RFM values
CREATE OR REPLACE VIEW customer_rfm AS
SELECT customer_id,
       DATEDIFF('2011-09-10', MAX(CASE WHEN quantity > 0 THEN invoice_date END)) AS recency_days,
       COUNT(DISTINCT CASE WHEN quantity > 0 THEN invoice END) AS frequency,
       ROUND(SUM(quantity * price), 2) AS monetary
FROM product_sales
WHERE customer_id IS NOT NULL
  AND invoice_date < '2011-09-10'
GROUP BY customer_id
HAVING frequency > 0;

SELECT COUNT(*) AS customers,
       SUM(recency_days > 90) AS inactive_90_days
FROM customer_rfm;

-- 11. Revenue at Risk
WITH scored AS (
    SELECT customer_id, recency_days, monetary,
           NTILE(5) OVER (ORDER BY monetary) AS spend_group
    FROM customer_rfm
)
SELECT COUNT(*) AS customers_at_risk,
       ROUND(SUM(monetary), 2) AS past_spend_at_risk
FROM scored
WHERE spend_group = 5
  AND recency_days > 90;
  USE online_retail;
  -- 12. TESTING TWO WAYS TO CHOOSE 500 CUSTOMERS
  WITH picks AS (
    (SELECT 'past spend' AS rule_name, customer_id
     FROM customer_rfm
     ORDER BY monetary DESC LIMIT 500)
    UNION ALL
    (SELECT 'recent and high spend', customer_id
     FROM customer_rfm
     WHERE recency_days <= 90
     ORDER BY monetary DESC LIMIT 500)
),
later AS (
    SELECT customer_id, SUM(quantity * price) AS later_spend
    FROM product_sales
    WHERE invoice_date >= '2011-09-10'
      AND customer_id IS NOT NULL
    GROUP BY customer_id
    HAVING SUM(quantity > 0) > 0
)
SELECT p.rule_name,
       COUNT(l.customer_id) AS bought_again,
       ROUND(SUM(l.later_spend), 2) AS later_spend
FROM picks AS p
LEFT JOIN later AS l ON p.customer_id = l.customer_id
GROUP BY p.rule_name;
USE online_retail;
SELECT invoice, customer_id,
       SUM(quantity * price) AS invoice_value
FROM product_sales
WHERE invoice_date >= '2011-11-01'
  AND invoice_date < '2011-12-01'
GROUP BY invoice, customer_id
ORDER BY invoice_value DESC
LIMIT 10;

SELECT ROUND(SUM(quantity * price), 2) AS november_net_sales,
       COUNT(DISTINCT invoice) AS november_orders
FROM product_sales
WHERE invoice_date >= '2011-11-01'
  AND invoice_date < '2011-12-01';
