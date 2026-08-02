-- Data cleaning using PostgreSQL

--------------------------------------------------------------------



/* Creating new clean table with:
- Converted varchar data/time values to real data/time values
- Excluded cancelled orders for clean analysis                   */

CREATE TABLE sales_clean AS 
(
SELECT "OrderID", realdate AS "Date", 
"DayOfWeek", "realtime" AS "Time", "Category", "Line item name", "Quantity", "Price Per Item", 
"Gross Sales", "Est. Cost", "Est. Profit", "OrderType", "Payment", "Cancelled"
FROM 
(
SELECT *, TO_DATE("Date", 'DD/MM/YYYY') realdate, CAST("Time" AS time) AS "realtime"
FROM sales
ORDER BY realdate, realtime 
) AS res
WHERE "Cancelled" = 'No'
);  



/* One of the tables uses financial year(FY), it starts from April and ends in March of the next year, so FY
contains parts from two different calendar years(CY) and is written as "2022-23". It was decided to convert FY to
CY because:
- For mapping the tables we need the same year format. Most of the tables are using CY.
- Chronological ordering with FY is distorted: the first 3 months of the next year appearing before 9 months 
of the current year, because of their row number.
- Presentasion of results may be confusing due to unusual date format.                                        */

CREATE TABLE digitalchannels_revenue_clean AS
(
SELECT  
CASE 
	WHEN "Financial_Year" LIKE '%3' AND "Month_Num" <= 3 THEN '2023'
	WHEN "Financial_Year" LIKE '%4' AND "Month_Num" >= 4 THEN '2023'
	WHEN "Financial_Year" LIKE '%4' AND "Month_Num" < 4 THEN '2024'
	WHEN "Financial_Year" LIKE '%5' AND "Month_Num" >= 4 THEN '2024'
	WHEN "Financial_Year" LIKE '%5' AND "Month_Num" < 4 THEN '2025'
	WHEN "Financial_Year" LIKE '%6' AND "Month_Num" >= 4 THEN '2025'
	WHEN "Financial_Year" LIKE '%6' AND "Month_Num" < 4 THEN '2026'
	ELSE NULL
END AS "Year", *
FROM digitalchannels_revenue dr
); 



/* The same logic applies to another table, but i figured a simpler way to do it */

CREATE TABLE monthly_revenue_clean AS 
(
SELECT
(CASE  
	WHEN "Month_Num" < 4 THEN '20'|| RIGHT("Financial_Year", 2) 
	ELSE LEFT("Financial_Year", 4)
END) :: integer AS real_year
, *
FROM monthly_revenue mr 
)


  
/* Combining the rows such as 'Direct Web Sales (Processor A)' and Direct Web Sales (Processor B), 
'In-Store Point of Sale (POS)' and 'Legacy Period Reconciliation' in p&l table because they`re
representing the same distribution channel                                                      */

WITH base AS (
    SELECT "Description", ROUND(("Value (�)"::float8::NUMERIC), 2) AS "Value"
    FROM "derived"
    LIMIT 7
),
with_prc AS (
    SELECT "Description", "Value", 
           ROUND(("Value" / SUM("Value") OVER()) * 100, 2) AS prc
    FROM base
),
channels_revenue AS (
    SELECT 'Direct Web Sales' AS "Description", SUM("Value") AS "Value",
    SUM("prc") AS "prc"
    FROM with_prc
    WHERE "Description" LIKE 'Direct%'
    UNION ALL
    SELECT 'In-Store POS' AS "Description", SUM("Value") AS "Value",
    SUM("prc") AS "prc"
    FROM with_prc
    WHERE "Description" IN ('In-Store Point of Sale (POS)', 'Legacy Period Reconciliation')
    UNION ALL
    SELECT "Description", "Value", "prc"
    FROM with_prc
    WHERE "Description" NOT SIMILAR TO '(Direct|In_store|Legacy)%'
)
SELECT * FROM channels_revenue


