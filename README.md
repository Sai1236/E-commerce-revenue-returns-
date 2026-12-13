# E-commerce Revenue & Returns Command Center

An end-to-end analytics project that replaces an unreliable Excel sales report with a validated **Python → SQL Server → Power BI** pipeline. The pipeline reconciles gross sales, returns and net sales by month, product and country.

![Executive Scorecard](Screenshots/Executive_Scorecard.png)

---

## Business Problem

A multi-country online retailer sees strong gross sales but rising cancellations. Its weekly Excel report:
- counts **cancelled items as positive revenue**, and
- sometimes counts the **same invoice line twice**.

The head of retail needs one trusted view of **gross sales, returns and net sales**, plus a clear explanation of where the returns come from.

## Tools

| Layer | Tool | Purpose |
|---|---|---|
| Profiling & cleaning | Python (Pandas) in Jupyter / Anaconda | Data quality checks and rule-based cleaning |
| Storage & analysis | Microsoft SQL Server (T-SQL) | KPI queries, window functions, model views |
| Modeling & reporting | Power BI (Power Query, DAX) | Star schema, measures, 3-page report |
| Version control | Git / GitHub | Project history |

## Dataset

[UCI Online Retail](https://archive.ics.uci.edu/dataset/352/online+retail): **541,909** invoice lines from a UK-based online retailer, Dec 2010 – Dec 2011, covering 38 countries. Amounts are in GBP (£).

> The raw `Online Retail.xlsx` is not stored in this repo. Download it from UCI and place it in the project folder to re-run the notebook.

---

## Project Workflow

### 1. Data profiling (Python)
Measured data quality before changing anything: missing CustomerIDs, negative quantities (cancellations), zero/negative prices, duplicate rows, non-product stock codes and the date range.

### 2. Cleaning with an audit trail (Python)
| Rule | Action | Rows |
|---|---|---|
| Exact duplicate rows (all columns identical, same timestamp) | Removed and logged as `DUPLICATE_ROW` | 5,263 |
| Zero or negative unit price | Removed and logged as `ZERO_OR_NEG_PRICE` | 2,517 |
| Negative quantity (cancellation) | **Kept**: reduces sales | 9,251 |
| Missing CustomerID (guest buyers) | **Kept** in revenue, excluded from customer analysis only | 132,565 |

Output: `clean_sales.csv` (**534,129 rows**) and `quality_exceptions.csv` (**7,780 rows**, each with a reason code). Clean + exceptions = original row count, so no row is lost silently.

Added columns: `LineType` (Sale/Return), `Revenue` (Qty × Price), `IsProduct` (separates real products from postage, fees and manual adjustments).

### 3. SQL analysis (SQL Server)
`Retail_SQL_Queries.sql`:
| Query | Technique |
|---|---|
| Gross / returns / net reconciliation | `CASE WHEN` conditional aggregation |
| Monthly KPIs with return rate, AOV and MoM growth | CTE + `LAG()` window function |
| Country revenue share | `SUM() OVER ()` |
| Top 10 products | CTE + `RANK()` window function |
| Repeat purchase rate | CTE + conditional counting |
| Cancelled invoice view | `CREATE VIEW` |

### 4. Data model (SQL views + Power BI)
`Retail_PowerBi_Queries_.sql` builds a **star schema** as SQL views:

```
              dim_date (DAX)
                   │
dim_product ── fact_sales ── dim_customer
```

- One-to-many, single-direction relationships
- DAX date table marked as a date table, used for time intelligence
- DAX measures: Gross Sales, Return Value, Net Sales, Orders, AOV, Return Rate %, MoM Growth % (`DATEADD`), Customers (`DISTINCTCOUNTNOBLANK`), Cancelled Invoices, Units Returned, and a `Check Diff` reconciliation measure

### 5. Power BI report (`E-Commerce_PowerBi.pbix`)
| Page | Answers |
|---|---|
| **Executive Scorecard** | How are we doing overall? KPIs, monthly trend, MoM growth, key insights |
| **Product & Country Analysis** | Where does revenue come from? Top countries and products, drill-down matrix |
| **Cancellation Diagnostics** | Why are returns high? Return trend, return sources, largest cancellations |

All pages share a synced date slicer.

---

## Validation

Net sales match at every layer:

| Check | Python | SQL Server | Power BI |
|---|---|---|---|
| Gross sales | 10,642,110.80 | 10,642,110.80 | 10,642,110.80 |
| Return value | 893,979.73 | 893,979.73 | 893,979.73 |
| Net sales | 9,748,131.07 | 9,748,131.07 | 9,748,131.07 |
| Net sales: Germany | n/a | 221,509.47 | 221,509.47 |

`Gross − Returns − Net = 0` for every month (`check_diff` in SQL, `Check Diff` in DAX).

---

## Key Insights

- **£9.75M net sales** on £10.64M gross; returns reduce revenue by **8.4%**.
- **Q4 drives the year:** Sep–Nov 2011 brought in **£3.54M (~36% of annual net sales)**, peaking at **£1.46M in November**.
- **The UK accounts for ~84% of net sales**, a heavy dependence on one market.
- **About 47% of "returns" are not product returns.** They are Amazon fees, manual adjustments and postage reversals, which the old report blamed on products.
- **One cancelled bulk order (80,995 units, ~£168K) makes up ~19% of all returns.** Excluding it, the return rate falls from 8.4% to ~6.9%.
- **~20K orders at £533 average order value** points to mainly wholesale or bulk buyers.
- **66% of identified customers bought more than once** (2,845 of 4,338).

## Recommendations

1. **Report fees and adjustments separately from product returns** so the return rate reflects real customer behaviour.
2. **Add an approval check for unusually large orders** before fulfilment, to prevent one-off bulk cancellations from distorting monthly results.

---

## Screenshots

**Product & Country Analysis**
![Product and Country Analysis](Screenshots/Product%20and%20Country%20Analysis.png)

**Cancellation Diagnostics**
![Cancellation Diagnostics](Screenshots/Cancellation%20Invoices.png)

---

## Assumptions & Limitations

- Exact duplicate rows (same invoice, product, quantity, price and timestamp) are treated as double counts, not repeat purchases.
- Cancellations are counted in the month they occur, not back-dated to the original sale.
- December 2011 contains only 9 days of data; its drop is not a real decline.
- The dataset has no product costs, so **no profitability claims** are made.

## Repository Structure

```
├── Retail_Project.ipynb          # Python profiling and cleaning
├── quality_exceptions.csv        # Excluded rows with reason codes
├── clean_sales.csv               # Cleaned data loaded into SQL Server
├── Retail_SQL_Queries.sql        # KPI and analysis queries
├── Retail_PowerBi_Queries_.sql   # Star-schema views for Power BI
├── E-Commerce_PowerBi.pbix       # Power BI report
└── Screenshots/                  # Report page images
```

## How to Reproduce

1. Download `Online Retail.xlsx` from UCI into the project folder.
2. Run `Retail_Project.ipynb` to create `clean_sales.csv` and `quality_exceptions.csv`.
3. In SQL Server, create a database and import `clean_sales.csv` as table `clean_sales`.
4. Run `Retail_SQL_Queries.sql`, then `Retail_PowerBi_Queries_.sql`.
5. Open `E-Commerce_PowerBi.pbix` and point the data source to your SQL Server (**Transform data → Data source settings**).

---

**Author:** Sai Jaswanth Amity · [GitHub](https://github.com/Sai1236)
