CREATE DATABASE Supply_Chain;
USE Supply_Chain;

select * from calender_file LIMIT 20;
desc calender_file;
UPDATE calender_file
set Date = str_to_date(Date, '%d-%m-%Y')
ALTER TABLE calender_file 
MODIFY DATE Date;

select * from sales LIMIT 20;
desc sales;
SELECT OrderDate
FROM sales
LIMIT 20;

UPDATE sales
SET OrderDate = REPLACE(OrderDate, '/', '-');

UPDATE sales
SET OrderDate =
CASE
    WHEN OrderDate LIKE '____-__-__'
        THEN OrderDate
    WHEN OrderDate LIKE '%/%'
        THEN DATE_FORMAT(STR_TO_DATE(OrderDate, '%d/%m/%Y'), '%Y-%m-%d')
    WHEN OrderDate LIKE '%-%'
        THEN DATE_FORMAT(STR_TO_DATE(OrderDate, '%d-%m-%Y'), '%Y-%m-%d')
END;
ALTER TABLE sales
MODIFY COLUMN OrderDate DATE;

UPDATE sales
SET ShipDate = STR_TO_DATE(REPLACE(ShipDate, '/', '-'), '%d-%m-%Y');

UPDATE sales
SET ShipDate = CASE
    WHEN ShipDate REGEXP '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN ShipDate
    WHEN ShipDate LIKE '%/%' THEN DATE_FORMAT(STR_TO_DATE(ShipDate, '%d/%m/%Y'), '%Y-%m-%d')
    WHEN ShipDate REGEXP '^[0-9]{1,2}-[0-9]{1,2}-[0-9]{4}$' THEN DATE_FORMAT(STR_TO_DATE(ShipDate, '%d-%m-%Y'), '%Y-%m-%d')
    ELSE ShipDate
END;

ALTER TABLE sales
MODIFY ShipDate DATE;

SELECT *
FROM Calender_file
where Date is null or
Year is null or
Quarter is null or
'Quater(Q)' is null or
'Quarter_&_Year' is null or
Month_Name is null or
'Month_&_Year' is null or
Week_of_Year is null or
Day_of_Week is null or
Day_Name is null;

-- 1. Year-over-Year (YoY) Sales & Profit Growth?

SELECT c.Year, ROUND(SUM(s.Sales),2) AS total_sales,
			 ROUND(SUM(s.profit),2) AS total_profit
FROM sales s
JOIN calender_file c
ON s.OrderDate = c.Date
GROUP BY c.YEAR
ORDER BY c.YEAR

-- 2. Seasonality (The Weekend Effect) ?

SELECT c.Day_Name,
       ROUND(SUM(s.Sales),2) AS total_sales,
      SUM(CASE WHEN s.Returned = 'YES' THEN 1 ELSE 0 END) AS total_returns
      FROM sales s
      JOIN calender_file c
      ON s.OrderDate = c.Date
      GROUP BY c.Day_Name
      ORDER BY total_sales DESC;
      
-- 3. The Best Quarter ?

SELECT 
    c.Year,
    c.`Quarter(Q)`,
    ROUND(SUM(s.Sales), 2) AS total_sales
FROM sales s
JOIN calender_file c
    ON s.OrderDate = c.Date
GROUP BY 
    c.Year,
    c.`Quarter(Q)`
ORDER BY total_sales DESC
LIMIT 20;

-- Profit Bleeding (Where are we losing money?)
-- 4. The Discount Trap ?

   SELECT Category,
       `Sub-Category`,
       ROUND(SUM(Sales), 2) AS total_sales,
       ROUND(AVG(Discount) * 100, 2) AS avg_discount_pct,
       ROUND(SUM(Profit), 2) AS total_profit
FROM sales
GROUP BY Category, `Sub-Category`
ORDER BY total_profit ASC;

-- 5. The Return Problem--?

SELECT Region,
       COUNT(*) AS total_orders,
       SUM(CASE WHEN Returned = 'Yes' THEN 1 ELSE 0 END) AS returned_orders,
       ROUND((SUM(CASE WHEN Returned = 'Yes' THEN 1 ELSE 0 END) / COUNT(*)) * 100, 2) AS return_rate_pct
FROM sales
GROUP BY Region
ORDER BY return_rate_pct DESC;

-- 6. Top 10 Loss-Making Customers?

SELECT Customer_ID,
       Customer_Name,
       ROUND(SUM(Sales), 2) AS total_sales,
       ROUND(SUM(Profit), 2) AS total_loss
FROM sales
GROUP BY Customer_ID, Customer_Name
HAVING total_loss < 0
ORDER BY total_loss ASC
LIMIT 10;

-- Module 3: Advanced Supply Chain & Logistics
-- 7. Shipping Delay Analysis ?

SELECT
    Ship_Mode,
    ROUND(AVG(DATEDIFF(ShipDate, OrderDate)), 2) AS avg_shipping_days
FROM sales
GROUP BY Ship_Mode
ORDER BY avg_shipping_days;

-- 8. Late Delivery Impact?

WITH s AS (
    SELECT
        Returned,
        DATEDIFF(ShipDate, OrderDate) AS delivery_days
    FROM sales
)

SELECT
    CASE
        WHEN delivery_days > 3 THEN 'Late'
        ELSE 'On Time'
    END AS delivery_status,
    COUNT(*) AS total_orders,
    SUM(Returned = 'Yes') AS returned_orders,
    ROUND(100 * SUM(Returned = 'Yes') / COUNT(*), 2) AS return_rate_pct
FROM s
GROUP BY delivery_status;

-- 9. Salesperson Performance--? 

SELECT
    Retail_Sales_People,
    ROUND(SUM(Sales), 2) AS total_sales,
    ROUND(SUM(Profit), 2) AS total_profit,
    ROUND(SUM(Profit) * 100 / SUM(Sales), 2) AS profit_margin_pct
FROM sales
GROUP BY Retail_Sales_People;

-- Module 4: The "WOW" Factors (Window Functions & CTEs)
-- 10. The Pareto Principle (80/20 Rule) ?

WITH customer_sales AS (
    SELECT
        Customer_ID,
        Customer_Name,
        SUM(Sales) AS total_sales
    FROM sales
    GROUP BY Customer_ID, Customer_Name
),
ranked_customers AS (
    SELECT
        Customer_ID,
        Customer_Name,
        total_sales,
        SUM(total_sales) OVER (ORDER BY total_sales DESC) AS running_total,
        SUM(total_sales) OVER () AS grand_total
    FROM customer_sales
)

SELECT
    COUNT(Customer_ID) AS top_customers_count,
    (SELECT COUNT(DISTINCT Customer_ID) FROM sales) AS total_customers,
    ROUND(
        COUNT(Customer_ID) * 100.0 /
        (SELECT COUNT(DISTINCT Customer_ID) FROM sales),
        2
    ) AS pct_of_customers_generating_80_pct_sales
FROM ranked_customers
WHERE running_total <= grand_total * 0.80;

-- 11. Customer Churn?

WITH customer_years AS (
    SELECT
        s.Customer_ID,
        c.Year
    FROM sales s
    JOIN calender_file c
        ON c.Date = s.OrderDate
    GROUP BY s.Customer_ID, c.Year)

SELECT DISTINCT Customer_ID
FROM customer_years
WHERE Customer_ID IN (
    SELECT Customer_ID
    FROM customer_years
    WHERE Year IN (2015, 2016))
AND Customer_ID NOT IN (
    SELECT Customer_ID
    FROM customer_years
    WHERE Year = 2017);

-- 12. 30-Day Moving Average ?

WITH daily_sales AS
(SELECT
c.Date AS order_date,SUM(s.Sales) AS daily_sales
FROM sales s
JOIN calender_file c
ON c.Date = s.OrderDate
GROUP BY c.Date)

SELECT
    order_date,
    ROUND(daily_sales, 2) AS daily_sales,
    ROUND(
        AVG(daily_sales) OVER (
		ORDER BY order_date
		ROWS BETWEEN 29 PRECEDING AND CURRENT ROW),2) AS moving_avg_30_days
FROM daily_sales
ORDER BY order_date;

-- 13. Customer Segmentation (Mini RFM) ?

SELECT
    Customer_ID,
    Customer_Name,
    COUNT(DISTINCT Order_ID) AS order_count,
    ROUND(SUM(Sales), 2) AS total_sales,
    CASE
        WHEN COUNT(DISTINCT Order_ID) >= 1 THEN 'ONE_TIME_BUYER'
        WHEN SUM(sales) > 5000 THEN 'VIP'
        ELSE 'REGULAR'
        END AS customer_segment
FROM sales
GROUP BY Customer_ID, Customer_Name
ORDER BY total_sales DESC;


-- 14. Month-over-Month (MoM) Growth ?

WITH monthly_sales AS (
    SELECT
        c.Year,
        c.Month,
        SUM(s.Sales) AS current_month_sales
    FROM sales s
    JOIN calender_file c
        ON s.OrderDate = c.Date
    GROUP BY c.Year, c.Month
)

SELECT
    Year,
    Month,
    ROUND(current_month_sales, 2) AS current_sales,
    ROUND(
        LAG(current_month_sales) OVER (ORDER BY Year, Month),
        2
    ) AS prev_month_sales,
    ROUND(
        (current_month_sales -
         LAG(current_month_sales) OVER (ORDER BY Year, Month))
        * 100 /
        LAG(current_month_sales) OVER (ORDER BY Year, Month),
        2
    ) AS month_growth_pct
FROM monthly_sales
ORDER BY Year, Month;

-- 15. Most Profitable Route?

SELECT
    State,
    City,
    COUNT(DISTINCT Order_ID) AS total_orders,
    ROUND(SUM(Profit), 2) AS total_profit,
    ROUND(SUM(Profit) / COUNT(DISTINCT Order_ID), 2) AS profit_per_order
FROM sales
GROUP BY State, City
HAVING COUNT(DISTINCT Order_ID) >= 10
ORDER BY profit_per_order DESC
LIMIT 20;