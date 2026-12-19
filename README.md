# Delivery Performance & Customer Impact Analysis (Olist E-Commerce)

> Do late deliveries hurt reviews and repeat purchases, and what should be fixed first?

End-to-end analytics project: **Python (pandas)** cleaning -> **MySQL** analysis -> **Power BI** dashboard.

![Delivery-Performance-Customer-Impact-Analysis](project2Image_page-0001.jpg)

## 1. Business problem
Late deliveries cost an e-commerce marketplace in reviews, repeat business, and support load. This project quantifies the impact and ranks where operations should intervene first (state, seller, route).

## 2. Dataset
- **Source:** [Olist Brazilian E-Commerce Public Dataset](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (Kaggle, CC BY-NC-SA 4.0)
- ~99k orders, Sep 2016 - Oct 2018; tables: orders, items, customers, sellers, products, reviews, category translation
- Raw CSVs are **not** committed; see `data/README.md` for download steps.

## 3. Tools
Python (pandas, SQLAlchemy, PyMySQL) | MySQL 8 | Power BI Desktop

## 4. Data cleaning methodology
| Table | Key decisions |
|---|---|
| orders | Parsed timestamps; flagged (not deleted) sequence violations; late flag = delivered date after estimated date (date-level) |
| order_items | Validated composite key (order_id, order_item_id); flagged 4 suspicious 2020 shipping deadlines |
| reviews | One review per order (latest kept); text trimmed; empty strings -> null |
| customers / sellers | ZIP as zero-padded string; city/state standardised |
| products | Missing category -> `unknown`; zero weight -> null; English category names added |

## 5. SQL analysis
Full script: [`sql/delivery_analysis_queries.sql`](sql/delivery_analysis_queries.sql)
Covers KPIs, category/seller/state late rates, review impact, repeat purchase (window functions), cancellations, and priority rankings.

## 6. Dashboard
Page 1: KPIs, review impact, repeat purchase, state priority matrix. (Add page 2: seller / route / category drill-down.)

## 7. Key findings
*(Fill with your re-run numbers.)*
1. Late rate: X% of delivered orders (was 8.11% before the date-level fix).
2. Late orders average Y review score vs Z for on-time (X% low scores vs Y%).
3. Repeat purchase: first order late A% vs on time B% (small effect; ~3% overall repeat rate).
4. Largest recoverable late volume: RJ / SP / MG; highest rate: AL / MA (low volume).

## 8. Recommendations
1. Prioritise RJ and the top seller-state/customer-state routes by late-order volume.
2. Pre-emptive delay notifications for orders predicted late.
3. Review estimated-delivery padding in high-lateness states.
4. Seller scorecards using late rate and handling hours.

## 9. Limitations
- Observational data: association, not causation.
- 2016 volume is very small.
- Repeat purchase window is shorter for late-2018 customers.
- In multi-seller orders, lateness is attributed to every seller.
- Review text not analysed.

## 10. How to run
```bash
pip install -r requirements.txt
cp .env.example .env     # set MYSQL_URL=mysql+pymysql://user:pass@localhost/project2
# run notebooks 01-06 in order, then execute sql/delivery_analysis_queries.sql
```

## Author
Komal Khope - [LinkedIn] | [Email]
