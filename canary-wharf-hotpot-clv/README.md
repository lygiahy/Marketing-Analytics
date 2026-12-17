# Canary Wharf Hotpot: Acquisition Cost, Segmentation and CLV

Individual coursework for MSIN0309 Marketing Analytics (MSc Marketing Science, UCL), written in R.

Tom plans to open a hotpot restaurant in Canary Wharf. Using a survey of 10,000 diners, the analysis answers four questions:

1. Which marketing channel wins a new customer most cheaply?
2. What do diners look like on Recency, Frequency and Monetary value?
3. Which customer segments exist?
4. What is each segment worth, and does a loyalty programme pay off?

All code is in one script, `hotpot_clv_analysis.R`, split into four parts.

## How to run

```r
install.packages(c("dplyr", "ggplot2"))
```

```bash
Rscript hotpot_clv_analysis.R
```

The script reads `data/UCL_First_Assignment_Survey_Data.csv` and saves its charts to `figures/`. The survey data comes from the course and is not included in this repository. It has one row per diner with these columns:
- `customer_id`
- `last_visit` (months since the last visit)
- `eat_frequency` (visits per month)
- `average_spend` (£ per visit)
- `retention_rate` (monthly probability of returning)

## 1. Customer acquisition cost

Customer acquisition cost (CAC) is the cost per marketing offer divided by the response rate.

| Channel | Cost per offer | Response rate | CAC |
|---|---|---|---|
| Non-targeted leaflets | £0.60 | 2% | £30.00 |
| Targeted mailing list | £1.00 | 5% | £20.00 |
| Search engine marketing | £0.60 per click | 25% of clicks | **£2.40** |

Search ads are the cheapest by far, because Tom pays only when someone who is already searching clicks. £2.40 is used as the CAC in the CLV model.

## 2. RFM variables

All three variables are measured per month:
- **Recency:** months since the last visit.
- **Frequency:** visits per month.
- **Monetary value:** visits per month × average spend per visit.

The typical diner last visited about 0.6 months ago, eats out 2.8 times a month, spends about £26 per visit, and has a 37% monthly chance of returning.

## 3. Segmentation (k-means)

The four variables (recency, frequency, monetary value and retention) are standardised. The elbow method then points to three clusters.

![Segments](figures/2_clusters.png)

| Segment | Customers | Visits / month | Monthly spend | Monthly retention | Share of total spend |
|---|---|---|---|---|---|
| High value | 2,116 (21%) | 6.2 | £214 | 0.66 | 56% |
| Mid value | 3,845 (38%) | 2.8 | £72 | 0.49 | 34% |
| Low value | 4,039 (40%) | 1.0 | £22 | 0.10 | 11% |

One customer in five brings in more than half of all spending.

![Segment profiles](figures/4_segment_profiles.png)

## 4. CLV and the loyalty programme

**CLV formula.** CLV is the discounted monthly profit over 24 months, weighted by the chance the customer is still active, minus CAC:

```
CLV = Σ (t = 1..24)  g · r^(t−1) · d^t  −  CAC
```

- **g** is monthly profit: revenue × 50% margin.
- **r** is the segment's monthly retention rate.
- **d** is 1 / (1 + 10%/12), the monthly discount factor.

**Loyalty programme.** The programme being tested adds 0.10 to monthly retention, but its 10% discount cuts the margin by 10 points.

![CLV before and after loyalty](figures/5_clv_loyalty.png)

| Segment | CLV now | CLV with loyalty | Change |
|---|---|---|---|
| High value | £304.65 | £341.44 | +£36.79 |
| Mid value | £67.08 | £66.55 | −£0.53 |
| Low value | £9.51 | £8.32 | −£1.20 |

On average, the programme adds £7.10 of CLV per customer, but all of that gain comes from the High value segment.

**Recommendation.** Offer the loyalty programme only to High value customers, for example through priority booking and small surprise perks. For the other two segments, a blanket discount costs more margin than it brings back in visits.

## Limitations

- **The sample is narrow.** The survey was collected outside one hotpot restaurant at weekday lunchtime, so it over-represents office workers and existing hotpot fans.
- **Retention is self-reported and held constant over 24 months.** In reality, retention usually rises the longer a customer stays.
- **The loyalty effect is assumed, not measured.** The +0.10 retention lift should be tested first: offer the programme to a random half of High value customers and compare their repeat visits with the other half.

## Tools

R: dplyr, ggplot2, k-means (`stats::kmeans`) and PCA (`prcomp`) for the cluster chart.
