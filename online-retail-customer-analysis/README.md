# Online Retail Customer Analysis

## Business questions

1. Which customers look valuable but are not, once cancellations and returns are counted?
2. If the business can only contact 500 customers, who should they be?
3. Which products have the highest returned value?
4. How much past revenue is at risk from high-spending customers who have stopped buying?

Supporting questions: which products drive the most returns, and how much revenue is at risk from valuable customers who have stopped buying.

## Data

The Online Retail II dataset (UCI Machine Learning Repository) contains UK online retail transactions from December 2009 to 9 December 2011. It was loaded from two Excel sheets into MySQL.

## Tools

Python (pandas, SQLAlchemy, scikit-learn) for loading and prediction; MySQL 8 for cleaning and analysis; Power BI for the dashboard.

## Method and findings

**Cleaning.** The raw table has 1,067,371 rows. There are 34,335 exact duplicate rows, 22,844 of them dated 1 to 9 December 2010, where the two sheets overlap. Removing them leaves 1,033,036 rows (`sales_clean`). Non-product codes such as postage, bank charges, fees, manual adjustments, discounts, gift vouchers and test entries were excluded, leaving 1,021,228 product rows (`product_sales`). 243,007 rows have no customer ID; these are kept for product totals but excluded from customer analysis.

**Assumption.** Cancelled invoices (those starting with C) are treated as returns. Some may be orders cancelled before delivery.

**Cancellations and customer value.** Two customers with large single purchases cancelled them within minutes. Customer 16446 bought 80,995 units of product 23843 and cancelled them 12 minutes later. Customer 12346 bought 74,215 units of product 23166 and cancelled them 16 minutes later. Customer 16446 ranks 8th on gross purchases but 5,832nd after cancellations, with net sales of £2.90. Customer 12346 ranks 19th on gross purchases and 5,187th after cancellations. Only 12 of the top 500 customers by gross purchases fall out of the top 500 once cancellations are subtracted.

**Returned products.** The products with the highest returned value are 23843 (Paper Craft, Little Birdie, about £168,470), 23166 (Medium Ceramic Top Storage Jar, about £77,480) and 22423 (Regency Cakestand 3 Tier). Total returned value is about £716,000, around 3.8% of net sales of about £18.93 million.

**Customer selection.** An RFM table (recency, frequency and monetary value) was built from data before 10 September 2011 for 5,256 customers. Their purchases from 10 September 2011 onwards were used as the test period. 43.6% of customers bought again.

| Selection method | Bought again (of 500) | Later spend |
|---|---|---|
| Top 500 by past spend | 427 (85.4%) | £1,610,915.53 |
| Recent (within 90 days) and high spend | 451 (90.2%) | £1,586,663.45 |
| Logistic regression model | 449 (89.8%) | not calculated |

The recent-and-high-spend rule performed as well as the model and is simpler to explain, so it is recommended. The model was trained on the same test period, so its result is optimistic; a stricter test would train it on an earlier period.

**Revenue at risk.** Of the top fifth of customers by past spend, 270 had not bought for over 90 days, and they had spent £1,580,118.45 before the cutoff. This is past spending, not a forecast of lost revenue.

**Monthly trend.** Net sales rise towards November 2011, reaching £1,427,124.54 from 3,147 orders. Two large orders without a customer ID account for about £103,595, roughly 7% of that month, so the rise is mostly broad-based. December 2011 is incomplete because the data ends on 9 December.

## Limitations

- Cancellations are assumed to be returns.
- Orders without a customer ID are excluded from customer analysis.
- Some rare non-product codes may remain; only the top 40 unusual codes were reviewed.
- The "bought again" test shows who purchased, not whether contacting them would change their behaviour.
- The predictive model was evaluated on the same period it learned from.

## Dashboard

The Power BI dashboard (`online_retail_dashboard.pbix`, with `dashboard.png`) shows net sales by year and month, returned value for the top 10 products, and cards for total net sales and total returned value.
