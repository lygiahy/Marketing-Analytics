# =============================================================================
# Canary Wharf Hotpot: Customer Acquisition, Segmentation and CLV
# MSIN0309 Marketing Analytics, individual coursework (MSc Marketing Science, UCL)
#
# Tom plans a hotpot restaurant in Canary Wharf. This script answers four
# business questions with a survey of 10,000 diners:
#   Part 1 (Q3)       Which acquisition channel is cheapest per new customer?
#   Part 2 (Q7-Q8)    What do diners look like on Recency, Frequency, Monetary value?
#   Part 3 (Q9-Q10)   Which customer segments exist? (k-means clustering)
#   Part 4 (Q11-Q12)  What is each segment worth (CLV), and does a loyalty
#                     programme pay off?
#
# Run from the project folder:  Rscript hotpot_clv_analysis.R
# Needs: dplyr, ggplot2       (install.packages(c("dplyr", "ggplot2")))
# Charts are saved to figures/.
# =============================================================================

library(dplyr)
library(ggplot2)

dir.create("figures", showWarnings = FALSE)
SEED <- 12345


# -----------------------------------------------------------------------------
# PART 1. Customer Acquisition Cost (CAC) for three channels   (Q3)
# CAC = cost per marketing offer / response rate
# -----------------------------------------------------------------------------

cac <- function(cost_per_offer, response_rate) cost_per_offer / response_rate

acquisition <- data.frame(
  channel = c("Non-targeted leaflets", "Targeted mailing list", "Search engine marketing"),
  # Leaflet: £0.50 print + £0.10 labour. Mailing: £0.90 per name + £0.10 postage.
  # SEM is paid per click (£0.60), so one offer = one click.
  cost_per_offer = c(0.50 + 0.10, 0.90 + 0.10, 0.60),
  # Leaflet: 2% respond. Mailing: 5% (Tom's conservative estimate).
  # SEM: 25% of people who click go on to buy.
  response_rate = c(0.02, 0.05, 0.25)
)
acquisition$CAC <- cac(acquisition$cost_per_offer, acquisition$response_rate)

cat("\n== Part 1. Customer acquisition cost ==\n")
print(acquisition)
# SEM is the cheapest way to win a customer (£2.40 vs £20 and £30),
# because Tom pays only when someone who is already searching clicks.

CAC_SEM <- acquisition$CAC[acquisition$channel == "Search engine marketing"]


# -----------------------------------------------------------------------------
# PART 2. Survey data and RFM variables   (Q7-Q8)
# -----------------------------------------------------------------------------

survey <- read.csv("data/UCL_First_Assignment_Survey_Data.csv")

cat("\n== Part 2. Survey data ==\n")
glimpse(survey)
print(summary(survey[, -1]))
print(colSums(is.na(survey)))   # no missing values

# All three RFM variables are expressed per month
survey <- survey %>%
  mutate(
    recency        = last_visit,                    # months since last visit
    frequency      = eat_frequency,                 # visits per month
    monetary_value = eat_frequency * average_spend  # £ spent per month
  )

print(summary(survey[, c("recency", "frequency", "monetary_value")]))
# Typical diner: last visit about 0.6 months ago, 2.8 visits a month,
# about £26 per visit, monthly retention probability 0.37.


# -----------------------------------------------------------------------------
# PART 3. Segmentation with k-means   (Q9-Q10)
# -----------------------------------------------------------------------------

# k-means uses distances, so variables are standardised. Otherwise £ values
# would outweigh visit counts and probabilities.
cluster_vars <- c("recency", "frequency", "monetary_value", "retention_rate")
scaled <- scale(survey[, cluster_vars])

# Elbow method: total within-cluster sum of squares for k = 1..10
set.seed(SEED)
elbow <- data.frame(k = 1:10)
elbow$wss <- sapply(elbow$k, function(k) kmeans(scaled, centers = k, nstart = 10)$tot.withinss)

p_elbow <- ggplot(elbow, aes(k, wss)) +
  geom_line() + geom_point(size = 2) +
  scale_x_continuous(breaks = 1:10) +
  labs(title = "Elbow method: gains flatten after k = 3",
       x = "Number of clusters (k)", y = "Total within-cluster sum of squares") +
  theme_minimal()
ggsave("figures/1_elbow.png", p_elbow, width = 7, height = 4.5, dpi = 150)

set.seed(SEED)
km <- kmeans(scaled, centers = 3, nstart = 10)

# Cluster numbers are arbitrary and can change between runs, so segments are
# named by their average monthly spend instead of by number.
SEGMENT_ORDER <- c("High value", "Mid value", "Low value")
cluster_spend <- tapply(survey$monetary_value, km$cluster, mean)
cluster_name  <- setNames(SEGMENT_ORDER[rank(-cluster_spend)], names(cluster_spend))
survey$segment <- factor(cluster_name[as.character(km$cluster)], levels = SEGMENT_ORDER)

segment_profile <- survey %>%
  group_by(segment) %>%
  summarise(
    customers           = n(),
    avg_recency         = mean(recency),          # months, lower = more recent
    avg_frequency       = mean(frequency),        # visits per month
    avg_monthly_spend   = mean(monetary_value),   # £ per customer per month
    total_monthly_spend = sum(monetary_value),    # £ per month from the whole segment
    avg_retention       = mean(retention_rate)    # monthly retention probability
  ) %>%
  mutate(share_of_customers = customers / sum(customers),
         share_of_spend     = total_monthly_spend / sum(total_monthly_spend))

cat("\n== Part 3. Segment profiles ==\n")
print(as.data.frame(segment_profile), digits = 3)

# Chart: segments on the first two principal components
pca <- prcomp(scaled)
p_clusters <- ggplot(data.frame(pca$x[, 1:2], segment = survey$segment),
                     aes(PC1, PC2, colour = segment)) +
  geom_point(alpha = 0.25, size = 0.8) +
  stat_ellipse(linewidth = 0.9) +
  labs(title = "Three customer segments (k-means on RFM + retention)",
       subtitle = "Projected onto the first two principal components", colour = NULL) +
  theme_minimal()
ggsave("figures/2_clusters.png", p_clusters, width = 7, height = 5, dpi = 150)

# Chart: full spread of monthly spend, not only the average
p_spend <- ggplot(survey, aes(segment, monetary_value, fill = segment)) +
  geom_boxplot(show.legend = FALSE, outlier.alpha = 0.3) +
  labs(title = "Monthly spend by segment", x = NULL, y = "Monthly spend (£)") +
  theme_minimal()
ggsave("figures/3_spend_by_segment.png", p_spend, width = 7, height = 4.5, dpi = 150)

# Chart: frequency, retention and share of spend side by side
profile_long <- rbind(
  data.frame(segment = segment_profile$segment, metric = "Visits per month",
             value = segment_profile$avg_frequency),
  data.frame(segment = segment_profile$segment, metric = "Monthly retention",
             value = segment_profile$avg_retention),
  data.frame(segment = segment_profile$segment, metric = "Share of total spend",
             value = segment_profile$share_of_spend)
)
p_profile <- ggplot(profile_long, aes(segment, value, fill = segment)) +
  geom_col(show.legend = FALSE) +
  facet_wrap(~ metric, scales = "free_y") +
  labs(title = "Segment profiles", x = NULL, y = NULL) +
  theme_minimal() +
  theme(axis.text.x = element_text(angle = 20, hjust = 1))
ggsave("figures/4_segment_profiles.png", p_profile, width = 9, height = 4, dpi = 150)

# High value: most visits, highest spend and retention -> protect and reward.
# Mid value:  the largest headcount with moderate spend -> grow visits and basket size.
# Low value:  rare visits, low spend, weak retention -> keep marketing light.


# -----------------------------------------------------------------------------
# PART 4. Customer Lifetime Value and the loyalty programme   (Q11-Q12)
# CLV = sum over months t = 1..N of  g * r^(t-1) * d^t  -  CAC
#   g = monthly profit, r = monthly retention, d = 1 / (1 + monthly discount rate)
# -----------------------------------------------------------------------------

COGS      <- 0.50          # variable cost: 50% of revenue
N_MONTHS  <- 2 * 12        # customer life modelled over 2 years
k_monthly <- 0.10 / 12     # 10% bank rate a year, as a simple monthly rate
d         <- 1 / (1 + k_monthly)
CAC       <- CAC_SEM       # £2.40: customers are acquired through search ads
c_month   <- 0             # no ongoing monthly marketing cost (per brief)

clv <- function(monthly_profit, retention, months = N_MONTHS, acquisition_cost = CAC) {
  t <- 1:months
  sum(monthly_profit * retention^(t - 1) * d^t) - acquisition_cost
}

# Loyalty programme: +0.10 retention, but a 10% discount cuts the margin by 10 points
LOYALTY_DISCOUNT <- 0.10
RETENTION_LIFT   <- 0.10

clv_table <- segment_profile %>%
  transmute(
    segment, customers,
    monthly_revenue = avg_monthly_spend,
    retention       = avg_retention,
    monthly_profit  = monthly_revenue * (1 - COGS) - c_month,
    profit_loyalty  = monthly_revenue * (1 - COGS - LOYALTY_DISCOUNT) - c_month,
    retention_loyalty = pmin(retention + RETENTION_LIFT, 1)
  ) %>%
  rowwise() %>%
  mutate(
    CLV         = clv(monthly_profit, retention),
    CLV_loyalty = clv(profit_loyalty, retention_loyalty),
    change      = CLV_loyalty - CLV
  ) %>%
  ungroup()

cat("\n== Part 4. CLV per customer, before and after the loyalty programme ==\n")
print(as.data.frame(select(clv_table, segment, customers, retention,
                           monthly_profit, CLV, CLV_loyalty, change)), digits = 4)

# Overall effect: average change in CLV per customer, weighted by segment size
overall_change <- with(clv_table, sum(change * customers) / sum(customers))
cat(sprintf("\nSize-weighted change in CLV per customer: £%.2f\n", overall_change))

if (overall_change > 0) {
  cat("Decision: launch, but target it. Overall CLV rises, driven by the High value segment.\n")
} else {
  cat("Decision: do not launch. The discount costs more margin than the retention lift adds.\n")
}

# Chart: CLV before and after the loyalty programme
clv_long <- rbind(
  data.frame(segment = clv_table$segment, scenario = "Current", CLV = clv_table$CLV),
  data.frame(segment = clv_table$segment, scenario = "With loyalty programme", CLV = clv_table$CLV_loyalty)
)
p_clv <- ggplot(clv_long, aes(segment, CLV, fill = scenario)) +
  geom_col(position = "dodge") +
  geom_text(aes(label = sprintf("£%.0f", CLV)), position = position_dodge(0.9),
            vjust = -0.4, size = 3.5) +
  scale_fill_manual(values = c("#9aa5b1", "#0C6170")) +
  labs(title = "CLV per customer over 2 years",
       subtitle = "The loyalty programme pays off only for the High value segment",
       x = NULL, y = "CLV (£)", fill = NULL) +
  theme_minimal() + theme(legend.position = "top")
ggsave("figures/5_clv_loyalty.png", p_clv, width = 7, height = 4.5, dpi = 150)

cat("\nCharts saved to figures/\n")
